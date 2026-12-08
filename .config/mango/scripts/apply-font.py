#!/usr/bin/env python3
"""
System-wide font switcher for MangoWM desktop configs
(Foot, Fuzzel, Mako, MangoBar, Wlogout, Hyprlock, Fastfetch).
"""
import argparse
import os
import pathlib
import re
import subprocess
import sys

HOME = pathlib.Path("/home/rahul")
DEFAULT_FONT = "firacode"

PRESETS = {
    "jetbrains": {
        "label": "JetBrains Mono",
        "subtitle": "Crisp & tall",
        "icon": "󰛖",
        "ui_font": "JetBrainsMono Nerd Font",
        "foot_font": "JetBrainsMono Nerd Font Mono:size=12.5,JetBrainsMono Nerd Font:size=12.5",
    },
    "firacode": {
        "label": "Fira Code",
        "subtitle": "Ligature classic",
        "icon": "󰛖",
        "ui_font": "FiraCode Nerd Font",
        "foot_font": "FiraCode Nerd Font Mono:size=12.5,FiraCode Nerd Font:size=12.5",
    },
    "maple": {
        "label": "Maple Mono",
        "subtitle": "Rounded & cozy",
        "icon": "󰛖",
        "ui_font": "Maple Mono NF",
        "foot_font": "Maple Mono NF:size=12.5",
    },
    "inter": {
        "label": "Inter",
        "subtitle": "Clean UI + JetBrains term",
        "icon": "󰛖",
        "ui_font": "Inter",
        "fuzzel_font": "Inter:size=11,JetBrainsMono Nerd Font:size=11",
        "foot_font": "JetBrainsMono Nerd Font Mono:size=12.5,JetBrainsMono Nerd Font:size=12.5",
    },
    "cascadia": {
        "label": "Cascadia Code",
        "subtitle": "Modern & curved",
        "icon": "󰛖",
        "ui_font": "CaskaydiaCove Nerd Font",
        "foot_font": "CaskaydiaCove Nerd Font Mono:size=12.5,CaskaydiaCove Nerd Font:size=12.5",
    },
    "geist": {
        "label": "Geist Mono",
        "subtitle": "Minimal geometric",
        "icon": "󰛖",
        "ui_font": "GeistMono Nerd Font",
        "foot_font": "GeistMono Nerd Font Mono:size=12.5,GeistMono Nerd Font:size=12.5",
    },
    "fantasque": {
        "label": "Fantasque Sans",
        "subtitle": "Playful & crisp",
        "icon": "󰛖",
        "ui_font": "FantasqueSansM Nerd Font",
        "foot_font": "FantasqueSansM Nerd Font Mono:size=12.5,FantasqueSansM Nerd Font:size=12.5",
    },
}


def resolve_config_dir(config_dir: pathlib.Path | str | None = None) -> pathlib.Path:
    if config_dir is not None:
        return pathlib.Path(config_dir)
    return pathlib.Path(os.environ.get("MANGO_CONFIG_DIR", str(HOME / ".config")))


def get_active_key(config_dir: pathlib.Path | str | None = None) -> str:
    state_file = resolve_config_dir(config_dir) / "mango/current-font"
    try:
        key = state_file.read_text(encoding="utf-8").strip()
        if key in PRESETS:
            return key
    except OSError:
        pass
    return DEFAULT_FONT


def get_active_ui_font(config_dir: pathlib.Path | str | None = None) -> str:
    return PRESETS[get_active_key(config_dir)]["ui_font"]


def get_active_fuzzel_font(config_dir: pathlib.Path | str | None = None) -> str:
    preset = PRESETS[get_active_key(config_dir)]
    return preset.get("fuzzel_font", f"{preset['ui_font']}:size=11")


def _replace_in_file(path: pathlib.Path, pattern: str, repl) -> None:
    if not path.is_file():
        return
    text = path.read_text(encoding="utf-8")
    updated = re.sub(pattern, repl, text, flags=re.M)
    if updated != text:
        path.write_text(updated, encoding="utf-8")


def apply_font(key: str, config_dir: pathlib.Path, reload_services: bool = True) -> None:
    if key not in PRESETS:
        print(f"Unknown font preset: {key}", file=sys.stderr)
        sys.exit(1)

    preset = PRESETS[key]
    ui_font = preset["ui_font"]
    fuzzel_font = preset.get("fuzzel_font", f"{ui_font}:size=11")
    foot_font = preset["foot_font"]

    updates = [
        ("foot/foot.ini", r"^font=.*$", lambda _: f"font={foot_font}"),
        ("fuzzel/fuzzel.ini", r"^font=.*$", lambda _: f"font={fuzzel_font}"),
        (
            "mako/config",
            r"^(font=).+?(\s+\d+(?:\.\d+)?)$",
            lambda m: f"{m.group(1)}{ui_font}{m.group(2)}",
        ),
        (
            "mangobar/style.css",
            r'(font-family:\s*")[^"]+(")',
            lambda m: f"{m.group(1)}{ui_font}{m.group(2)}",
        ),
        (
            "wlogout/style.css",
            r'(font-family:\s*")[^"]+(")',
            lambda m: f"{m.group(1)}{ui_font}{m.group(2)}",
        ),
        ("hypr/hyprlock.conf", r"^\$font\s*=.*$", lambda _: f"$font = {ui_font}"),
        (
            "fastfetch/config.jsonc",
            r'("key":\s*"  fonts",\s*"format":\s*")[^"]+(")',
            lambda m: f"{m.group(1)}{ui_font}{m.group(2)}",
        ),
    ]

    for rel_path, pattern, repl in updates:
        _replace_in_file(config_dir / rel_path, pattern, repl)

    state_file = config_dir / "mango/current-font"
    state_file.parent.mkdir(parents=True, exist_ok=True)
    state_file.write_text(f"{key}\n", encoding="utf-8")

    if not reload_services:
        return

    subprocess.run(["makoctl", "reload"], check=False, stdout=subprocess.DEVNULL)
    subprocess.run(["pkill", "-x", "mangobar"], check=False)
    subprocess.run(["mmsg", "dispatch", "spawn,mangobar"], check=False, stdout=subprocess.DEVNULL)

    foot_open = (
        subprocess.run(
            ["pgrep", "-x", "footclient"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        ).returncode
        == 0
    )
    if foot_open:
        msg = f"{preset['label']}\nRestart foot-server for terminals"
    else:
        subprocess.run(
            ["systemctl", "--user", "restart", "foot-server.service"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        msg = preset["label"]

    subprocess.run(["notify-send", "-t", "2000", "Font Applied", msg], check=False)


def main() -> None:
    parser = argparse.ArgumentParser(description="Apply or query system font presets.")
    parser.add_argument("--config-dir", help="Override config root (defaults to ~/.config)")
    parser.add_argument("--no-reload", action="store_true", help="Skip live service reloads")

    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--menu", action="store_true", help="Print fuzzel menu lines")
    mode.add_argument("--keys", action="store_true", help="Print ordered preset keys")
    mode.add_argument("--label", action="store_true", help="Print active preset label")
    mode.add_argument("--ui-font", action="store_true", help="Print active UI font family")
    parser.add_argument("preset", nargs="?", help="Preset key to apply")

    args = parser.parse_args()
    config_dir = resolve_config_dir(args.config_dir)

    if args.keys:
        for key in PRESETS:
            print(key)
        return

    active = get_active_key(config_dir)

    if args.menu:
        for key, p in PRESETS.items():
            mark = "  ✓" if key == active else ""
            print(f"{p['icon']}   {p['label']}  ·  {p['subtitle']}{mark}")
        return

    if args.label:
        print(PRESETS[active]["label"])
        return

    if args.ui_font:
        print(PRESETS[active]["ui_font"])
        return

    target = args.preset or active
    reload_services = not args.no_reload and os.environ.get("MANGO_NO_RELOAD") != "1"
    apply_font(target, config_dir, reload_services=reload_services)


if __name__ == "__main__":
    main()
