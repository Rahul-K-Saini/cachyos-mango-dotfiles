# CachyOS + MangoWM Dotfiles

Minimal, low-RAM Wayland tiling desktop built on **CachyOS** + **MangoWM** (~180–230 MB idle RAM, `FiraCode Nerd Font`).

## Stack
- **Compositor / WM:** `mangowm` (Dwindle default layout, zoom/slide animations)
- **Top Bar:** `waybar` (Victoria-inspired 3-island layout, live MangoWM layout badge, compact Wi-Fi popup)
- **App Launcher & Pickers:** `fuzzel` (Spotlight-style rounded card, inline wallpaper thumbnail picker, theme switcher, clipboard history)
- **Notifications:** `mako`
- **Terminal:** `foot` (`foot-server.socket` + `footclient`)
- **Power Menu:** `wlogout` (transparent overlay with Hibernate, Suspend, Reboot, Shutdown, Logout)
- **Clipboard History:** `cliphist` + `wl-paste`
- **Wallpaper:** `swaybg` (static ~3 MB RAM)
- **Login Manager:** `ly` (`ly@tty2.service`)
- **Idle Daemon:** `swayidle` (dim 2.5m -> `hyprlock` 5m -> suspend 10m)
- **AI Agent Launcher:** Lazy-loaded `fuzzel` picker (`agy`, `claude`, `codex`, `copilot`, `opencode`, `gemini`)

## Keybindings
| Shortcut | Action |
| :--- | :--- |
| `Super + Return` | Open `footclient` terminal |
| `Super + Space` / `Super + D` | Open `fuzzel` app launcher |
| `Super + Q` / `Alt + F4` | Close window |
| `Super + B` / `Super + E` | LibreWolf / Yazi (`footclient yazi`) |
| `Super + A` | AI coding-agent picker (lazy-loaded) |
| `Super + 1..4` / `Super + Shift + 1..4` | Switch / move window to workspace 1–4 |
| `Super + H/J/K/L` (or Arrows) | Focus window (`+ Shift` to move) |
| `Super + V` | Toggle Dwindle horizontal/vertical split |
| `Super + N` / `Super + Shift + N` | Next / Previous tiling layout |
| `Super + F` / `Super + M` | Toggle float / fullscreen |
| `Super + W` / `Super + Shift + W` | Wallpaper + Theme picker / Theme-only picker |
| `Super + Shift + F` | System font picker (JetBrains, Fira Code, Maple, Inter, Cascadia, Geist, Fantasque) |
| `Super + C` | Clipboard history (`cliphist` + `fuzzel`) |
| `Super + Shift + S` / `Print` | Region / Full screenshot to clipboard |
| `Super + Escape` / `Super + Shift + P` | Power menu (`wlogout`) / Direct Hibernate |
| `Super + Shift + R` | Reload MangoWM config |

## Install (Symlinks)
```bash
git clone https://github.com/Rahul-K-Saini/cachyos-mango-dotfiles.git ~/dotfiles
cd ~/dotfiles && ./install.sh
```
