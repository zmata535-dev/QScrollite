#!/usr/bin/env python3
"""Collect lightweight system-monitor samples from Linux procfs and ss."""

import json
import os
import re
import shutil
import subprocess


def read_cpu():
    result = []
    with open("/proc/stat", encoding="ascii") as stream:
        for line in stream:
            fields = line.split()
            if not fields or not re.fullmatch(r"cpu\d+", fields[0]):
                continue
            values = [int(value) for value in fields[1:]]
            if len(values) < 5:
                continue
            result.append({
                "name": fields[0].upper(),
                "total": sum(values),
                "idle": values[3] + values[4],
            })
    return result


def read_memory():
    values = {}
    with open("/proc/meminfo", encoding="ascii") as stream:
        for line in stream:
            key, _, value = line.partition(":")
            if key in ("MemTotal", "MemAvailable"):
                values[key] = int(value.split()[0])
    total = values.get("MemTotal", 0)
    available = values.get("MemAvailable", total)
    return {"totalKiB": total, "usedKiB": max(0, total - available)}


def read_processes():
    processes = {}
    apps = {}
    result = subprocess.run(
        ["ps", "-eo", "pid=,comm=,rss=", "--sort=-rss"],
        capture_output=True,
        text=True,
        check=False,
    )
    for line in result.stdout.splitlines():
        match = re.match(r"\s*(\d+)\s+(.+?)\s+(\d+)\s*$", line)
        if match:
            pid, name = int(match.group(1)), match.group(2)
            processes[pid] = name
            app = apps.setdefault(name, {"name": name, "rssKiB": 0, "processCount": 0})
            app["rssKiB"] += int(match.group(3))
            app["processCount"] += 1
    memory = sorted(apps.values(), key=lambda app: app["rssKiB"], reverse=True)
    return processes, memory[:16]


def read_temperatures():
    result = []
    for base in ("/sys/class/hwmon",):
        try:
            devices = os.listdir(base)
        except OSError:
            continue
        for device in devices:
            directory = os.path.join(base, device)
            try:
                with open(os.path.join(directory, "name"), encoding="ascii") as stream:
                    sensor = stream.read().strip()
            except OSError:
                sensor = "sensor"
            try:
                entries = os.listdir(directory)
            except OSError:
                continue
            for entry in entries:
                if not re.fullmatch(r"temp\d+_input", entry):
                    continue
                try:
                    with open(os.path.join(directory, entry), encoding="ascii") as stream:
                        value = int(stream.read().strip()) / 1000
                    label_path = os.path.join(directory, entry.replace("_input", "_label"))
                    try:
                        with open(label_path, encoding="utf-8") as stream:
                            label = stream.read().strip()
                    except OSError:
                        label = entry.removesuffix("_input")
                    if -40 < value < 150:
                        result.append({"sensor": sensor, "label": label, "value": value})
                except (OSError, ValueError):
                    continue
    return result


def read_wifi():
    wireless = "/proc/net/wireless"
    try:
        with open(wireless, encoding="ascii") as stream:
            signal_lines = stream.readlines()[2:]
    except OSError:
        signal_lines = []
    signals = {}
    for line in signal_lines:
        fields = line.replace(":", " ").split()
        if len(fields) >= 4:
            try:
                signals[fields[0]] = max(0, min(100, round(float(fields[2]) / 70 * 100)))
            except ValueError:
                pass
    result = []
    try:
        interfaces = os.listdir("/sys/class/net")
    except OSError:
        interfaces = []
    for name in interfaces:
        path = f"/sys/class/net/{name}"
        if not os.path.isdir(os.path.join(path, "wireless")):
            continue
        try:
            with open(os.path.join(path, "statistics", "rx_bytes"), encoding="ascii") as stream:
                rx = int(stream.read().strip())
            with open(os.path.join(path, "statistics", "tx_bytes"), encoding="ascii") as stream:
                tx = int(stream.read().strip())
            with open(os.path.join(path, "operstate"), encoding="ascii") as stream:
                state = stream.read().strip() or "unknown"
        except (OSError, ValueError):
            continue
        result.append({"name": name, "rxBytes": rx, "txBytes": tx,
                       "signal": signals.get(name, 0), "state": state})
    return result


def read_disks():
    devices = []
    with open("/proc/diskstats", encoding="ascii") as stream:
        for line in stream:
            fields = line.split()
            if len(fields) < 14:
                continue
            name = fields[2]
            if name.startswith(("loop", "ram", "zram")):
                continue
            if os.path.exists(f"/sys/class/block/{name}/partition"):
                continue
            devices.append({
                "name": name,
                "reads": int(fields[3]),
                "readSectors": int(fields[5]),
                "writes": int(fields[7]),
                "writeSectors": int(fields[9]),
                "ioMs": int(fields[12]),
            })
    return devices


def read_root_filesystem():
    usage = shutil.disk_usage("/")
    total_kib = usage.total // 1024
    used_kib = (usage.total - usage.free) // 1024
    return {"totalKiB": total_kib, "usedKiB": used_kib,
            "percent": (used_kib * 100 / total_kib) if total_kib else 0}


def read_network(process_names):
    result = subprocess.run(
        ["ss", "-tinpH"], capture_output=True, text=True, check=False
    )
    per_pid = {}
    owners = []
    for line in result.stdout.splitlines():
        # ss prints one unindented line per socket, followed by indented TCP
        # diagnostics. Clear ownership at each new socket so counters from a
        # socket without visible process metadata cannot be assigned to the
        # previous socket's process.
        if line and not line[0].isspace():
            owners = [int(pid) for pid in re.findall(r"pid=(\d+)", line)]
        received = re.search(r"bytes_received:(\d+)", line)
        sent = re.search(r"bytes_sent:(\d+)", line)
        if received and sent:
            for pid in owners:
                stats = per_pid.setdefault(pid, {"rxBytes": 0, "txBytes": 0, "connections": 0})
                stats["rxBytes"] += int(received.group(1))
                stats["txBytes"] += int(sent.group(1))
                stats["connections"] += 1
            owners = []
    return [
        {
            "pid": pid,
            "name": process_names.get(pid, f"pid {pid}"),
            **stats,
        }
        for pid, stats in per_pid.items()
    ]


def main():
    process_names, processes = read_processes()
    try:
        network = read_network(process_names)
    except OSError:
        network = []
    print(json.dumps({
        "cpu": read_cpu(),
        "memory": read_memory(),
        "processes": processes,
        "disks": read_disks(),
        "filesystem": read_root_filesystem(),
        "network": network,
        "temperatures": read_temperatures(),
        "wifi": read_wifi(),
    }))


if __name__ == "__main__":
    main()
