#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${HOME}/.config"
mkdir -p "${CONFIG_DIR}"

APPS=(mango mangobar fuzzel mako foot wlogout hypr fastfetch gtk-3.0 gtk-4.0)

for app in "${APPS[@]}"; do
    src="${DOTFILES_DIR}/.config/${app}"
    dst="${CONFIG_DIR}/${app}"

    if [[ -L "${dst}" ]]; then
        rm -f "${dst}"
    elif [[ -e "${dst}" ]]; then
        mv "${dst}" "${dst}.bak.$(date +%Y%m%d%H%M%S)"
    fi

    ln -s "${src}" "${dst}"
    echo "Linked ${dst} -> ${src}"
done

chmod +x "${DOTFILES_DIR}"/.config/mango/scripts/*.sh \
         "${DOTFILES_DIR}"/.config/mango/scripts/*.py \
         "${DOTFILES_DIR}"/.config/mangobar/scripts/*.sh \
         "${DOTFILES_DIR}"/.config/mangobar/scripts/*.py 2>/dev/null || true

echo "Done! All dotfiles symlinked cleanly."
