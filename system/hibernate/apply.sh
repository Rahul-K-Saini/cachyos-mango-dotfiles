#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ${EUID} -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

install -m 644 "${SCRIPT_DIR}/hibernation-image-size.conf" /etc/tmpfiles.d/hibernation-image-size.conf
install -m 644 "${SCRIPT_DIR}/99-hibernate-swap.conf" /etc/sysctl.d/99-hibernate-swap.conf
install -m 755 "${SCRIPT_DIR}/mt7921e-hibernate.sh" /usr/lib/systemd/system-sleep/mt7921e-hibernate.sh

python3 - <<'PY'
import pathlib, re, subprocess, sys

limine_cfg = pathlib.Path("/etc/default/limine")
if not limine_cfg.exists():
    sys.exit(0)

text = limine_cfg.read_text(encoding="utf-8")
if "zswap.shrinker_enabled=" not in text:
    new_text, n = re.subn(
        r'^(KERNEL_CMDLINE\[default\]\+="[^"]*)"',
        r'\1 zswap.shrinker_enabled=0"',
        text,
        count=1,
        flags=re.M,
    )
    if n != 1:
        print("Error: could not update KERNEL_CMDLINE[default] in /etc/default/limine", file=sys.stderr)
        sys.exit(1)
    limine_cfg.write_text(new_text, encoding="utf-8")
    subprocess.run(["limine-update"], check=True)
PY

systemd-tmpfiles --create /etc/tmpfiles.d/hibernation-image-size.conf
sysctl --system >/dev/null

printf 'image_size:       %s\n' "$(cat /sys/power/image_size)"
printf 'shrinker_enabled: %s\n' "$(cat /sys/module/zswap/parameters/shrinker_enabled)"
printf 'vm.swappiness:    %s\n' "$(sysctl -n vm.swappiness)"
printf 'vm.page-cluster:  %s\n' "$(sysctl -n vm.page-cluster)"
