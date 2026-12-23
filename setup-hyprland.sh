#!/usr/bin/env bash
#
# QScrollite Hyprland Setup
# Merges scrolling layout look'n'feel, cursor/input preferences, optional
# Omarchy workspace tweaks, and QScrollite-specific keybindings into
# Hyprland's Lua configuration (~/.config/hypr/hyprland.lua, or split
# looknfeel.lua / input.lua when present).
#
set -euo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
HYPR_DIR="$CONFIG_DIR/hypr"
MAIN_LUA="$HYPR_DIR/hyprland.lua"
LOOKNFEEL_LUA="$HYPR_DIR/looknfeel.lua"
INPUT_LUA="$HYPR_DIR/input.lua"

LOOKNFEEL_BEGIN="-- BEGIN qscrollite-hyprland-settings"
LOOKNFEEL_END="-- END qscrollite-hyprland-settings"
INPUT_BEGIN="-- BEGIN qscrollite-hyprland-input"
INPUT_END="-- END qscrollite-hyprland-input"
BINDS_BEGIN="-- BEGIN qscrollite-hyprland-binds"
BINDS_END="-- END qscrollite-hyprland-binds"

# Defaults (aligned with QScrollite's active Hyprland config)
DRY_RUN=false
INCLUDE_BINDS=true
WITH_SHADOW=false
FOLLOW_MOUSE="2"
SKIP_OMARCHY=false
DO_RELOAD=true

usage() {
  cat <<'EOF'
QScrollite Hyprland Setup

USAGE:
    ./setup-hyprland.sh [OPTIONS]

OPTIONS:
    --dry-run                Preview changes without modifying files or reloading
    --no-binds               Skip QScrollite keybindings and scrolling binds
    --with-shadow            Enable Omarchy-style border shadow in addition to glow
    --follow-mouse <0|1|2>   Set input.follow_mouse (default: 2; click-to-focus, scroll hovered)
    --skip-omarchy           Skip optional Omarchy layout/widget steps
    --no-reload              Skip hyprctl reload and config error check
    -h, --help               Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    --no-binds)
      INCLUDE_BINDS=false
      shift
      ;;
    --with-shadow)
      WITH_SHADOW=true
      shift
      ;;
    --follow-mouse)
      if [[ $# -lt 2 ]] || [[ ! "$2" =~ ^[012]$ ]]; then
        echo "error: --follow-mouse requires 0, 1, or 2" >&2
        exit 2
      fi
      FOLLOW_MOUSE="$2"
      shift 2
      ;;
    --skip-omarchy)
      SKIP_OMARCHY=true
      shift
      ;;
    --no-reload)
      DO_RELOAD=false
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "error: unknown option: $1" >&2
      usage
      exit 2
      ;;
  esac
done

# Ensure a managed Lua block exists and is up to date without duplicating it.
# Creates a timestamped backup only when the file actually changes.
upsert_lua_block() {
  local file="$1"
  local begin="$2"
  local end="$3"
  local block="$4"

  if [[ ! -f "$file" ]]; then
    echo "error: expected file not found: $file" >&2
    exit 1
  fi

  python3 - "$file" "$begin" "$end" "$block" "$DRY_RUN" <<'PY'
import pathlib, re, shutil, sys, time

path = pathlib.Path(sys.argv[1])
begin = sys.argv[2]
end = sys.argv[3]
block = f"{begin}\n{sys.argv[4].rstrip()}\n{end}\n"
dry_run = sys.argv[5] == "true"

text = path.read_text(encoding="utf-8")
pattern = re.compile(re.escape(begin) + r".*?" + re.escape(end) + r"\n?", re.DOTALL)

if pattern.search(text):
    updated = pattern.sub(lambda _: block, text, count=1)
    action = "Updated"
else:
    sep = "" if (not text or text.endswith("\n\n")) else ("\n" if text.endswith("\n") else "\n\n")
    updated = text + sep + block
    action = "Added"

if updated == text:
    print(f"Already up to date: {path} ({begin})")
elif dry_run:
    print(f"[dry-run] Would update {path} ({begin})")
else:
    backup = path.with_name(f"{path.name}.bak.{int(time.time())}")
    shutil.copy2(path, backup)
    path.write_text(updated, encoding="utf-8")
    print(f"{action} {path} ({begin}) (backup: {backup})")
PY
}

SHADOW_ENABLED="false"
if [[ "$WITH_SHADOW" == "true" ]]; then
  SHADOW_ENABLED="true"
fi

LOOKNFEEL_BLOCK="$(cat <<EOF
local function border_color(key, fallback)
  local value = hl.get_config(key)
  if type(value) == "table" and type(value.colors) == "table" and value.colors[1] then
    return value.colors[1]
  end
  if type(value) == "string" and value ~= "" then
    return value
  end
  return fallback
end

hl.config({
  general = {
    gaps_in = 2,
    gaps_out = 3,
    border_size = 1,
    col = {
      active_border = { colors = { "rgba(3b4a63ff)", "rgba(3b4a63ff)" }, angle = 45 },
      inactive_border = "rgba(000000b0)",
    },
    layout = "scrolling",
  },

  decoration = {
    rounding = 5,
    rounding_power = 2,
    active_opacity = 1.0,
    inactive_opacity = 0.92,

    shadow = {
      enabled = ${SHADOW_ENABLED},
      range = 2,
      color = border_color("general.col.active_border", "rgba(3b4a63ff)"),
      color_inactive = border_color("general.col.inactive_border", "rgba(000000b0)"),
    },

    glow = {
      enabled = true,
      color = "rgba(3b4a63ff)",
      color_inactive = "rgba(000000b0)",
      range = 10,
      render_power = 3,
    },

    blur = {
      enabled = true,
      size = 9,
      passes = 2,
      vibrancy = 0.69,
    },
  },

  scrolling = {
    column_width = 0.69,
    fullscreen_on_one_column = false,
    focus_fit_method = 0,
    wrap_focus = false,
  },

  layers = {
    allow_new_top_layers_over_existing_fullscreen = true,
  },

  cursor = {
    no_warps = true,
    warp_on_change_workspace = 0,
    warp_on_monitor_change = 0,
    warp_on_toggle_special = 0,
    warp_back_after_non_mouse_input = false,
  },
})
EOF
)"

INPUT_BLOCK="$(cat <<EOF
hl.config({
  input = {
    -- Default 2: keep pointer focus on hovered window for scrolling without
    -- stealing keyboard focus until clicked. Use --follow-mouse 0 to disable.
    follow_mouse = ${FOLLOW_MOUSE},
  },
})
EOF
)"

BINDS_BLOCK="$(cat <<'EOF'
local qsMod = "SUPER"

-- QScrollite cards & tools
hl.bind(qsMod .. " + Space",     hl.dsp.exec_cmd("qs ipc call appmenu open"))
hl.bind(qsMod .. " + W",         hl.dsp.exec_cmd("qs ipc call switcher open"))
hl.bind(qsMod .. " + S",         hl.dsp.exec_cmd("qs ipc call qsysmon open"))
hl.bind(qsMod .. " + C",         hl.dsp.exec_cmd("qs ipc call calendar toggle"))
hl.bind(qsMod .. " + N",         hl.dsp.exec_cmd("qs ipc call qnote toggle"))
hl.bind(qsMod .. " + G",         hl.dsp.exec_cmd("qs ipc call qgoogle toggle"))
hl.bind(qsMod .. " + K",         hl.dsp.exec_cmd("qs ipc call qbindkey toggle"))
hl.bind(qsMod .. " + slash",     hl.dsp.exec_cmd("qs ipc call gdictcalc open"))
hl.bind(qsMod .. " + SHIFT + W", hl.dsp.exec_cmd("qs ipc call wallpaper open"))
hl.bind(qsMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call notifications toggleCenter"))
hl.bind(qsMod .. " + SHIFT + T", hl.dsp.exec_cmd("qs ipc call qtextpicker toggle"))
hl.bind(qsMod .. " + ALT + C",   hl.dsp.exec_cmd("qs ipc call clipboard toggle"))
hl.bind(qsMod .. " + Z",         hl.dsp.exec_cmd("systemctl --user restart quickshell.service"))

-- Scrolling layout navigation
hl.bind(qsMod .. " + left",          hl.dsp.layout("focus l"))
hl.bind(qsMod .. " + right",         hl.dsp.layout("focus r"))
hl.bind(qsMod .. " + H",             hl.dsp.layout("focus l"))
hl.bind(qsMod .. " + L",             hl.dsp.layout("focus r"))
hl.bind(qsMod .. " + SHIFT + left",  hl.dsp.layout("swapcol l"))
hl.bind(qsMod .. " + SHIFT + right", hl.dsp.layout("swapcol r"))
hl.bind(qsMod .. " + up",            hl.dsp.focus({ direction = "up" }))
hl.bind(qsMod .. " + down",          hl.dsp.focus({ direction = "down" }))
EOF
)"

# 1. Pick split Omarchy files (looknfeel.lua / input.lua) when present, else hyprland.lua.
if [[ -f "$LOOKNFEEL_LUA" && -f "$INPUT_LUA" ]]; then
  LOOKNFEEL_TARGET="$LOOKNFEEL_LUA"
  INPUT_TARGET="$INPUT_LUA"
  BINDS_TARGET="$MAIN_LUA"
else
  LOOKNFEEL_TARGET="$MAIN_LUA"
  INPUT_TARGET="$MAIN_LUA"
  BINDS_TARGET="$MAIN_LUA"
fi

# 2. Upsert look'n'feel (scrolling, border, glow/shadow, blur, layers, cursor).
upsert_lua_block "$LOOKNFEEL_TARGET" "$LOOKNFEEL_BEGIN" "$LOOKNFEEL_END" "$LOOKNFEEL_BLOCK"

# 3. Upsert input follow_mouse policy.
upsert_lua_block "$INPUT_TARGET" "$INPUT_BEGIN" "$INPUT_END" "$INPUT_BLOCK"

# 4. Upsert QScrollite keybindings (optional).
if [[ "$INCLUDE_BINDS" == "true" ]]; then
  if [[ -f "$BINDS_TARGET" ]]; then
    upsert_lua_block "$BINDS_TARGET" "$BINDS_BEGIN" "$BINDS_END" "$BINDS_BLOCK"
  else
    echo "warning: skipping keybinds; file not found: $BINDS_TARGET" >&2
  fi
fi

# 5. Optional Omarchy-specific steps (only when omarchy CLI is available).
if [[ "$SKIP_OMARCHY" == "false" ]] && command -v omarchy >/dev/null 2>&1; then
  if [[ "$DRY_RUN" == "true" ]]; then
    echo "[dry-run] Would set Omarchy default workspace layout to scrolling"
    echo "[dry-run] Would ensure omarchy.workspaces plugin shows 3 default workspaces"
  else
    omarchy hyprland workspace layout default scrolling

    USER_NAME="$(id -un)"
    PLUGIN_DIR="$CONFIG_DIR/omarchy/plugins/${USER_NAME}.workspaces"
    WORKSPACES_QML="$PLUGIN_DIR/Workspaces.qml"

    if [[ ! -f "$WORKSPACES_QML" ]]; then
      omarchy plugin clone omarchy.workspaces
    fi

    python3 - "$WORKSPACES_QML" <<'PY'
import pathlib, sys

path = pathlib.Path(sys.argv[1])
text = path.read_text(encoding="utf-8")

old_ids = "var ids = [base + 1, base + 2, base + 3, base + 4, base + 5]"
new_ids = "var ids = [base + 1, base + 2, base + 3]"

if new_ids in text and old_ids not in text:
    print(f"Already up to date: {path}")
elif old_ids in text:
    updated = text.replace(old_ids, new_ids, 1)
    updated = updated.replace(
        "// The first five of the monitor's own",
        "// The first three of the monitor's own",
        1,
    )
    path.write_text(updated, encoding="utf-8")
    print(f"Updated {path} to show 3 default workspaces")
else:
    print(f"error: could not find expected workspaceIds array in {path}", file=sys.stderr)
    sys.exit(1)
PY

    omarchy plugin validate "$PLUGIN_DIR"
  fi
fi

# 6. Reload and verify Hyprland config when running.
if [[ "$DO_RELOAD" == "true" && "$DRY_RUN" == "false" ]]; then
  if command -v hyprctl >/dev/null 2>&1 && [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]]; then
    hyprctl reload >/dev/null
    errors="$(hyprctl configerrors)"
    if [[ -n "$errors" ]]; then
      echo "Hyprland config errors:" >&2
      echo "$errors" >&2
      exit 1
    fi
    echo "Done. Hyprland reloaded with no errors."
  else
    echo "Done. Hyprland is not active in this environment; skipped reload."
  fi
elif [[ "$DRY_RUN" == "true" ]]; then
  echo "Dry run complete — no files were changed."
else
  echo "Done. Reload skipped (--no-reload)."
fi
