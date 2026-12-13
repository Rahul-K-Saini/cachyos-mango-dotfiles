#!/usr/bin/env python3
"""Agent Usage & Quota Panel for MangoBar + Fuzzel (Omarchy-style)."""

from __future__ import annotations

import datetime
import glob
import json
import os
import pathlib
import subprocess
import sys
import time

CACHE_DIR = pathlib.Path(os.environ.get("XDG_CACHE_HOME", "/home/rahul/.cache"))
CACHE_FILE = CACHE_DIR / "mangobar-agent-usage.json"
BRAIN_DIR = pathlib.Path("/home/rahul/.gemini/antigravity-cli/brain")
AGENTS_MENU = "/home/rahul/.config/mango/scripts/agents-menu.sh"
CACHE_TTL = 900  # 15 minutes


def is_cache_fresh() -> bool:
    if not CACHE_FILE.is_file() or CACHE_FILE.stat().st_size == 0:
        return False
    return (time.time() - CACHE_FILE.stat().st_mtime) < CACHE_TTL


def fetch_agy_usage() -> dict | None:
    try:
        proc = subprocess.run(
            ["agy", "usage", "--json"],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
    except Exception:
        return None

    if proc.returncode != 0 or not proc.stdout.strip():
        return None

    # Parse last JSON object line in case any log lines precede stdout
    payload = None
    for line in reversed(proc.stdout.splitlines()):
        line = line.strip()
        if line.startswith("{"):
            try:
                payload = json.loads(line)
                break
            except json.JSONDecodeError:
                continue

    if not payload or payload.get("status") != "SUCCESS":
        return None

    data = payload.get("command", {}).get("data")
    if not data or "groups" not in data:
        return None

    result = {
        "fetched_at": int(time.time()),
        "groups": data["groups"],
    }
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    tmp = CACHE_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(result), encoding="utf-8")
    tmp.replace(CACHE_FILE)
    return result


def load_usage(force_refresh: bool = False) -> dict | None:
    if not force_refresh and is_cache_fresh():
        try:
            return json.loads(CACHE_FILE.read_text(encoding="utf-8"))
        except Exception:
            pass

    fresh = fetch_agy_usage()
    if fresh is not None:
        return fresh

    if CACHE_FILE.is_file():
        try:
            return json.loads(CACHE_FILE.read_text(encoding="utf-8"))
        except Exception:
            pass
    return None


def parse_iso_utc(ts: str) -> datetime.datetime | None:
    if not ts:
        return None
    try:
        return datetime.datetime.fromisoformat(ts.replace("Z", "+00:00"))
    except ValueError:
        return None


def format_reset(reset_iso: str) -> str:
    dt = parse_iso_utc(reset_iso)
    if dt is None:
        return ""
    now = datetime.datetime.now(datetime.timezone.utc)
    secs = int((dt - now).total_seconds())
    if secs <= 0:
        return "soon"
    days, rem = divmod(secs, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    if days > 0:
        return f"{days}d {hours}h"
    if hours > 0:
        return f"{hours}h {mins:02d}m"
    return f"{mins}m"


def format_tokens(n: int) -> str:
    if n >= 1_000_000:
        return f"{n / 1_000_000:.2f}M"
    if n >= 1_000:
        return f"{n / 1_000:.1f}k"
    return str(n)


def bar_glyph(pct: int, width: int = 10) -> str:
    filled = max(0, min(width, round(pct * width / 100)))
    return "█" * filled + "░" * (width - filled)


def shorten_group(name: str) -> str:
    if "Gemini" in name:
        return "Gemini"
    if "Claude" in name or "GPT" in name:
        return "Claude/GPT"
    return name[:12]


def collect_today_stats() -> dict:
    local_tz = datetime.datetime.now().astimezone().tzinfo
    today = datetime.datetime.now(local_tz).date()
    cutoff = time.time() - 36 * 3600  # only scan recently modified transcripts

    prompts = 0
    sessions: set[str] = set()
    total_in = 0
    total_out = 0
    total_cache = 0
    by_model: dict[str, dict[str, int]] = {}

    pattern = str(BRAIN_DIR / "*" / ".system_generated" / "logs" / "transcript.jsonl")
    for path_str in glob.glob(pattern):
        p = pathlib.Path(path_str)
        try:
            if p.stat().st_mtime < cutoff:
                continue
        except OSError:
            continue

        conv_id = p.parents[2].name
        try:
            with p.open("r", encoding="utf-8", errors="ignore") as fh:
                for line in fh:
                    if not line.strip():
                        continue
                    try:
                        obj = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    dt = parse_iso_utc(obj.get("created_at", ""))
                    if dt is None or dt.astimezone(local_tz).date() != today:
                        continue

                    ev_type = obj.get("type")
                    if ev_type == "USER_INPUT":
                        prompts += 1
                        sessions.add(conv_id)
                    elif ev_type == "PLANNER_RESPONSE":
                        model = obj.get("model") or "Unknown"
                        inp = int(obj.get("input_tokens") or 0)
                        out = int(obj.get("output_tokens") or 0)
                        cache = int(obj.get("cache_read_tokens") or 0)
                        total_in += inp
                        total_out += out
                        total_cache += cache
                        entry = by_model.setdefault(
                            model, {"turns": 0, "in": 0, "out": 0, "cache": 0}
                        )
                        entry["turns"] += 1
                        entry["in"] += inp
                        entry["out"] += out
                        entry["cache"] += cache
        except OSError:
            continue

    return {
        "prompts": prompts,
        "sessions": len(sessions),
        "input_tokens": total_in,
        "output_tokens": total_out,
        "cache_tokens": total_cache,
        "total_tokens": total_in + total_out + total_cache,
        "by_model": by_model,
    }


def min_remaining_pct(usage: dict | None) -> int | None:
    if not usage:
        return None
    mins = []
    for grp in usage.get("groups", []):
        for b in grp.get("buckets", []):
            frac = b.get("remaining_fraction")
            if frac is not None:
                mins.append(round(float(frac) * 100))
    return min(mins) if mins else None


def build_summary_text(usage: dict | None, stats: dict) -> str:
    lines = [
        f"Today: {stats['prompts']} prompts · {stats['sessions']} sessions · {format_tokens(stats['total_tokens'])} tokens"
    ]
    if usage:
        for grp in usage.get("groups", []):
            gname = shorten_group(grp.get("name", "Model"))
            parts = []
            for b in grp.get("buckets", []):
                pct = round(float(b.get("remaining_fraction", 0)) * 100)
                win = b.get("window", "")
                parts.append(f"{win} {pct}%")
            lines.append(f"{gname}: " + " · ".join(parts))
    else:
        lines.append("Quota unavailable (offline or not signed in)")
    return "\n".join(lines)


def notify(title: str, body: str) -> None:
    subprocess.run(
        ["notify-send", "-t", "5000", title, body],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def signal_bar() -> None:
    subprocess.run(
        ["pkill", "-RTMIN+4", "mangobar"],
        check=False,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def show_panel(force_refresh: bool = False) -> None:
    if not force_refresh:
        proc = subprocess.run(["pgrep", "-x", "fuzzel"], stdout=subprocess.DEVNULL)
        if proc.returncode == 0:
            subprocess.run(["pkill", "-x", "fuzzel"], check=False)
            return

    usage = load_usage(force_refresh=force_refresh)
    stats = collect_today_stats()

    rows: list[str] = []
    rows.append(
        f"󰍩  Today: {stats['prompts']} prompts · {stats['sessions']} sessions · {format_tokens(stats['total_tokens'])} tok"
    )
    rows.append(
        f"   In {format_tokens(stats['input_tokens'])} · Out {format_tokens(stats['output_tokens'])} · Cache {format_tokens(stats['cache_tokens'])}"
    )

    if usage and usage.get("groups"):
        rows.append("─── Model Quotas ───────────────────────────────")
        for grp in usage["groups"]:
            gname = shorten_group(grp.get("name", "Model"))
            for b in grp.get("buckets", []):
                win = "5h  " if b.get("window") == "5h" else "Week"
                pct = round(float(b.get("remaining_fraction", 0)) * 100)
                rst = format_reset(b.get("reset_time", ""))
                rst_str = f"  ↻ {rst}" if rst else ""
                rows.append(f"{gname:<10} {win}  {bar_glyph(pct)} {pct:>3}%{rst_str}")

        age_mins = max(0, int((time.time() - usage.get("fetched_at", time.time())) // 60))
        age_str = "just now" if age_mins == 0 else f"{age_mins}m ago"
        rows.append(f"   Quota synced: {age_str}")
    else:
        rows.append("─── Model Quotas ───────────────────────────────")
        rows.append("   Unavailable (run Refresh or check agy login)")

    if stats["by_model"]:
        rows.append("─── Today by Model ─────────────────────────────")
        for model, m in sorted(
            stats["by_model"].items(),
            key=lambda kv: kv[1]["in"] + kv[1]["out"] + kv[1]["cache"],
            reverse=True,
        ):
            mtok = m["in"] + m["out"] + m["cache"]
            short_m = model if len(model) <= 26 else model[:25] + "…"
            rows.append(f"{short_m:<26} {m['turns']:>3}t · {format_tokens(mtok)}")

    rows.append("─── Actions ────────────────────────────────────")
    action_refresh = "󰑐  Refresh Quota Now"
    action_launch = "󰚩  Launch AI Agent..."
    rows.append(action_refresh)
    rows.append(action_launch)

    lines = min(len(rows), 18)
    res = subprocess.run(
        [
            "fuzzel",
            "--dmenu",
            "--prompt=󰚩  ",
            "--placeholder=Agent Quota & Usage (Esc to close)",
            f"--lines={lines}",
            "--width=56",
            "--horizontal-pad=20",
            "--vertical-pad=14",
            "--inner-pad=8",
        ],
        input="\n".join(rows),
        text=True,
        capture_output=True,
        check=False,
    )

    choice = res.stdout.strip()
    if choice == action_refresh:
        fetch_agy_usage()
        signal_bar()
        show_panel(force_refresh=False)
    elif choice == action_launch:
        os.execv(AGENTS_MENU, [AGENTS_MENU])


def main() -> None:
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode == "--panel":
        show_panel(force_refresh=False)
    elif mode == "--refresh":
        usage = load_usage(force_refresh=True)
        stats = collect_today_stats()
        signal_bar()
        notify("AI Agent Usage", build_summary_text(usage, stats))
    else:
        load_usage(force_refresh=False)
        print("󰚩")


if __name__ == "__main__":
    main()
