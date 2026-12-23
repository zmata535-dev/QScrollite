#!/usr/bin/env python3
"""Apply QScrollite's card color palette to GTK2/3/4, Qt (qt5ct/qt6ct/gtk3), and KDE.

Usage examples:
    ./apply-system-theme.py                 # Auto-detect base GTK theme and apply all
    ./apply-system-theme.py --dry-run       # Preview actions without modifying files
    ./apply-system-theme.py --verify        # Check CSS syntax, contrast, and GTK3 colors
    ./apply-system-theme.py --base-theme pearOS-Dark-solid
    ./apply-system-theme.py --gtk-only      # Update only GTK theme and configs
    ./apply-system-theme.py --qt-only       # Update only KDE/Qt color schemes
"""

from __future__ import annotations

import argparse
import configparser
import datetime as dt
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Iterable

HOME = Path.home()
CONFIG_HOME = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
DATA_HOME = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local" / "share"))
THEMES_DIR = HOME / ".themes"
BACKUP_ROOT = CONFIG_HOME / "theme-backup-qscrollite"

# QScrollite card color palette (sourced from AppMenu, QSetting, Shell* QML components)
PAL = {
    "deep": "#070b12",
    "base": "#0b0f17",
    "window": "#111722",
    "surface": "#161d2a",
    "surface_alt": "#18202d",
    "surface_pressed": "#1d2a3e",
    "hover": "#202a3a",
    "hover_strong": "#273650",
    "selected_tint": "#22334f",
    "divider": "#283448",
    "border": "#2b364a",
    "card_border": "#3b4a63",
    "accent_fill": "#5476a4",
    "accent_fill_hover": "#6588b8",
    "accent_fill_active": "#466590",
    "accent": "#abc7ff",
    "accent_fg": "#0b0f17",
    "title_fg": "#e2e8f0",
    "fg": "#dce5f2",
    "fg_muted": "#94a3b8",
    "fg_subtle": "#8092ab",
    "fg_disabled": "#657188",
    "danger": "#ff6b81",
    "danger_fill": "#a83245",
    "danger_fill_hover": "#bf3f53",
    "danger_fill_active": "#8f293a",
    "danger_light": "#ffb3ba",
    "danger_bg": "#3b1e28",
    "warning": "#e6ad58",
    "warning_fill": "#b87e28",
    "warning_light": "#f0dd89",
    "success": "#4ade80",
    "success_fill": "#2d7a4c",
    "success_light": "#86efac",
    "teal": "#70d4c4",
}

GENERAL_HEX_MAP = {
    # Surfaces (dark neutral greys -> QScrollite slate-navy)
    "#333333": PAL["window"],
    "#363636": PAL["window"],
    "#3b3b3b": PAL["surface"],
    "#3d3d3d": PAL["surface_alt"],
    "#2c2c2c": PAL["surface"],
    "#2b2b2b": PAL["surface"],
    "#2a2a2a": PAL["surface"],
    "#262626": PAL["surface"],
    "#242424": PAL["base"],
    "#222222": PAL["base"],
    "#1d1d1d": PAL["deep"],
    "#1a1a1a": PAL["deep"],
    "#161616": PAL["deep"],
    "#151515": PAL["deep"],
    "#0d0d0d": "#05080d",
    # Borders / mid greys
    "#404040": PAL["divider"],
    "#474747": PAL["border"],
    "#4d4d4d": PAL["border"],
    "#535353": PAL["card_border"],
    "#5e5c64": PAL["card_border"],
    "#626262": PAL["fg_disabled"],
    "#565656": PAL["fg_disabled"],
    # Foregrounds
    "#fdfdfd": PAL["title_fg"],
    "#f8f8f8": PAL["title_fg"],
    "#dedede": PAL["fg"],
    "#dadada": PAL["fg"],
    "#d3d7df": PAL["fg_muted"],
    "#c0bfbc": PAL["fg_muted"],
    "#b8b8b8": PAL["fg_muted"],
    "#b4b4b4": PAL["fg_muted"],
    "#afafaf": PAL["fg_subtle"],
    "#a8a8a8": PAL["fg_subtle"],
    "#999999": PAL["fg_disabled"],
    "#898989": PAL["fg_disabled"],
    # Accents (fill-safe so white text keeps WCAG AA contrast)
    "#0088ff": PAL["accent_fill"],
    "#006dcc": PAL["accent_fill_active"],
    "#0860f2": PAL["accent_fill"],
    "#156df6": PAL["accent_fill_active"],
    "#1c71d8": PAL["accent_fill_active"],
    "#2e7cf7": PAL["accent_fill_hover"],
    "#3484e2": PAL["accent_fill"],
    "#3584e4": PAL["accent_fill"],
    "#478bf8": PAL["accent_fill_hover"],
    "#5294e2": PAL["accent"],
    "#66b8ff": PAL["accent"],
    "#21517a": PAL["selected_tint"],
    "#62a0ea": PAL["accent_fill_hover"],
    "#99c1f1": PAL["accent"],
    # Semantic colors (fill-safe defaults for white text)
    "#ed5f5d": PAL["danger_fill"],
    "#ea4846": PAL["danger_fill_active"],
    "#f07674": PAL["danger_fill_hover"],
    "#f28c8b": PAL["danger_light"],
    "#e9524a": PAL["danger_fill"],
    "#ba423b": PAL["danger_fill_active"],
    "#742925": PAL["danger_bg"],
    "#e9873a": PAL["warning_fill"],
    "#f3ba4b": PAL["warning_light"],
    "#79b757": PAL["success_fill"],
    "#2ec27e": PAL["success_fill"],
}

FG_HEX_OVERRIDES = {
    "#0088ff": PAL["accent"],
    "#2e7cf7": PAL["accent"],
    "#3484e2": PAL["accent"],
    "#3584e4": PAL["accent"],
    "#478bf8": PAL["accent"],
    "#156df6": PAL["accent_fill_hover"],
    "#1c71d8": PAL["accent_fill_hover"],
    "#ed5f5d": PAL["danger"],
    "#e9524a": PAL["danger"],
    "#e9873a": PAL["warning"],
    "#79b757": PAL["success"],
}


def hex_to_rgb_tuple(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def hex_to_rgb_csv(h: str) -> str:
    r, g, b = hex_to_rgb_tuple(h)
    return f"{r},{g},{b}"


def relative_luminance(h: str) -> float:
    h = h.lstrip("#")
    vals = []
    for i in (0, 2, 4):
        s = int(h[i : i + 2], 16) / 255.0
        vals.append(s / 12.92 if s <= 0.03928 else ((s + 0.055) / 1.055) ** 2.4)
    return 0.2126 * vals[0] + 0.7152 * vals[1] + 0.0722 * vals[2]


def contrast_ratio(fg: str, bg: str) -> float:
    l1, l2 = sorted((relative_luminance(fg), relative_luminance(bg)), reverse=True)
    return (l1 + 0.05) / (l2 + 0.05)


RGBA_MAP = {
    (51, 51, 51): hex_to_rgb_tuple(PAL["window"]),
    (36, 36, 36): hex_to_rgb_tuple(PAL["base"]),
    (42, 42, 42): hex_to_rgb_tuple(PAL["surface"]),
    (222, 222, 222): hex_to_rgb_tuple(PAL["fg"]),
    (218, 218, 218): hex_to_rgb_tuple(PAL["fg"]),
    (253, 253, 253): hex_to_rgb_tuple(PAL["title_fg"]),
    (175, 175, 175): hex_to_rgb_tuple(PAL["fg_subtle"]),
    (98, 98, 98): hex_to_rgb_tuple(PAL["fg_disabled"]),
    (0, 136, 255): hex_to_rgb_tuple(PAL["accent_fill"]),
    (0, 109, 204): hex_to_rgb_tuple(PAL["accent_fill_active"]),
    (237, 95, 93): hex_to_rgb_tuple(PAL["danger_fill"]),
    (233, 135, 58): hex_to_rgb_tuple(PAL["warning_fill"]),
    (121, 183, 87): hex_to_rgb_tuple(PAL["success_fill"]),
}

NAMED_COLOR_OVERRIDES = {
    "accent_bg_color": PAL["accent_fill"],
    "accent_fg_color": "#ffffff",
    "accent_color": PAL["accent"],
    "destructive_bg_color": PAL["danger_fill"],
    "destructive_fg_color": "#ffffff",
    "destructive_color": PAL["danger"],
    "success_bg_color": PAL["success_fill"],
    "success_fg_color": "#ffffff",
    "success_color": PAL["success"],
    "warning_bg_color": PAL["warning_fill"],
    "warning_fg_color": PAL["base"],
    "warning_color": PAL["warning"],
    "error_bg_color": PAL["danger_fill"],
    "error_fg_color": "#ffffff",
    "error_color": PAL["danger"],
    "window_bg_color": PAL["window"],
    "window_fg_color": PAL["fg"],
    "view_bg_color": PAL["base"],
    "view_fg_color": PAL["fg"],
    "headerbar_bg_color": PAL["window"],
    "headerbar_fg_color": PAL["title_fg"],
    "headerbar_border_color": PAL["divider"],
    "headerbar_backdrop_color": PAL["base"],
    "sidebar_bg_color": PAL["window"],
    "sidebar_fg_color": PAL["fg"],
    "sidebar_backdrop_color": PAL["base"],
    "sidebar_border_color": PAL["divider"],
    "secondary_sidebar_bg_color": PAL["base"],
    "secondary_sidebar_fg_color": PAL["fg"],
    "secondary_sidebar_backdrop_color": PAL["window"],
    "secondary_sidebar_border_color": PAL["divider"],
    "card_bg_color": PAL["surface"],
    "card_fg_color": PAL["fg"],
    "card_shade_color": PAL["card_border"],
    "dialog_bg_color": PAL["window"],
    "dialog_fg_color": PAL["fg"],
    "popover_bg_color": PAL["window"],
    "popover_fg_color": PAL["fg"],
    "thumbnail_bg_color": PAL["surface"],
    "thumbnail_fg_color": PAL["fg"],
    "borders": PAL["border"],
    "unfocused_borders": PAL["divider"],
    "placeholder_text_color": PAL["fg_subtle"],
    "link_color": PAL["accent"],
    "theme_fg_color": PAL["fg"],
    "theme_bg_color": PAL["window"],
    "theme_base_color": PAL["base"],
    "theme_selected_bg_color": PAL["accent_fill"],
    "theme_selected_fg_color": "#ffffff",
    "fg_color": PAL["fg"],
    "bg_color": PAL["window"],
    "base_color": PAL["base"],
    "selected_bg_color": PAL["accent_fill"],
    "selected_fg_color": "#ffffff",
    "content_view_bg": PAL["base"],
    "text_view_bg": PAL["base"],
    "budgie_tasklist_indicator_color_active": PAL["accent"],
    "budgie_tasklist_indicator_color_active_window": PAL["selected_tint"],
    "budgie_tasklist_indicator_color_attention": PAL["warning"],
    "wm_border_focused": PAL["card_border"],
    "wm_border_unfocused": PAL["divider"],
    "wm_button_hover_bg": PAL["hover_strong"],
    "wm_button_active_bg": PAL["selected_tint"],
    "wm_icon_bg": PAL["fg_subtle"],
    "wm_icon_hover_bg": PAL["accent"],
    "wm_icon_active_bg": PAL["accent"],
}

GTK3_POLISH = f"""
/* === QScrollite Card Palette Overrides === */
window.background,
.background {{
  background-color: {PAL['window']};
  color: {PAL['fg']};
}}

popover.background,
popover.background > contents,
menu,
.menu,
.csd .menu,
.csd menu {{
  background-color: {PAL['window']};
  color: {PAL['fg']};
  border-color: {PAL['card_border']};
}}

entry,
entry:focus,
entry:hover {{
  background-color: {PAL['surface']};
  color: {PAL['fg']};
}}

entry:focus {{
  box-shadow: inset 0 0 0 1px {PAL['accent']};
}}

tooltip,
tooltip.background,
tooltip.background.csd {{
  background-color: rgba(7, 11, 18, 0.94);
  color: {PAL['fg']};
  border: 1px solid {PAL['card_border']};
}}

treeview.view,
textview text,
iconview,
.view {{
  background-color: {PAL['base']};
  color: {PAL['fg']};
}}

treeview.view:selected,
treeview.view:selected:focus,
iconview:selected,
iconview:selected:focus,
.view:selected,
.view:selected:focus,
row:selected,
selection,
entry selection,
textview text selection {{
  background-color: {PAL['accent_fill']};
  color: #ffffff;
}}

button:not(.flat):not(.titlebutton):not(.suggested-action):not(.destructive-action) {{
  background-color: {PAL['surface']};
  color: {PAL['fg']};
  border-color: {PAL['border']};
}}

button:not(.flat):not(.titlebutton):not(.suggested-action):not(.destructive-action):hover {{
  background-color: {PAL['hover_strong']};
  color: {PAL['accent']};
  border-color: {PAL['accent']};
}}

button:not(.flat):not(.titlebutton):not(.suggested-action):not(.destructive-action):active,
button:not(.flat):not(.titlebutton):not(.suggested-action):not(.destructive-action):checked {{
  background-color: {PAL['selected_tint']};
  color: {PAL['accent']};
  border-color: {PAL['accent_fill']};
}}

button:not(.flat):not(.titlebutton):disabled {{
  background-color: {PAL['surface']};
  color: {PAL['fg_disabled']};
  border-color: #222936;
}}

button.flat:not(.titlebutton) {{
  background-color: transparent;
  border-color: transparent;
}}

button.flat:not(.titlebutton):hover {{
  background-color: {PAL['hover']};
  color: {PAL['accent']};
}}

button.suggested-action {{
  background-color: {PAL['accent_fill']};
  color: #ffffff;
  border-color: {PAL['accent']};
}}

button.suggested-action:hover {{
  background-color: {PAL['accent_fill_hover']};
  color: #ffffff;
}}

button.destructive-action {{
  background-color: {PAL['danger_fill']};
  color: #ffffff;
  border-color: {PAL['danger']};
}}

button.destructive-action:hover {{
  background-color: {PAL['danger_fill_hover']};
  color: #ffffff;
}}
"""

GTK4_POLISH = f"""
/* === QScrollite Card Palette Overrides (GTK4 / libadwaita) === */
:root {{
  --accent-bg-color: {PAL['accent_fill']};
  --accent-fg-color: #ffffff;
  --accent-color: {PAL['accent']};
  --destructive-bg-color: {PAL['danger_fill']};
  --destructive-fg-color: #ffffff;
  --destructive-color: {PAL['danger']};
  --success-bg-color: {PAL['success_fill']};
  --success-fg-color: #ffffff;
  --success-color: {PAL['success']};
  --warning-bg-color: {PAL['warning_fill']};
  --warning-fg-color: {PAL['base']};
  --warning-color: {PAL['warning']};
  --error-bg-color: {PAL['danger_fill']};
  --error-fg-color: #ffffff;
  --error-color: {PAL['danger']};
  --window-bg-color: {PAL['window']};
  --window-fg-color: {PAL['fg']};
  --view-bg-color: {PAL['base']};
  --view-fg-color: {PAL['fg']};
  --headerbar-bg-color: {PAL['window']};
  --headerbar-fg-color: {PAL['title_fg']};
  --headerbar-border-color: {PAL['divider']};
  --headerbar-backdrop-color: {PAL['base']};
  --sidebar-bg-color: {PAL['window']};
  --sidebar-fg-color: {PAL['fg']};
  --sidebar-backdrop-color: {PAL['base']};
  --sidebar-border-color: {PAL['divider']};
  --secondary-sidebar-bg-color: {PAL['base']};
  --secondary-sidebar-fg-color: {PAL['fg']};
  --card-bg-color: {PAL['surface']};
  --card-fg-color: {PAL['fg']};
  --card-shade-color: {PAL['card_border']};
  --dialog-bg-color: {PAL['window']};
  --dialog-fg-color: {PAL['fg']};
  --popover-bg-color: {PAL['window']};
  --popover-fg-color: {PAL['fg']};
  --thumbnail-bg-color: {PAL['surface']};
  --thumbnail-fg-color: {PAL['fg']};
}}

popover > contents {{
  background-color: {PAL['window']};
  color: {PAL['fg']};
  border: 1px solid {PAL['card_border']};
}}

tooltip,
tooltip.background {{
  background-color: rgba(7, 11, 18, 0.94);
  color: {PAL['fg']};
  border: 1px solid {PAL['card_border']};
}}

entry {{
  background-color: {PAL['surface']};
  color: {PAL['fg']};
}}

entry:focus-within {{
  box-shadow: inset 0 0 0 1px {PAL['accent']};
}}

selection,
entry selection,
textview text selection {{
  background-color: {PAL['accent_fill']};
  color: #ffffff;
}}
"""

HEX_RE = re.compile(r"#[0-9a-fA-F]{6}\b")
RGBA_RE = re.compile(r"rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(\s*,\s*[\d.]+)?\s*\)")
DEFINE_RE = re.compile(r"^(@define-color\s+([a-zA-Z0-9_]+)\s+)(.+?)(;.*)$")
FG_PROPS_RE = re.compile(
    r"^\s*(color|border-color|border-(?:top|bottom|left|right)-color|"
    r"outline-color|caret-color|-gtk-secondary-caret-color|"
    r"text-decoration-color|icon-color)\s*:",
    re.IGNORECASE,
)


def recolor_line(line: str) -> str:
    m = DEFINE_RE.match(line)
    if m and m.group(2) in NAMED_COLOR_OVERRIDES:
        return f"{m.group(1)}{NAMED_COLOR_OVERRIDES[m.group(2)]}{m.group(4)}"
    is_fg = bool(FG_PROPS_RE.match(line))

    def repl_hex(match: re.Match[str]) -> str:
        low = match.group(0).lower()
        if is_fg and low in FG_HEX_OVERRIDES:
            return FG_HEX_OVERRIDES[low]
        return GENERAL_HEX_MAP.get(low, match.group(0))

    def repl_rgba(match: re.Match[str]) -> str:
        rgb = (int(match.group(1)), int(match.group(2)), int(match.group(3)))
        alpha = match.group(4)
        if rgb in RGBA_MAP:
            nr, ng, nb = RGBA_MAP[rgb]
            if is_fg and rgb == (0, 136, 255):
                nr, ng, nb = hex_to_rgb_tuple(PAL["accent"])
            if alpha:
                return f"rgba({nr}, {ng}, {nb}{alpha})"
            return f"rgb({nr}, {ng}, {nb})"
        return match.group(0)

    return RGBA_RE.sub(repl_rgba, HEX_RE.sub(repl_hex, line))


def recolor_file(path: Path, suffix: str = "") -> None:
    text = path.read_text(encoding="utf-8")
    out = "\n".join(recolor_line(line) for line in text.splitlines())
    if text.endswith("\n"):
        out += "\n"
    if suffix:
        out += suffix
    path.write_text(out, encoding="utf-8")


def gtk_colors_css() -> str:
    return f"""/* QScrollite Card Palette */
@define-color accent_color {PAL['accent']};
@define-color accent_bg_color {PAL['accent_fill']};
@define-color accent_fg_color #ffffff;

@define-color destructive_color {PAL['danger']};
@define-color destructive_bg_color {PAL['danger_fill']};
@define-color destructive_fg_color #ffffff;

@define-color error_color {PAL['danger']};
@define-color error_bg_color {PAL['danger_fill']};
@define-color error_fg_color #ffffff;

@define-color warning_color {PAL['warning']};
@define-color warning_bg_color {PAL['warning_fill']};
@define-color warning_fg_color {PAL['base']};

@define-color success_color {PAL['success']};
@define-color success_bg_color {PAL['success_fill']};
@define-color success_fg_color #ffffff;

@define-color window_bg_color {PAL['window']};
@define-color window_fg_color {PAL['fg']};

@define-color view_bg_color {PAL['base']};
@define-color view_fg_color {PAL['fg']};

@define-color headerbar_bg_color {PAL['window']};
@define-color headerbar_fg_color {PAL['title_fg']};
@define-color headerbar_border_color {PAL['divider']};
@define-color headerbar_backdrop_color {PAL['base']};

@define-color sidebar_bg_color {PAL['window']};
@define-color sidebar_fg_color {PAL['fg']};
@define-color sidebar_backdrop_color {PAL['base']};
@define-color sidebar_border_color {PAL['divider']};

@define-color secondary_sidebar_bg_color {PAL['base']};
@define-color secondary_sidebar_fg_color {PAL['fg']};

@define-color card_bg_color {PAL['surface']};
@define-color card_fg_color {PAL['fg']};
@define-color card_shade_color {PAL['card_border']};

@define-color dialog_bg_color {PAL['window']};
@define-color dialog_fg_color {PAL['fg']};

@define-color popover_bg_color {PAL['window']};
@define-color popover_fg_color {PAL['fg']};

@define-color borders {PAL['border']};
@define-color unfocused_borders {PAL['divider']};

@define-color theme_bg_color {PAL['window']};
@define-color theme_fg_color {PAL['fg']};
@define-color theme_base_color {PAL['base']};
@define-color theme_text_color {PAL['fg']};
@define-color theme_selected_bg_color {PAL['accent_fill']};
@define-color theme_selected_fg_color #ffffff;

/* Breeze-compat aliases used by KDE/Qt portals */
@define-color borders_breeze {PAL['card_border']};
@define-color content_view_bg_breeze {PAL['base']};
@define-color error_color_backdrop_breeze {PAL['danger']};
@define-color error_color_breeze {PAL['danger']};
@define-color error_color_insensitive_backdrop_breeze {PAL['danger_bg']};
@define-color error_color_insensitive_breeze {PAL['danger_bg']};
@define-color insensitive_base_color_breeze {PAL['deep']};
@define-color insensitive_base_fg_color_breeze {PAL['fg_disabled']};
@define-color insensitive_bg_color_breeze {PAL['window']};
@define-color insensitive_borders_breeze {PAL['divider']};
@define-color insensitive_fg_color_breeze {PAL['fg_disabled']};
@define-color insensitive_selected_bg_color_breeze {PAL['surface']};
@define-color insensitive_selected_fg_color_breeze {PAL['fg_disabled']};
@define-color insensitive_unfocused_bg_color_breeze {PAL['window']};
@define-color insensitive_unfocused_fg_color_breeze {PAL['fg_disabled']};
@define-color insensitive_unfocused_selected_bg_color_breeze {PAL['surface']};
@define-color insensitive_unfocused_selected_fg_color_breeze {PAL['fg_disabled']};
@define-color link_color_breeze {PAL['accent']};
@define-color link_visited_color_breeze {PAL['fg_subtle']};
@define-color success_color_backdrop_breeze {PAL['success']};
@define-color success_color_breeze {PAL['success']};
@define-color success_color_insensitive_backdrop_breeze #1d4230;
@define-color success_color_insensitive_breeze #1d4230;
@define-color theme_base_color_breeze {PAL['base']};
@define-color theme_bg_color_breeze {PAL['window']};
@define-color theme_button_background_backdrop_breeze {PAL['surface']};
@define-color theme_button_background_backdrop_insensitive_breeze {PAL['surface']};
@define-color theme_button_background_insensitive_breeze {PAL['surface']};
@define-color theme_button_background_normal_breeze {PAL['surface']};
@define-color theme_button_decoration_focus_backdrop_breeze {PAL['accent']};
@define-color theme_button_decoration_focus_backdrop_insensitive_breeze {PAL['border']};
@define-color theme_button_decoration_focus_breeze {PAL['accent']};
@define-color theme_button_decoration_focus_insensitive_breeze {PAL['border']};
@define-color theme_button_decoration_hover_backdrop_breeze {PAL['accent']};
@define-color theme_button_decoration_hover_backdrop_insensitive_breeze {PAL['border']};
@define-color theme_button_decoration_hover_breeze {PAL['accent']};
@define-color theme_button_decoration_hover_insensitive_breeze {PAL['border']};
@define-color theme_button_foreground_active_backdrop_breeze {PAL['accent']};
@define-color theme_button_foreground_active_backdrop_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_button_foreground_active_breeze {PAL['accent']};
@define-color theme_button_foreground_active_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_button_foreground_backdrop_breeze {PAL['fg']};
@define-color theme_button_foreground_backdrop_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_button_foreground_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_button_foreground_normal_breeze {PAL['fg']};
@define-color theme_fg_color_breeze {PAL['fg']};
@define-color theme_header_background_backdrop_breeze {PAL['base']};
@define-color theme_header_background_breeze {PAL['window']};
@define-color theme_header_background_light_breeze {PAL['surface']};
@define-color theme_header_foreground_backdrop_breeze {PAL['fg_muted']};
@define-color theme_header_foreground_breeze {PAL['title_fg']};
@define-color theme_header_foreground_insensitive_backdrop_breeze {PAL['fg_disabled']};
@define-color theme_header_foreground_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_hovering_selected_bg_color_breeze {PAL['accent_fill_hover']};
@define-color theme_selected_bg_color_breeze {PAL['accent_fill']};
@define-color theme_selected_fg_color_breeze #ffffff;
@define-color theme_text_color_breeze {PAL['fg']};
@define-color theme_titlebar_background_backdrop_breeze {PAL['base']};
@define-color theme_titlebar_background_breeze {PAL['window']};
@define-color theme_titlebar_background_light_breeze {PAL['surface']};
@define-color theme_titlebar_foreground_backdrop_breeze {PAL['fg_muted']};
@define-color theme_titlebar_foreground_breeze {PAL['title_fg']};
@define-color theme_titlebar_foreground_insensitive_backdrop_breeze {PAL['fg_disabled']};
@define-color theme_titlebar_foreground_insensitive_breeze {PAL['fg_disabled']};
@define-color theme_unfocused_base_color_breeze {PAL['base']};
@define-color theme_unfocused_bg_color_breeze {PAL['window']};
@define-color theme_unfocused_fg_color_breeze {PAL['fg']};
@define-color theme_unfocused_selected_bg_color_alt_breeze {PAL['selected_tint']};
@define-color theme_unfocused_selected_bg_color_breeze {PAL['selected_tint']};
@define-color theme_unfocused_selected_fg_color_breeze {PAL['fg']};
@define-color theme_unfocused_text_color_breeze {PAL['fg']};
@define-color theme_unfocused_view_bg_color_breeze {PAL['base']};
@define-color theme_unfocused_view_text_color_breeze {PAL['fg_subtle']};
@define-color theme_view_active_decoration_color_breeze {PAL['accent']};
@define-color theme_view_hover_decoration_color_breeze {PAL['accent_fill']};
@define-color tooltip_background_breeze {PAL['deep']};
@define-color tooltip_border_breeze {PAL['card_border']};
@define-color tooltip_text_breeze {PAL['fg']};
@define-color unfocused_borders_breeze {PAL['divider']};
@define-color unfocused_insensitive_borders_breeze {PAL['divider']};
@define-color warning_color_backdrop_breeze {PAL['warning']};
@define-color warning_color_breeze {PAL['warning']};
@define-color warning_color_insensitive_backdrop_breeze #523b1c;
@define-color warning_color_insensitive_breeze #523b1c;
"""


def qt_color_scheme_text() -> str:
    active = [
        PAL["fg"],              # windowText
        PAL["surface"],         # button
        PAL["card_border"],     # light
        PAL["border"],          # midlight
        PAL["deep"],            # dark
        PAL["divider"],         # mid
        PAL["fg"],              # text
        PAL["title_fg"],        # brightText
        PAL["fg"],              # buttonText
        PAL["base"],            # base
        PAL["window"],          # window
        "#05080d",              # shadow
        PAL["accent_fill"],     # highlight
        "#ffffff",              # highlightedText
        PAL["accent"],          # link
        PAL["fg_muted"],        # linkVisited
        PAL["surface"],         # alternateBase
        PAL["window"],          # noRole
        PAL["deep"],            # toolTipBase
        PAL["fg"],              # toolTipText
        PAL["fg_subtle"],       # placeholderText
        PAL["accent"],          # accent
    ]
    disabled = list(active)
    disabled[0] = PAL["fg_disabled"]
    disabled[6] = PAL["fg_disabled"]
    disabled[8] = PAL["fg_disabled"]
    disabled[12] = PAL["surface"]
    disabled[13] = PAL["fg_disabled"]
    disabled[20] = PAL["fg_disabled"]

    inactive = list(active)
    inactive[12] = PAL["selected_tint"]
    inactive[13] = PAL["fg"]

    return (
        "[ColorScheme]\n"
        f"active_colors={', '.join(active)}\n"
        f"disabled_colors={', '.join(disabled)}\n"
        f"inactive_colors={', '.join(inactive)}\n"
    )


def kde_colors_text(include_widget_style: bool = True) -> str:
    c = hex_to_rgb_csv
    widget_style_line = "widgetStyle=Fusion\n" if include_widget_style else ""
    return f"""[KDE]
contrast=4
{widget_style_line}
[General]
ColorScheme=QScrolliteDark
Name=QScrollite Dark

[ColorEffects:Disabled]
Color={c(PAL['deep'])}
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color={c(PAL['divider'])}
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

[Colors:Button]
BackgroundAlternate={c(PAL['hover'])}
BackgroundNormal={c(PAL['surface'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:Complementary]
BackgroundAlternate={c(PAL['surface'])}
BackgroundNormal={c(PAL['deep'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:Header]
BackgroundAlternate={c(PAL['base'])}
BackgroundNormal={c(PAL['window'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['title_fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:Header][Inactive]
BackgroundAlternate={c(PAL['window'])}
BackgroundNormal={c(PAL['base'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_disabled'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg_muted'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:Selection]
BackgroundAlternate={c(PAL['selected_tint'])}
BackgroundNormal={c(PAL['accent_fill'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive=255,255,255
ForegroundInactive={c(PAL['fg'])}
ForegroundLink=255,255,255
ForegroundNegative={c(PAL['danger_light'])}
ForegroundNeutral={c(PAL['warning_light'])}
ForegroundNormal=255,255,255
ForegroundPositive={c(PAL['success_light'])}
ForegroundVisited={c(PAL['fg'])}

[Colors:Tooltip]
BackgroundAlternate={c(PAL['window'])}
BackgroundNormal={c(PAL['deep'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:View]
BackgroundAlternate={c(PAL['surface'])}
BackgroundNormal={c(PAL['base'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent_fill'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[Colors:Window]
BackgroundAlternate={c(PAL['surface'])}
BackgroundNormal={c(PAL['window'])}
DecorationFocus={c(PAL['accent'])}
DecorationHover={c(PAL['accent'])}
ForegroundActive={c(PAL['accent'])}
ForegroundInactive={c(PAL['fg_subtle'])}
ForegroundLink={c(PAL['accent'])}
ForegroundNegative={c(PAL['danger'])}
ForegroundNeutral={c(PAL['warning'])}
ForegroundNormal={c(PAL['fg'])}
ForegroundPositive={c(PAL['success'])}
ForegroundVisited={c(PAL['fg_muted'])}

[WM]
activeBackground={c(PAL['window'])}
activeBlend={c(PAL['card_border'])}
activeForeground={c(PAL['title_fg'])}
inactiveBackground={c(PAL['base'])}
inactiveBlend={c(PAL['divider'])}
inactiveForeground={c(PAL['fg_subtle'])}
"""


def find_theme_dir(name: str) -> Path | None:
    search_roots = [THEMES_DIR, DATA_HOME / "themes", Path("/usr/share/themes")]
    for root in search_roots:
        candidate = root / name
        if (candidate / "gtk-3.0").exists() or (candidate / "gtk-4.0").exists():
            return candidate
    return None


def read_current_gtk_setting(key: str) -> str | None:
    settings = CONFIG_HOME / "gtk-3.0" / "settings.ini"
    if settings.exists():
        parser = configparser.ConfigParser(interpolation=None)
        try:
            parser.read(settings, encoding="utf-8")
            val = parser.get("Settings", key, fallback="").strip()
            if val:
                return val
        except configparser.Error:
            pass
    return None


def detect_base_theme(requested: str | None, target_name: str) -> Path | None:
    if requested:
        path = find_theme_dir(requested)
        if not path:
            raise FileNotFoundError(f"Requested base GTK theme not found: {requested}")
        return path

    candidates: list[str] = []
    current = read_current_gtk_setting("gtk-theme-name")
    if current and current != target_name:
        candidates.append(current)
    candidates.extend(["pearOS-Dark-solid", "pearOS-Dark", "Adwaita-dark"])
    for name in candidates:
        path = find_theme_dir(name)
        if path and path.name != target_name:
            return path
    return None


def update_settings_ini(path: Path, theme_name: str, dry_run: bool) -> None:
    if path.exists():
        text = path.read_text(encoding="utf-8")
    else:
        text = "[Settings]\n"

    if re.search(r"^\[Settings\]\s*$", text, flags=re.M) is None:
        text = "[Settings]\n" + text

    if re.search(r"^gtk-theme-name=.*$", text, flags=re.M):
        text = re.sub(r"^gtk-theme-name=.*$", f"gtk-theme-name={theme_name}", text, flags=re.M)
    else:
        text = text.rstrip("\n") + f"\ngtk-theme-name={theme_name}\n"

    if re.search(r"^gtk-application-prefer-dark-theme=.*$", text, flags=re.M):
        text = re.sub(r"^gtk-application-prefer-dark-theme=.*$", "gtk-application-prefer-dark-theme=1", text, flags=re.M)
    else:
        text = text.rstrip("\n") + "\ngtk-application-prefer-dark-theme=1\n"

    if dry_run:
        print(f"[dry-run] Would update {path}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def backup_files(paths: Iterable[Path], backup_dir: Path, dry_run: bool) -> None:
    copied = 0
    for src in paths:
        if not src.exists():
            continue
        try:
            rel = src.relative_to(CONFIG_HOME)
        except ValueError:
            rel = Path(src.name)
        dst = backup_dir / rel
        if dry_run:
            print(f"[dry-run] Would back up {src} -> {dst}")
        else:
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)
        copied += 1
    if copied and not dry_run:
        print(f"Backed up {copied} existing config file(s) to {backup_dir}")


def update_qtct_conf(path: Path, color_scheme_path: Path, icon_theme: str | None, dry_run: bool) -> None:
    existing_icon = icon_theme or read_current_gtk_setting("gtk-icon-theme-name")
    existing_style = "Fusion"
    existing_dialogs = "gtk3"

    if path.exists():
        parser = configparser.ConfigParser(interpolation=None)
        try:
            parser.read(path, encoding="utf-8")
            if not icon_theme:
                found_icon = parser.get("Appearance", "icon_theme", fallback="").strip()
                if found_icon:
                    existing_icon = found_icon
            found_style = parser.get("Appearance", "style", fallback="").strip()
            if found_style:
                existing_style = found_style
            found_dialogs = parser.get("Appearance", "standard_dialogs", fallback="").strip()
            if found_dialogs:
                existing_dialogs = found_dialogs
        except configparser.Error:
            pass

    lines = [
        "[Appearance]",
        f"color_scheme_path={color_scheme_path}",
        "custom_palette=true",
    ]
    if existing_icon:
        lines.append(f"icon_theme={existing_icon}")
    lines.extend([
        f"standard_dialogs={existing_dialogs}",
        f"style={existing_style}",
    ])
    content = "\n".join(lines) + "\n"

    if dry_run:
        print(f"[dry-run] Would write {path}")
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")


def apply_gtk(
    base_theme: Path | None,
    theme_name: str,
    skip_gsettings: bool,
    dry_run: bool,
) -> None:
    dst_theme = THEMES_DIR / theme_name
    gtk3_dir = CONFIG_HOME / "gtk-3.0"
    gtk4_dir = CONFIG_HOME / "gtk-4.0"

    if base_theme is not None:
        print(f"Cloning and recoloring base GTK theme: {base_theme} -> {dst_theme}")
        if not dry_run:
            THEMES_DIR.mkdir(parents=True, exist_ok=True)
            if dst_theme.exists():
                shutil.rmtree(dst_theme)
            shutil.copytree(base_theme, dst_theme)

            idx = dst_theme / "index.theme"
            if idx.exists():
                idx_text = idx.read_text(encoding="utf-8")
                idx_text = idx_text.replace(base_theme.name, theme_name)
                idx_text = re.sub(
                    r"^Comment=.*$",
                    "Comment=QScrollite Dark Theme (matched to QScrollite card palette)",
                    idx_text,
                    flags=re.M,
                )
                idx.write_text(idx_text, encoding="utf-8")

            for css_name in ("gtk.css", "gtk-dark.css"):
                css3 = dst_theme / "gtk-3.0" / css_name
                if css3.exists():
                    recolor_file(css3, GTK3_POLISH)
                css4 = dst_theme / "gtk-4.0" / css_name
                if css4.exists():
                    recolor_file(css4, GTK4_POLISH)

            gtk2_dir = dst_theme / "gtk-2.0"
            if gtk2_dir.exists():
                for rc in gtk2_dir.glob("*.rc"):
                    recolor_file(rc)
                gtkrc = gtk2_dir / "gtkrc"
                if gtkrc.exists():
                    recolor_file(gtkrc)
    else:
        print("No base dark GTK theme found; applying standalone GTK3/GTK4 CSS overrides only.")

    if dry_run:
        print(f"[dry-run] Would write {gtk3_dir / 'colors.css'} and {gtk3_dir / 'gtk.css'}")
        print(f"[dry-run] Would write {gtk4_dir / 'colors.css'} and {gtk4_dir / 'gtk.css'}")
    else:
        gtk3_dir.mkdir(parents=True, exist_ok=True)
        (gtk3_dir / "colors.css").write_text(gtk_colors_css(), encoding="utf-8")
        (gtk3_dir / "gtk.css").write_text("@import 'colors.css';\n" + GTK3_POLISH, encoding="utf-8")

        gtk4_dir.mkdir(parents=True, exist_ok=True)
        (gtk4_dir / "colors.css").write_text(gtk_colors_css(), encoding="utf-8")
        themed_gtk4 = dst_theme / "gtk-4.0" / "gtk.css"
        themed_gtk4_dark = dst_theme / "gtk-4.0" / "gtk-dark.css"
        if themed_gtk4.exists():
            shutil.copy2(themed_gtk4, gtk4_dir / "gtk.css")
            if themed_gtk4_dark.exists():
                shutil.copy2(themed_gtk4_dark, gtk4_dir / "gtk-Dark.css")
        else:
            (gtk4_dir / "gtk.css").write_text("@import 'colors.css';\n" + GTK4_POLISH, encoding="utf-8")

    effective_theme = theme_name if base_theme is not None else (read_current_gtk_setting("gtk-theme-name") or theme_name)
    update_settings_ini(gtk3_dir / "settings.ini", effective_theme, dry_run)
    update_settings_ini(gtk4_dir / "settings.ini", effective_theme, dry_run)

    xs = CONFIG_HOME / "xsettingsd" / "xsettingsd.conf"
    if xs.exists():
        if dry_run:
            print(f"[dry-run] Would update Net/ThemeName in {xs}")
        else:
            txt = xs.read_text(encoding="utf-8")
            if 'Net/ThemeName' in txt:
                txt = re.sub(r'Net/ThemeName\s+"[^"]*"', f'Net/ThemeName "{effective_theme}"', txt)
                xs.write_text(txt, encoding="utf-8")

    if not skip_gsettings and shutil.which("gsettings"):
        cmds = [
            ["gsettings", "set", "org.gnome.desktop.interface", "gtk-theme", effective_theme],
            ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"],
        ]
        for cmd in cmds:
            if dry_run:
                print(f"[dry-run] Would run: {' '.join(cmd)}")
            else:
                res = subprocess.run(cmd, check=False, capture_output=True, text=True)
                if res.returncode != 0:
                    print(f"[warn] {' '.join(cmd)} failed: {res.stderr.strip()}", file=sys.stderr)


def apply_qt(icon_theme: str | None, dry_run: bool) -> None:
    color_schemes_dir = DATA_HOME / "color-schemes"
    kde_scheme_path = color_schemes_dir / "QScrolliteDark.colors"
    kdeglobals_path = CONFIG_HOME / "kdeglobals"
    qt5_scheme = CONFIG_HOME / "qt5ct" / "colors" / "qscrollite.conf"
    qt6_scheme = CONFIG_HOME / "qt6ct" / "colors" / "qscrollite.conf"

    if dry_run:
        print(f"[dry-run] Would write {kde_scheme_path}")
        print(f"[dry-run] Would write {kdeglobals_path}")
        print(f"[dry-run] Would write {qt5_scheme}")
        print(f"[dry-run] Would write {qt6_scheme}")
    else:
        color_schemes_dir.mkdir(parents=True, exist_ok=True)
        kde_scheme_path.write_text(kde_colors_text(include_widget_style=False), encoding="utf-8")
        kdeglobals_path.parent.mkdir(parents=True, exist_ok=True)
        kdeglobals_path.write_text(kde_colors_text(include_widget_style=True), encoding="utf-8")

        qt5_scheme.parent.mkdir(parents=True, exist_ok=True)
        qt5_scheme.write_text(qt_color_scheme_text(), encoding="utf-8")
        qt6_scheme.parent.mkdir(parents=True, exist_ok=True)
        qt6_scheme.write_text(qt_color_scheme_text(), encoding="utf-8")

    update_qtct_conf(CONFIG_HOME / "qt5ct" / "qt5ct.conf", qt5_scheme, icon_theme, dry_run)
    update_qtct_conf(CONFIG_HOME / "qt6ct" / "qt6ct.conf", qt6_scheme, icon_theme, dry_run)


def verify(theme_name: str) -> int:
    print("=== Contrast Ratios ===")
    pairs = [
        ("body on window", PAL["fg"], PAL["window"]),
        ("body on base", PAL["fg"], PAL["base"]),
        ("body on surface", PAL["fg"], PAL["surface"]),
        ("title on window", PAL["title_fg"], PAL["window"]),
        ("accent on surface", PAL["accent"], PAL["surface"]),
        ("accent on hover", PAL["accent"], PAL["hover_strong"]),
        ("white on selection fill", "#ffffff", PAL["accent_fill"]),
        ("white on danger fill", "#ffffff", PAL["danger_fill"]),
        ("white on success fill", "#ffffff", PAL["success_fill"]),
        ("base on warning fill", PAL["base"], PAL["warning_fill"]),
        ("muted on window", PAL["fg_muted"], PAL["window"]),
        ("subtle on surface", PAL["fg_subtle"], PAL["surface"]),
    ]
    failed = 0
    for label, fg, bg in pairs:
        ratio = contrast_ratio(fg, bg)
        status = "OK" if ratio >= 4.5 else "LOW"
        if status != "OK":
            failed += 1
        print(f"  [{status}] {label:24s} {fg}/{bg}  {ratio:.2f}:1")

    css_targets = [
        THEMES_DIR / theme_name / "gtk-3.0" / "gtk.css",
        THEMES_DIR / theme_name / "gtk-4.0" / "gtk.css",
        CONFIG_HOME / "gtk-3.0" / "gtk.css",
        CONFIG_HOME / "gtk-4.0" / "gtk.css",
    ]
    print("\n=== CSS Leftover Check ===")
    old_hexes = {"#333333", "#242424", "#0088ff", "#2e7cf7", "#dedede", "#dadada", "#ed5f5d", "#e9873a", "#2a2a2a", "#3484e2"}
    for p in css_targets:
        if not p.exists():
            continue
        found = sorted({h.lower() for h in HEX_RE.findall(p.read_text(encoding="utf-8"))} & old_hexes)
        print(f"  {p}: {'NONE' if not found else ', '.join(found)}")

    for gtk_ver in ("3.0", "4.0"):
        paths = [p for p in css_targets if p.exists() and f"gtk-{gtk_ver}" in str(p)]
        if not paths:
            continue
        try:
            code = (
                "import gi, sys\n"
                f"gi.require_version('Gtk', '{gtk_ver}')\n"
                "from gi.repository import Gtk\n"
                "errs = []\n"
                "for p in sys.argv[1:]:\n"
                "    prov = Gtk.CssProvider()\n"
                "    prov.connect('parsing-error', lambda pr, sec, err, path=p: errs.append(f'{path}: {err.message}'))\n"
                "    prov.load_from_path(p)\n"
                "print(len(errs))\n"
                "for e in errs[:10]: print(e)\n"
            )
            res = subprocess.run([sys.executable, "-c", code, *(str(p) for p in paths)], capture_output=True, text=True)
            if res.returncode == 0:
                lines = [ln for ln in res.stdout.splitlines() if ln.strip()]
                err_count = lines[0] if lines else "0"
                print(f"\n=== GTK {gtk_ver} CSS Parse ===")
                print(f"  Parse errors: {err_count}")
                for extra in lines[1:]:
                    print(f"  {extra}")
                if err_count != "0":
                    failed += 1
        except Exception as exc:  # pragma: no cover
            print(f"  [skip] GTK {gtk_ver} parse check unavailable: {exc}")

    return 1 if failed else 0


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(
        description="Apply the QScrollite card color palette to GTK2/3/4, Qt, and KDE configs."
    )
    p.add_argument("--base-theme", help="Base dark GTK theme name to clone and recolor (auto-detected if omitted).")
    p.add_argument("--theme-name", default="QScrollite-Dark", help="Name for the generated GTK theme (default: QScrollite-Dark).")
    p.add_argument("--icon-theme", help="Override icon theme written to qt5ct/qt6ct (preserves existing if omitted).")
    p.add_argument("--gtk-only", action="store_true", help="Apply only GTK2/3/4 theme and settings.")
    p.add_argument("--qt-only", action="store_true", help="Apply only Qt/KDE color schemes.")
    p.add_argument("--skip-gsettings", action="store_true", help="Do not call gsettings.")
    p.add_argument("--no-backup", action="store_true", help="Do not back up existing config files.")
    p.add_argument("--dry-run", action="store_true", help="Show what would change without modifying files.")
    p.add_argument("--verify", action="store_true", help="Run contrast and CSS verification after (or without) applying.")
    p.add_argument("--verify-only", action="store_true", help="Run verification without modifying files.")
    return p.parse_args()


def main() -> int:
    args = parse_args()

    if args.verify_only:
        return verify(args.theme_name)

    if args.gtk_only and args.qt_only:
        print("Error: --gtk-only and --qt-only are mutually exclusive.", file=sys.stderr)
        return 2

    do_gtk = not args.qt_only
    do_qt = not args.gtk_only

    to_backup: list[Path] = []
    if do_gtk:
        to_backup.extend([
            CONFIG_HOME / "gtk-3.0" / "settings.ini",
            CONFIG_HOME / "gtk-3.0" / "gtk.css",
            CONFIG_HOME / "gtk-3.0" / "colors.css",
            CONFIG_HOME / "gtk-4.0" / "settings.ini",
            CONFIG_HOME / "gtk-4.0" / "gtk.css",
            CONFIG_HOME / "gtk-4.0" / "colors.css",
            CONFIG_HOME / "xsettingsd" / "xsettingsd.conf",
        ])
    if do_qt:
        to_backup.extend([
            CONFIG_HOME / "kdeglobals",
            DATA_HOME / "color-schemes" / "QScrolliteDark.colors",
            CONFIG_HOME / "qt5ct" / "qt5ct.conf",
            CONFIG_HOME / "qt5ct" / "colors" / "qscrollite.conf",
            CONFIG_HOME / "qt6ct" / "qt6ct.conf",
            CONFIG_HOME / "qt6ct" / "colors" / "qscrollite.conf",
        ])

    if not args.no_backup:
        stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S")
        backup_files(to_backup, BACKUP_ROOT / stamp, args.dry_run)

    if do_gtk:
        base_theme = detect_base_theme(args.base_theme, args.theme_name)
        apply_gtk(base_theme, args.theme_name, args.skip_gsettings, args.dry_run)

    if do_qt:
        apply_qt(args.icon_theme, args.dry_run)

    if args.dry_run:
        print("\nDry run complete — no files were changed.")
    else:
        print("\nDone! Reopen running GTK/Qt apps to pick up the QScrollite card palette.")

    if args.verify and not args.dry_run:
        print()
        return verify(args.theme_name)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
