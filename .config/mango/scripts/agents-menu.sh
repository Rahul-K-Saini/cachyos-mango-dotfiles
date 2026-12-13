#!/usr/bin/env bash
set -euo pipefail

# Lazy-loaded AI coding-agent launcher (fuzzel + footclient)
# Usage:
#   agents-menu.sh            -> open fuzzel picker
#   agents-menu.sh <agent-id> -> launch (or lazy-install + launch) directly

export PATH="${HOME}/.local/bin:${PATH}"

# Registry: id|icon|display_name|binary|install_cmd
AGENTS=(
    "agy|󰚩|Antigravity CLI (agy)|agy|yay -S antigravity-cli"
    "claude|󰧑|Claude Code|claude|npm install -g --prefix \"\$HOME/.local\" @anthropic-ai/claude-code"
    "codex|󰘦|OpenAI Codex|codex|npm install -g --prefix \"\$HOME/.local\" @openai/codex"
    "copilot||GitHub Copilot CLI|copilot|npm install -g --prefix \"\$HOME/.local\" @github/copilot"
    "opencode|󰆍|OpenCode|opencode|npm install -g --prefix \"\$HOME/.local\" opencode-ai"
    "gemini|󰊭|Gemini CLI|gemini|npm install -g --prefix \"\$HOME/.local\" @google/gemini-cli"
)

launch_agent() {
    local target_id="$1"
    local entry id icon name bin install_cmd
    for entry in "${AGENTS[@]}"; do
        IFS='|' read -r id icon name bin install_cmd <<< "${entry}"
        if [[ "${id}" == "${target_id}" ]]; then
            if command -v "${bin}" >/dev/null 2>&1; then
                exec footclient -T "${name}" zsh -ic "${bin}; exec zsh"
            else
                exec footclient -T "Install ${name}" zsh -ic "
                    printf '\n  \033[1;36m%s\033[0m is not installed yet.\n' '${name}'
                    printf '  Running: \033[2m%s\033[0m\n\n' '${install_cmd}'
                    if ${install_cmd}; then
                        export PATH=\"\${HOME}/.local/bin:\${PATH}\"
                        printf '\n  \033[1;32mInstalled!\033[0m Launching %s...\n\n' '${bin}'
                        ${bin}
                    else
                        printf '\n  \033[1;31mInstallation failed.\033[0m Press Enter or inspect the error above.\n'
                    fi
                    exec zsh
                "
            fi
        fi
    done

    notify-send -u normal "AI Agents" "Unknown agent: ${target_id}" 2>/dev/null || true
    exit 1
}

if [[ -n "${1:-}" ]]; then
    launch_agent "$1"
fi

if pgrep -x fuzzel >/dev/null; then
    pkill -x fuzzel
    exit 0
fi

menu_lines=()
agent_ids=()

for entry in "${AGENTS[@]}"; do
    IFS='|' read -r id icon name bin install_cmd <<< "${entry}"
    if command -v "${bin}" >/dev/null 2>&1; then
        status="● ready"
    else
        status="○ install"
    fi
    menu_lines+=("${icon}  ${name}   [${status}]")
    agent_ids+=("${id}")
done

selected_idx="$(
    printf '%s\n' "${menu_lines[@]}" | fuzzel --dmenu \
        --index \
        --prompt="󰚩  " \
        --placeholder="Launch AI coding agent..." \
        --lines="${#menu_lines[@]}" \
        --width=44 \
        --horizontal-pad=22 \
        --vertical-pad=16 \
        --inner-pad=10 || true
)"

[[ -n "${selected_idx}" ]] || exit 0
launch_agent "${agent_ids[${selected_idx}]}"
