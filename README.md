# QScrollite

## Quickshell on Hyprland Scrolling with maximum mouse usage

A feature-packed desktop shell built with [Quickshell](https://git.outfoxxed.me/outfoxxed/quickshell) (Qt6 / QML) for Hyprland's scrolling layout.

---

## Features

- **App Launcher & Calculator (`AppMenu.qml`, `Calculator.js`, `AppSearch.js`)**
  - Instant fuzzy search across desktop applications (`.desktop` entries).
  - Built-in live math calculator with clipboard copy (`wl-copy`).
  - Automatically tracks recently launched applications.

- **Window & Workspace Switcher (`AppSwitcher.qml`, `WindowSwitcherService.qml`)**
  - Visual workspace overview with grouped windows.
  - Active window focus, window closing, and workspace navigation.
  - Built-in session controls (Lock, Logout, Reboot, Poweroff).

- **Screen Text Picker (`QTextPicker.qml`)**
  - Selects a screen region and extracts text locally with Tesseract OCR.
  - Open with `Super+Shift+C` or from the Clipboard Manager.

- **Dynamic Wallpaper Engine (`WallpaperSelector.qml`, `WallpaperService.qml`, `BackgroundLayer.qml`)**
  - Automatic directory scanner across `~/Pictures`, `~/Wallpapers`, and `~/.local/share/wallpapers`.
  - Visual grid wallpaper picker with thumbnail caching.
  - Configurable automated slideshow intervals and randomizer.

- **Native Polkit Agent (`PolkitDialog.qml`)**
  - Native Wayland authentication dialog for Polkit privilege elevation.

- **Clock & Interactive Calendar (`ClockCard.qml`, `Calendar.qml`)**
  - Large lock/idle clock display with configurable font size, color, and smooth animations.
  - Interactive monthly calendar with day/week navigation.

- **System & Power Settings (`QSetting.qml`, `apply-idle-settings.py`)**
  - Visual configuration panel for screen dim, display turn-off, and lock timeouts.

- **Screen Edge Hot Corners (`HotCorner*.qml`, `HotCornerService.qml`)**
  - Four screen corner trigger areas with cooldown protection and visual indicators.
  - Configurable actions (focus left/right, center focused window, app switcher).

- **Unified IPC & CLI Controller (`bin/qs-ctl`)**
  - Control any widget or service over IPC using a simple CLI helper.

- **Matching GTK & Qt System Theme (`apply-system-theme.py`)**
  - Applies QScrollite's dark slate-navy card palette across GTK2/3/4, `gsettings`, `xsettingsd`, KDE (`kdeglobals` / `QScrolliteDark.colors`), and `qt5ct`/`qt6ct` (with automatic backups and contrast/CSS verification).

- **Hyprland Scrolling Setup (`setup-hyprland.sh`)**
  - Idempotently configures Hyprland Lua configs (`hyprland.lua`, or split `looknfeel.lua` / `input.lua` on Omarchy) with scrolling layout (`column_width = 0.69`), QScrollite card borders/glow (`#3b4a63`), blur, layer-over-fullscreen rules, cursor no-warp settings, `follow_mouse = 2`, QScrollite IPC keybinds, and optional Omarchy workspace tweaks.

---

## Dependencies

### Core Requirements
| Dependency | Description |
|------------|-------------|
| **`quickshell`** (0.3+) | Modern Qt6-based Wayland desktop shell engine |
| **`python3`** | Required for idle settings persistence script |

### Recommended Utilities & Fonts
| Package | Purpose |
|---------|---------|
| **`wl-clipboard`** (`wl-copy`) | Copies calculator results to clipboard |
| **`gtk3`** / **`libglib2.0-bin`** (`gtk-launch`) | Launches `.desktop` applications from App Menu |
| **Nerd Font** (e.g. `MesloLGS Nerd Font`) | Icons in launcher, wallpaper picker, and dialogs |
| **`cantarell-fonts`** | Clean typography for the clock card |
| **`grim`, `slurp`, `tesseract`, `tesseract-data-eng`** | Screen capture, region selection, and English OCR for QTextPicker |

> **Note on Compositors**: This shell uses Wayland's standard `wlr-layer-shell` protocol. It can run on any Wayland compositor. Window switching and hot-corner navigation dynamically support Hyprland and Niri when present, but neither compositor is a mandatory dependency.

---

## Quick Installation

### Method 1: Automated Installer (Recommended)

Clone the repository anywhere and run the included installer:

```bash
git clone https://github.com/yourusername/quickshell-config.git
cd quickshell-config
./install.sh
```

The installer will:
1. Check dependencies and suggest package manager commands for your Linux distro.
2. Link or copy the configuration to `~/.config/quickshell`.
3. Set up default state files without overwriting existing data.
4. Symlink `qs-ctl` into `~/.local/bin/qs-ctl` for easy shortcut binding.
5. Optionally install a `quickshell.service` systemd user unit.

#### Non-Interactive / Dotfile Managers (Symlink mode)
```bash
./install.sh -y --symlink
```

---

### Method 2: Manual Installation

1. **Install Quickshell and dependencies:**
   - **Arch Linux / CachyOS / Manjaro**:
     ```bash
     sudo pacman -S quickshell wl-clipboard python gtk3 cantarell-fonts
     # If quickshell is not in official repos:
     # paru -S quickshell-git
     ```
   - **Fedora**:
     ```bash
     sudo dnf copr enable error/quickshell
     sudo dnf install quickshell wl-clipboard python3 gtk3 cantarell-fonts
     ```
   - **Ubuntu / Debian**:
     ```bash
     sudo apt update && sudo apt install wl-clipboard python3 libglib2.0-bin fonts-cantarell
     # Install quickshell from source: https://git.outfoxxed.me/outfoxxed/quickshell
     ```
   - **openSUSE**:
     ```bash
     sudo zypper install wl-clipboard python3 gtk3-tools cantarell-fonts
     ```
   - **Nix / NixOS**:
     ```bash
     nix-env -iA nixos.quickshell nixos.wl-clipboard nixos.python3
     ```

2. **Clone directly into your user configuration directory:**
   ```bash
   git clone https://github.com/yourusername/quickshell-config.git ~/.config/quickshell
   cd ~/.config/quickshell
   chmod +x apply-idle-settings.py bin/qs-ctl
   ```

3. **Initialize state files:**
   ```bash
   cp -n idle-settings.json.example idle-settings.json
   cp -n recent-apps.json.example recent-apps.json
   cp -n wallpaper-state.json.example wallpaper-state.json
   ```

---

## Running Quickshell

### Start / Stop / Restart

Using `qs-ctl`:
```bash
qs-ctl start      # Launch in background
qs-ctl status     # Check process status
qs-ctl restart    # Restart shell
qs-ctl stop       # Terminate shell
```

Or run directly:
```bash
quickshell
```

### Autostart with Systemd
If enabled during installation, run:
```bash
systemctl --user enable --now quickshell.service
```

---

## CLI & IPC Reference (`qs-ctl`)

The suite registers Quickshell IPC endpoints. You can use the `qs-ctl` wrapper or `qs ipc call <target> <method>`:

| Command | Action |
|---------|--------|
| `qs-ctl menu` | Toggle application menu / launcher |
| `qs-ctl switcher` | Toggle window and workspace switcher |
| `qs-ctl calendar` | Toggle calendar view |
| `qs-ctl clock` | Open lock/idle clock display |
| `qs-ctl wallpaper toggle` | Open wallpaper selector dialog |
| `qs-ctl wallpaper next` | Jump to next wallpaper in directory |
| `qs-ctl wallpaper prev` | Jump to previous wallpaper |
| `qs-ctl wallpaper random` | Pick a random wallpaper |
| `qs-ctl wallpaper set <file>` | Set specific wallpaper image |
| `qs-ctl hotcorner toggle` | Toggle screen edge hot corners on/off |

---

## Keybinding Examples

You can easily bind these commands to hotkeys in your compositor configuration:

### Hyprland (`hyprland.conf`)
```ini
# Shell & Menu Keybindings
bind = SUPER, Space, exec, qs-ctl menu
bind = SUPER, Tab, exec, qs-ctl switcher
bind = SUPER, C, exec, qs-ctl calendar
bind = SUPER, W, exec, qs-ctl wallpaper toggle
bind = SUPER SHIFT, W, exec, qs-ctl wallpaper next

# Autostart Quickshell
exec-once = quickshell
```

### Niri (`config.kdl`)
```kdl
binds {
    Mod+Space { spawn "qs-ctl" "menu"; }
    Mod+Tab   { spawn "qs-ctl" "switcher"; }
    Mod+C     { spawn "qs-ctl" "calendar"; }
    Mod+W     { spawn "qs-ctl" "wallpaper" "toggle"; }
}

spawn-at-startup "quickshell"
```

### Sway / Wayfire / River (`sway/config`)
```ini
bindsym Mod4+space exec qs-ctl menu
bindsym Mod4+Tab exec qs-ctl switcher
bindsym Mod4+c exec qs-ctl calendar
bindsym Mod4+w exec qs-ctl wallpaper toggle

exec quickshell
```

---

## Hyprland Setup (`setup-hyprland.sh`)

To apply the merged Hyprland Lua configuration tuned for QScrollite's scrolling layout (with automatic backups and idempotent `-- BEGIN` / `-- END` blocks):

```bash
./setup-hyprland.sh
```

Or run it as part of installation:

```bash
./install.sh --hyprland
```

What it configures:
- **Target detection**: Updates `~/.config/hypr/looknfeel.lua` and `~/.config/hypr/input.lua` when both exist (Omarchy-style split config), otherwise updates `~/.config/hypr/hyprland.lua` directly.
- **Look & Feel**: `scrolling` layout (`column_width = 0.69`, `fullscreen_on_one_column = false`, `focus_fit_method = 0`, `wrap_focus = false`), gaps (`gaps_in = 2`, `gaps_out = 3`), `border_size = 1`, QScrollite card border & glow (`rgba(3b4a63ff)` active / `rgba(000000b0)` inactive), rounding (`5`), opacity (`1.0` / `0.92`), blur, and optional border shadow (`--with-shadow`, using the `border_color()` helper).
- **Layers & Cursor**: `allow_new_top_layers_over_existing_fullscreen = true` so QScrollite cards appear above fullscreen windows, plus all `cursor` warp-disable options.
- **Input**: `follow_mouse = 2` (scroll hovered columns without stealing keyboard focus until clicked; pass `--follow-mouse 0` for Omarchy's click-only behavior).
- **QScrollite Keybinds**: All `qs ipc call ...` binds (`appmenu`, `switcher`, `qsysmon`, `calendar`, `qnote`, `qgoogle`, `qbindkey`, `gdictcalc`, `wallpaper`, `notifications`, `qtextpicker`, `clipboard`), `systemctl --user restart quickshell.service`, and scrolling column focus/swap binds.
- **Optional Omarchy steps**: When the `omarchy` CLI is installed (and `--skip-omarchy` is not set), sets scrolling as the default workspace layout and patches `omarchy.workspaces` to show 3 default workspaces.
- **Reload & Verify**: Runs `hyprctl reload` and checks `hyprctl configerrors` when inside an active Hyprland session.

```bash
./setup-hyprland.sh --dry-run          # Preview changes only
./setup-hyprland.sh --no-binds         # Skip QScrollite keybindings block
./setup-hyprland.sh --with-shadow      # Enable Omarchy-style border shadow
./setup-hyprland.sh --follow-mouse 0   # Disable hover pointer focus
./setup-hyprland.sh --skip-omarchy     # Skip Omarchy CLI steps
```

> **Note**: Idle/lock timeouts (`~/.config/hypr/hypridle.conf`) are managed separately from the shell via `QSetting.qml` and `apply-idle-settings.py`.

---

## System Theme Matching (GTK & Qt)

To keep GTK2/3/4 and Qt/KDE applications in the same color palette as QScrollite's cards, run the included script:

```bash
./apply-system-theme.py --verify
```

Or run it as part of installation:

```bash
./install.sh --theme
```

### Card Color Palette

| Role | Hex | Usage |
|------|-----|-------|
| Deep / Inset | `#070b12` | Tooltips, deep backdrops |
| View / Base | `#0b0f17` | Scroll wells, lists, text views |
| Window / Card | `#111722` | Windows, headerbars, sidebars, popovers |
| Control Surface | `#161d2a` | Buttons, text inputs, dropdowns |
| Hover / Active Tint | `#273650` / `#22334f` | Hovered buttons, checked controls |
| Borders | `#2b364a` / `#3b4a63` | Controls, dividers, card frames |
| Selection Fill | `#5476a4` (white text) | Selected items & text highlights |
| Accent / Focus | `#abc7ff` | Active glyphs, links, focus borders |
| Headings / Body / Muted / Disabled | `#e2e8f0` / `#dce5f2` / `#94a3b8` / `#657188` | Typography |
| Danger / Warning / Success | `#a83245` (`#ff6b81`) / `#b87e28` (`#e6ad58`, fg `#0b0f17`) / `#2d7a4c` (`#4ade80`) | Semantic states |

### How It Works

1. **Backups**: Before changing anything, existing files under `~/.config/{gtk-3.0,gtk-4.0,qt5ct,qt6ct,xsettingsd,kdeglobals}` and `~/.local/share/color-schemes/QScrolliteDark.colors` are copied to `~/.config/theme-backup-qscrollite/<timestamp>/`.
2. **GTK2/3/4 Theme Generation**:
   - Auto-detects the currently active dark GTK theme (or pass `--base-theme <name>`), clones it to `~/.themes/QScrollite-Dark` (leaving the original untouched), and performs property-aware color remapping so fill colors keep WCAG AA contrast (`#5476a4` for white-text fills, `#abc7ff` for text/borders/focus accents, `#0b0f17` foreground on warning fills).
   - Appends QScrollite card override rules (preserving `.titlebutton` window controls) to GTK3/GTK4 CSS.
   - Updates `~/.config/gtk-3.0/`, `~/.config/gtk-4.0/`, `gsettings` (`gtk-theme`, `color-scheme`), and `~/.config/xsettingsd/xsettingsd.conf` if present.
   - If no base dark theme is installed, still writes standalone `colors.css` and `gtk.css` overrides.
3. **Qt & KDE Synchronization**:
   - When `QT_QPA_PLATFORMTHEME=gtk3` is used (Qt6 `libqgtk3.so`), Qt apps automatically inherit the active `QScrollite-Dark` GTK3 palette (`window #111722`, `button/entry #161d2a`, `view #0b0f17`).
   - Writes `~/.config/kdeglobals` and `~/.local/share/color-schemes/QScrolliteDark.colors` for KDE/Qt apps such as Dolphin.
   - Writes `~/.config/qt5ct/colors/qscrollite.conf`, `~/.config/qt6ct/colors/qscrollite.conf`, and updates `qt5ct.conf`/`qt6ct.conf` with absolute paths (preserving existing icon theme and style).
4. **Verification**: `--verify` (or `--verify-only`) reports WCAG contrast ratios, checks for leftover legacy hex colors, and parses GTK3/GTK4 CSS via PyGObject when available.

### Common Options

```bash
./apply-system-theme.py --dry-run                 # Preview changes only
./apply-system-theme.py --base-theme pearOS-Dark-solid
./apply-system-theme.py --gtk-only                # Only update GTK2/3/4
./apply-system-theme.py --qt-only                 # Only update Qt/KDE schemes
./apply-system-theme.py --verify-only             # Verify current setup
```

To roll back, restore files from `~/.config/theme-backup-qscrollite/<timestamp>/` and switch your GTK theme back via `gsettings set org.gnome.desktop.interface gtk-theme '<previous-theme>'`.

---

## File Structure

```text
~/.config/quickshell/
├── shell.qml                    # Main entry point & IPC handler definitions
├── AppMenu.qml                  # Application launcher overlay
├── AppSearch.js                 # Search scoring & indexing logic
├── AppSwitcher.qml              # Workspace and window switcher overlay
├── BackgroundLayer.qml          # Wayland wallpaper background surface
├── Calculator.js                # Live expression calculator parser
├── Calendar.qml                 # Calendar popup widget
├── ClockCard.qml                # Lock / idle clock display
├── HotCorner*.qml               # Corner hitboxes and visual indicators
├── HotCornerService.qml         # Hot corner event coordinator
├── QSetting.qml                 # System and idle settings GUI
├── PolkitDialog.qml             # Polkit authentication agent
├── SystemActionButton.qml       # Reusable button component
├── WallpaperSelector.qml        # Wallpaper grid browser modal
├── WallpaperService.qml         # Wallpaper scanner & slideshow manager
├── WindowSwitcherService.qml    # Window manager bridge
├── apply-idle-settings.py       # Idle daemon config helper
├── apply-system-theme.py        # Applies QScrollite card palette to GTK & Qt/KDE
├── setup-hyprland.sh            # Applies QScrollite scrolling config & binds to Hyprland
├── install.sh                   # Distro installer & environment validator
├── quickshell.service           # Systemd user unit template
└── bin/
    └── qs-ctl                   # CLI & IPC control tool
```

---

## License

MIT License. See [LICENSE](LICENSE) for details.
