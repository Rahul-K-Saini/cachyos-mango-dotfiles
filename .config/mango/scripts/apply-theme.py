#!/usr/bin/env python3
"""
Zero-RAM Theme & Wallpaper Applier for MangoWM + Waybar + Fuzzel + Mako + Foot.
Supports presets (black-red, catppuccin, tokyonight) and automatic wallpaper palette extraction via ImageMagick.
"""
import colorsys
import importlib.util
import os
import pathlib
import re
import subprocess
import sys

HOME = pathlib.Path("/home/rahul")
CONFIG_DIR = pathlib.Path(os.environ.get("MANGO_CONFIG_DIR", str(HOME / ".config")))
MANGO_DIR = CONFIG_DIR / "mango"
MANGOBAR_DIR = CONFIG_DIR / "mangobar"
FUZZEL_INI = CONFIG_DIR / "fuzzel/fuzzel.ini"
MAKO_CFG = CONFIG_DIR / "mako/config"
FOOT_INI = CONFIG_DIR / "foot/foot.ini"
WLOGOUT_CSS = CONFIG_DIR / "wlogout/style.css"
HYPR_COLORS = CONFIG_DIR / "hypr/colors.conf"
WALL_STATE = MANGO_DIR / "current-wallpaper"

PRESETS = {
    "black-red": {
        "label": "Black & Red",
        "bg": "#0B0A0A",
        "fg": "#B0ACAC",
        "accent": "#960B06",
        "accent2": "#e11d48",
        "border_inactive": "#262626",
        "c1": "#280908", "c2": "#3E0707", "c3": "#580907",
        "c4": "#750907", "c5": "#960B06", "c6": "#4E4C4C",
        "foot_bg": "0b0a0a", "foot_fg": "f2f2f5", "foot_sel": "7f1d1d",
    },
    "catppuccin": {
        "label": "Catppuccin Mocha",
        "bg": "#1e1e2e",
        "fg": "#cdd6f4",
        "accent": "#cba6f7",
        "accent2": "#89b4fa",
        "border_inactive": "#313244",
        "c1": "#f38ba8", "c2": "#a6e3a1", "c3": "#f9e2af",
        "c4": "#89b4fa", "c5": "#cba6f7", "c6": "#94e2d5",
        "foot_bg": "11111b", "foot_fg": "cdd6f4", "foot_sel": "45475a",
    },
    "tokyonight": {
        "label": "Tokyo Night",
        "bg": "#13141c",
        "fg": "#c0caf5",
        "accent": "#7aa2f7",
        "accent2": "#7dcfff",
        "border_inactive": "#292e42",
        "c1": "#f7768e", "c2": "#9ece6a", "c3": "#e0af68",
        "c4": "#7aa2f7", "c5": "#7aa2f7", "c6": "#7dcfff",
        "foot_bg": "10121c", "foot_fg": "c0caf5", "foot_sel": "283457",
    },
}

def rgb_to_hex(r, g, b):
    return f"#{int(r):02x}{int(g):02x}{int(b):02x}"

def hex_to_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def extract_from_wallpaper(wall_path: str):
    out = subprocess.check_output(
        ["magick", wall_path, "-resize", "96x96", "-colors", "10", "-unique-colors", "txt:-"],
        text=True,
    )
    colors = []
    for line in out.splitlines():
        m = re.search(r"#([0-9A-Fa-f]{6})", line)
        if m:
            r, g, b = hex_to_rgb(m.group(1))
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            colors.append((r, g, b, h, s, v))

    if not colors:
        return PRESETS["black-red"]

    # Pick most vibrant non-dark color as primary accent
    vibrant = sorted(colors, key=lambda c: (c[4] * (0.4 + 0.6 * c[5])), reverse=True)
    ar, ag, ab, ah, asat, aval = vibrant[0]
    # Ensure accent is readable and not too dark
    ar, ag, ab = [int(x * 255) for x in colorsys.hsv_to_rgb(ah, max(asat, 0.45), max(aval, 0.72))]
    accent = rgb_to_hex(ar, ag, ab)

    # Secondary accent: slightly shifted hue or second vibrant color
    ar2, ag2, ab2 = [int(x * 255) for x in colorsys.hsv_to_rgb((ah + 0.08) % 1.0, max(asat, 0.40), min(max(aval, 0.78), 0.95))]
    accent2 = rgb_to_hex(ar2, ag2, ab2)

    # Deep tinted dark background derived from wallpaper hue
    br, bg_g, bb = [int(x * 255) for x in colorsys.hsv_to_rgb(ah, min(asat, 0.25), 0.08)]
    bg = rgb_to_hex(br, bg_g, bb)
    ir, ig, ib = [int(x * 255) for x in colorsys.hsv_to_rgb(ah, min(asat, 0.25), 0.18)]
    border_inactive = rgb_to_hex(ir, ig, ib)

    return {
        "label": f"Wallpaper ({pathlib.Path(wall_path).stem})",
        "bg": bg,
        "fg": "#e6e8f0",
        "accent": accent,
        "accent2": accent2,
        "border_inactive": border_inactive,
        "c1": "#f7768e", "c2": "#9ece6a", "c3": "#e0af68",
        "c4": accent, "c5": accent, "c6": accent2,
        "foot_bg": bg.lstrip("#"), "foot_fg": "f0f0f5", "foot_sel": border_inactive.lstrip("#"),
    }

def mix_hex(h1: str, h2: str, w2: float) -> str:
    r1, g1, b1 = hex_to_rgb(h1)
    r2, g2, b2 = hex_to_rgb(h2)
    return rgb_to_hex(
        r1 * (1.0 - w2) + r2 * w2,
        g1 * (1.0 - w2) + g2 * w2,
        b1 * (1.0 - w2) + b2 * w2,
    )

def get_active_fonts() -> tuple[str, str]:
    try:
        script_path = pathlib.Path(__file__).with_name("apply-font.py")
        spec = importlib.util.spec_from_file_location("apply_font", script_path)
        if spec and spec.loader:
            mod = importlib.util.module_from_spec(spec)
            spec.loader.exec_module(mod)
            ui_font = mod.get_active_ui_font(CONFIG_DIR)
            fuzzel_font = (
                mod.get_active_fuzzel_font(CONFIG_DIR)
                if hasattr(mod, "get_active_fuzzel_font")
                else f"{ui_font}:size=11"
            )
            return ui_font, fuzzel_font
    except Exception:
        pass
    return "FiraCode Nerd Font", "FiraCode Nerd Font:size=11"

def apply_palette(p: dict):
    ui_font, fuzzel_font = get_active_fonts()
    # 1. MangoBar colors.css (precomputed #RRGGBB/#RRGGBBAA hex — mangobar does not support rgba() or nested mix())
    bar_alpha = "cc"
    accent_c = mix_hex(p["c5"], p["fg"], 0.25)
    occupied_c = mix_hex(p["fg"], "#ffffff", 0.75)
    audio_c = mix_hex(p["fg"], p["c6"], 0.25)
    battery_c = mix_hex(p["c2"], p["fg"], 0.35)
    MANGOBAR_DIR.mkdir(parents=True, exist_ok=True)
    (MANGOBAR_DIR / "colors.css").write_text(f"""/* Auto-generated by apply-theme.py ({p['label']}) */
@define-color background {p['bg']};
@define-color foreground {p['fg']};
@define-color surface {p['bg']}{bar_alpha};
@define-color accent {accent_c};
@define-color accent-bg {accent_c}{bar_alpha};
@define-color urgent-bg {p['c1']}{bar_alpha};
@define-color occupied {occupied_c};
@define-color audio {audio_c};
@define-color battery {battery_c};

@define-color color0  {p['bg']};
@define-color color1  {p['c1']};
@define-color color2  {p['c2']};
@define-color color3  {p['c3']};
@define-color color4  {p['c4']};
@define-color color5  {p['c5']};
@define-color color6  {p['c6']};
@define-color color7  {p['fg']};
@define-color color8  {p['border_inactive']};
@define-color color9  {p['c1']};
@define-color color10 {p['c2']};
@define-color color11 {p['c3']};
@define-color color12 {p['c4']};
@define-color color13 {p['accent']};
@define-color color14 {p['accent2']};
@define-color color15 {p['fg']};
""", encoding="utf-8")

    # 2. MangoWM border colors in config.conf
    mango_cfg = MANGO_DIR / "config.conf"
    text = mango_cfg.read_text(encoding="utf-8")
    text = re.sub(r"^root_color=.*$", f"root_color=0x{p['bg'].lstrip('#')}ff", text, flags=re.M)
    text = re.sub(r"^border_color=.*$", f"border_color=0x{p['border_inactive'].lstrip('#')}ff", text, flags=re.M)
    text = re.sub(r"^focus_color=.*$", f"focus_color=0x{p['accent'].lstrip('#')}ff", text, flags=re.M)
    mango_cfg.write_text(text, encoding="utf-8")

    # 3. Fuzzel
    bg_h = p["bg"].lstrip("#")
    fg_h = p["fg"].lstrip("#")
    ac_h = p["accent"].lstrip("#")
    ac2_h = p["accent2"].lstrip("#")
    in_h = p["border_inactive"].lstrip("#")
    FUZZEL_INI.write_text(f"""[main]
font={fuzzel_font}
dpi-aware=no
prompt="󰍉  "
placeholder="Search apps…"
icon-theme=Nordic-darker
icons-enabled=yes
terminal=footclient
width=44
lines=9
line-height=28
horizontal-pad=24
vertical-pad=18
inner-pad=10
layer=overlay
show-actions=yes

[colors]
background={bg_h}f0
text={fg_h}ff
prompt={ac_h}ff
placeholder=71717aff
message={fg_h}cc
input=ffffffff
match={ac2_h}ff
selection={in_h}ff
selection-text=ffffffff
selection-match={ac2_h}ff
border={ac_h}bb

[border]
width=2
radius=14
selection-radius=8
""", encoding="utf-8")

    # 4. Mako
    MAKO_CFG.write_text(f"""font={ui_font} 10
background-color={p['bg']}ee
text-color={p['fg']}
border-color={p['accent']}
border-size=1
border-radius=6
padding=10
margin=10
width=320
default-timeout=4000
max-visible=3

[urgency=high]
border-color=#f7768e
default-timeout=0

[mode=do-not-disturb]
invisible=1

[app-name=osd]
invisible=0
anchor=center
layer=overlay
width=240
padding=14,18
border-radius=12
border-size=1
font={ui_font} 12
text-alignment=center
format=<b>%s</b>
default-timeout=1400
progress-color=over {p['accent']}55
""", encoding="utf-8")

    # 5. Foot (translucent dark + matching cursor/selection)
    foot_text = FOOT_INI.read_text(encoding="utf-8")
    foot_text = re.sub(r"^background=.*$", f"background={p['foot_bg']}", foot_text, flags=re.M)
    foot_text = re.sub(r"^foreground=.*$", f"foreground={p['foot_fg']}", foot_text, flags=re.M)
    foot_text = re.sub(r"^cursor=.*$", f"cursor={p['foot_bg']} {ac_h}", foot_text, flags=re.M)
    foot_text = re.sub(r"^selection-background=.*$", f"selection-background={p['foot_sel']}", foot_text, flags=re.M)
    FOOT_INI.write_text(foot_text, encoding="utf-8")

    # 6. Wlogout (clear backdrop + solid right-side vertical dock)
    hover_bg = mix_hex(p["bg"], p["accent"], 0.25)
    shutdown_bg = mix_hex(p["bg"], "#f7768e", 0.22)
    WLOGOUT_CSS.write_text(f"""* {{
    background-image: none;
    box-shadow: none;
    font-family: "{ui_font}", monospace;
    font-size: 14px;
    font-weight: 500;
}}

window {{
    background-color: transparent;
}}

button {{
    color: {p['fg']};
    background-color: {p['bg']};
    border: 1px solid rgba(255, 255, 255, 0.14);
    border-radius: 14px;
    min-width: 120px;
    min-height: 0px;
    background-repeat: no-repeat;
    background-position: center 24%;
    background-size: 32px;
    padding: 66px 0px 18px 0px;
    margin: 0px;
    transition: background-color 0.15s ease, border-color 0.15s ease, color 0.15s ease;
}}

button:focus,
button:active,
button:hover {{
    outline-style: none;
    background-color: {hover_bg};
    border-color: {p['accent2']};
    color: #ffffff;
}}

#shutdown:focus,
#shutdown:active,
#shutdown:hover {{
    background-color: {shutdown_bg};
    border-color: #f7768e;
    color: #ffffff;
}}

#lock      {{ background-image: image(url("/usr/share/wlogout/icons/lock.png")); }}
#hibernate {{ background-image: image(url("/usr/share/wlogout/icons/hibernate.png")); }}
#suspend   {{ background-image: image(url("/usr/share/wlogout/icons/suspend.png")); }}
#reboot    {{ background-image: image(url("/usr/share/wlogout/icons/reboot.png")); }}
#shutdown  {{ background-image: image(url("/usr/share/wlogout/icons/shutdown.png")); }}
#logout    {{ background-image: image(url("/usr/share/wlogout/icons/logout.png")); }}
""", encoding="utf-8")

    # 6b. Hyprlock colors
    HYPR_COLORS.parent.mkdir(parents=True, exist_ok=True)
    HYPR_COLORS.write_text(f"""# Auto-generated by apply-theme.py ({p['label']})
$bg = rgba({bg_h}cc)
$bg_solid = rgba({bg_h}ff)
$fg = rgba({fg_h}ff)
$fg_dim = rgba({fg_h}aa)
$accent = rgba({ac_h}ff)
$accent2 = rgba({ac2_h}ff)
$fail = rgba(f7768eff)
""", encoding="utf-8")

    if os.environ.get("MANGO_NO_RELOAD") != "1":
        # 7. Reload MangoWM, Mako, and MangoBar cleanly
        subprocess.run(["mmsg", "dispatch", "reload_config"], check=False, stdout=subprocess.DEVNULL)
        subprocess.run(["makoctl", "reload"], check=False, stdout=subprocess.DEVNULL)
        subprocess.run(["pkill", "-x", "mangobar"], check=False)
        subprocess.run(["mmsg", "dispatch", "spawn,mangobar"], check=False, stdout=subprocess.DEVNULL)
        subprocess.run([
            "notify-send", "-t", "2000",
            "Theme Applied", p["label"],
        ], check=False)

def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else "black-red"
    if mode == "auto":
        wall = sys.argv[2] if len(sys.argv) > 2 else WALL_STATE.read_text(encoding="utf-8").strip()
        palette = extract_from_wallpaper(wall)
    elif mode in PRESETS:
        palette = PRESETS[mode]
    else:
        print(f"Unknown theme: {mode}", file=sys.stderr)
        sys.exit(1)
    apply_palette(palette)

if __name__ == "__main__":
    main()
