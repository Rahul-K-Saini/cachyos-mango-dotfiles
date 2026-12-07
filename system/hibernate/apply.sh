#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ${EUID} -ne 0 ]]; then
    exec sudo "$0" "$@"
fi

install -m 644 "${SCRIPT_DIR}/hibernation-image-size.conf" /etc/tmpfiles.d/hibernation-image-size.conf
install -m 644 "${SCRIPT_DIR}/99-hibernate-swap.conf" /etc/sysctl.d/99-hibernate-swap.conf
install -m 755 "${SCRIPT_DIR}/mt7921e-hibernate.sh" /usr/lib/systemd/system-sleep/mt7921e-hibernate.sh

if [[ -f /swap/swapfile && -f /etc/default/grub ]]; then
    ROOT_SRC="$(findmnt -no SOURCE / | sed 's/\[.*\]//')"
    ROOT_UUID="$(blkid -s UUID -o value "${ROOT_SRC}")"
    MAJ_MIN="$(lsblk -no MAJ:MIN "${ROOT_SRC}" | tr -d ' ')"
    RESUME_OFFSET="$(btrfs inspect-internal map-swapfile -r /swap/swapfile)"

    python3 - "${ROOT_UUID}" "${RESUME_OFFSET}" <<'PY'
import pathlib, re, sys

uuid, offset = sys.argv[1], sys.argv[2]
grub_cfg = pathlib.Path("/etc/default/grub")
text = grub_cfg.read_text(encoding="utf-8")

# Fast 1s GRUB timeout for snappy cold boot & hibernate resume
text = re.sub(r"^GRUB_TIMEOUT=.*$", "GRUB_TIMEOUT='1'", text, flags=re.M)

def update_cmdline(m):
    quote = m.group(1)
    args = [a for a in m.group(2).split() if not a.startswith(("resume=", "resume_offset="))]
    args.extend([f"resume=UUID={uuid}", f"resume_offset={offset}"])
    return f"GRUB_CMDLINE_LINUX_DEFAULT={quote}{' '.join(args)}{quote}"

new_text, n = re.subn(
    r"^GRUB_CMDLINE_LINUX_DEFAULT=(['\"])(.*?)\1",
    update_cmdline,
    text,
    count=1,
    flags=re.M,
)
if n != 1:
    print("Error: could not update GRUB_CMDLINE_LINUX_DEFAULT in /etc/default/grub", file=sys.stderr)
    sys.exit(1)

if new_text != text:
    grub_cfg.write_text(new_text, encoding="utf-8")
PY

    grub-mkconfig -o /boot/grub/grub.cfg

    # Register resume offset and device live in the running kernel (works without rebooting first)
    printf '%s\n' "${RESUME_OFFSET}" > /sys/power/resume_offset
    printf '%s\n' "${MAJ_MIN}" > /sys/power/resume
fi

systemd-tmpfiles --create /etc/tmpfiles.d/hibernation-image-size.conf
sysctl --system >/dev/null

printf 'resume device:    %s\n' "$(cat /sys/power/resume)"
printf 'resume_offset:    %s\n' "$(cat /sys/power/resume_offset)"
printf 'image_size:       %s\n' "$(cat /sys/power/image_size)"
printf 'shrinker_enabled: %s\n' "$(cat /sys/module/zswap/parameters/shrinker_enabled)"
printf 'vm.swappiness:    %s\n' "$(sysctl -n vm.swappiness)"
printf 'vm.page-cluster:  %s\n' "$(sysctl -n vm.page-cluster)"
