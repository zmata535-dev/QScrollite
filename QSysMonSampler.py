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
            cpu_index = int(fields[0][3:])
            core_id = cpu_index
            try:
                with open(f"/sys/devices/system/cpu/cpu{cpu_index}/topology/core_id", encoding="ascii") as core_stream:
                    core_id = int(core_stream.read().strip())
            except (OSError, ValueError):
                pass
            result.append({
                "name": fields[0].upper(),
                "coreId": core_id,
                "total": sum(values),
                "idle": values[3] + values[4],
            })
    return result


def read_memory():
    values = {}
    with open("/proc/meminfo", encoding="ascii") as stream:
        for line in stream:
            key, _, value = line.partition(":")
            if key in ("MemTotal", "MemAvailable", "SwapTotal", "SwapFree"):
                values[key] = int(value.split()[0])
    total = values.get("MemTotal", 0)
    available = values.get("MemAvailable", total)
    swap_total = values.get("SwapTotal", 0)
    swap_free = values.get("SwapFree", swap_total)
    return {
        "totalKiB": total,
        "usedKiB": max(0, total - available),
        "swapTotalKiB": swap_total,
        "swapUsedKiB": max(0, swap_total - swap_free),
    }


def read_processes():
    processes = {}
    apps = {}
    uid_names = {}
    result = subprocess.run(
        ["ps", "-eo", "pid=,uid=,comm=,rss=", "--sort=-rss"],
        capture_output=True,
        text=True,
        check=False,
    )
    for line in result.stdout.splitlines():
        match = re.match(r"\s*(\d+)\s+(\d+)\s+(.+?)\s+(\d+)\s*$", line)
        if match:
            pid, uid, name = int(match.group(1)), int(match.group(2)), match.group(3)
            processes[pid] = name
            uid_names.setdefault(uid, set()).add(name)
            app = apps.setdefault(name, {"name": name, "rssKiB": 0,
                                         "processCount": 0, "cpuTicks": 0})
            app["rssKiB"] += int(match.group(4))
            app["processCount"] += 1
            try:
                with open(f"/proc/{pid}/stat", encoding="ascii") as stream:
                    stat = stream.read()
                fields = stat[stat.rfind(")") + 2:].split()
                app["cpuTicks"] += int(fields[11]) + int(fields[12])
            except (OSError, ValueError, IndexError):
                pass
    memory = sorted(apps.values(), key=lambda app: app["rssKiB"], reverse=True)
    return processes, memory, uid_names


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


def read_gpus():
    """Read GPU utilization and memory from sysfs, with nvidia-smi fallback."""
    result = []
    try:
        cards = sorted(os.listdir("/sys/class/drm"))
    except OSError:
        cards = []
    for card in cards:
        if not re.fullmatch(r"card\d+", card):
            continue
        device = os.path.realpath(f"/sys/class/drm/{card}/device")
        vendor = ""
        try:
            with open(os.path.join(device, "vendor"), encoding="ascii") as stream:
                vendor = stream.read().strip().lower()
        except OSError:
            continue
        if vendor not in ("0x1002", "0x8086", "0x10de"):
            continue
        name = {"0x1002": "AMD", "0x8086": "Intel", "0x10de": "NVIDIA"}[vendor]
        try:
            with open(os.path.join(device, "device"), encoding="ascii") as stream:
                device_id = stream.read().strip()
            name += f" GPU ({device_id})"
        except OSError:
            name += " GPU"
        gpu = {"name": name, "utilization": None, "memoryUsedMiB": None,
               "memoryTotalMiB": None}
        try:
            with open(os.path.join(device, "gpu_busy_percent"), encoding="ascii") as stream:
                gpu["utilization"] = max(0, min(100, int(stream.read().strip())))
        except (OSError, ValueError):
            pass
        for key, field in (("mem_info_vram_used", "memoryUsedMiB"),
                           ("mem_info_vram_total", "memoryTotalMiB")):
            try:
                with open(os.path.join(device, key), encoding="ascii") as stream:
                    gpu[field] = max(0, int(stream.read().strip()) // (1024 * 1024))
            except (OSError, ValueError):
                pass
        result.append(gpu)

    if shutil.which("nvidia-smi"):
        query = subprocess.run(
            ["nvidia-smi", "--query-gpu=name,utilization.gpu,memory.used,memory.total",
             "--format=csv,noheader,nounits"], capture_output=True, text=True,
            check=False, timeout=2,
        )
        if query.returncode == 0:
            result = [gpu for gpu in result if "NVIDIA" not in gpu["name"]]
            for line in query.stdout.splitlines():
                fields = [field.strip() for field in line.split(",")]
                if len(fields) != 4:
                    continue
                try:
                    result.append({"name": fields[0], "utilization": int(fields[1]),
                                   "memoryUsedMiB": int(fields[2]),
                                   "memoryTotalMiB": int(fields[3])})
                except ValueError:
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
    return {"totalKiB": total_kib, "usedKiB": used_kib, "freeKiB": usage.free // 1024,
            "percent": (used_kib * 100 / total_kib) if total_kib else 0}


def read_network(process_names, uid_names):
    result = subprocess.run(
        ["ss", "-tinpeH"], capture_output=True, text=True, check=False
    )
    per_owner = {}
    owners = []
    fallback_name = None
    fallback_uid = None
    socket_id = None
    for line in result.stdout.splitlines():
        # ss prints one unindented line per socket, followed by indented TCP
        # diagnostics. Resolve visible PIDs first, then fall back to a unique
        # process name for the socket UID when permissions hide its PID.
        if line and not line[0].isspace():
            owners = [int(pid) for pid in re.findall(r"pid=(\d+)", line)]
            uid_match = re.search(r"\buid:(\d+)", line)
            fallback_uid = uid_match.group(1) if uid_match else None
            uid_candidates = uid_names.get(int(fallback_uid), set()) if fallback_uid else set()
            fallback_name = next(iter(uid_candidates)) if len(uid_candidates) == 1 else None
            inode_match = re.search(r"\bino:(\d+)", line)
            socket_id = inode_match.group(1) if inode_match else None

        received = re.search(r"bytes_received:(\d+)", line)
        sent = re.search(r"bytes_sent:(\d+)", line)
        if not (received and sent):
            continue

        if owners:
            for pid in owners:
                key = f"pid:{pid}"
                stats = per_owner.setdefault(key, {
                    "name": process_names.get(pid, f"pid {pid}"),
                    "rxBytes": 0, "txBytes": 0, "connections": 0,
                })
                stats["rxBytes"] += int(received.group(1))
                stats["txBytes"] += int(sent.group(1))
                stats["connections"] += 1
        elif fallback_name:
            key = f"uid:{fallback_uid}:ino:{socket_id or 'unknown'}"
            stats = per_owner.setdefault(key, {
                "name": fallback_name,
                "rxBytes": 0, "txBytes": 0, "connections": 0,
            })
            stats["rxBytes"] += int(received.group(1))
            stats["txBytes"] += int(sent.group(1))
            stats["connections"] += 1

    return [{"pid": owner_key, **stats} for owner_key, stats in per_owner.items()]


def read_network_interfaces():
    result = []
    try:
        interfaces = os.listdir("/sys/class/net")
    except OSError:
        interfaces = []
    for name in interfaces:
        if name == "lo":
            continue
        base = f"/sys/class/net/{name}/statistics"
        try:
            with open(os.path.join(base, "rx_bytes"), encoding="ascii") as stream:
                received = int(stream.read().strip())
            with open(os.path.join(base, "tx_bytes"), encoding="ascii") as stream:
                sent = int(stream.read().strip())
        except (OSError, ValueError):
            continue
        result.append({"name": name, "rxBytes": received, "txBytes": sent})
    return result


def main():
    process_names, processes, uid_names = read_processes()
    try:
        network = read_network(process_names, uid_names)
    except OSError:
        network = []
    print(json.dumps({
        "cpu": read_cpu(),
        "memory": read_memory(),
        "processes": processes,
        "disks": read_disks(),
        "filesystem": read_root_filesystem(),
        "network": network,
        "networkInterfaces": read_network_interfaces(),
        "temperatures": read_temperatures(),
        "gpus": read_gpus(),
        "wifi": read_wifi(),
    }))


if __name__ == "__main__":
    main()
