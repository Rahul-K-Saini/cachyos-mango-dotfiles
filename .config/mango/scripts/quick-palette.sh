#!/usr/bin/env bash
set -euo pipefail

SCRIPT_PATH="/home/rahul/.config/mango/scripts/quick-palette.sh"
CLIPBOARD_SCRIPT="/home/rahul/.config/mango/scripts/clipboard-menu.sh"
DEFAULT_SEARCH="g"

MENU_CALC="󰃬  Calculator"
MENU_FILES="󰈞  Find Files"
MENU_SEARCH="󰖟  Web Search"
MENU_APPS="󰀻  Applications"
MENU_CLIPBOARD="󰅌  Clipboard"

toggle_fuzzel() {
    if pgrep -x fuzzel >/dev/null; then
        pkill -x fuzzel
        exit 0
    fi
}

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

url_encode() {
    python3 -c 'import sys, urllib.parse; print(urllib.parse.quote_plus(sys.argv[1]))' "$1"
}

bang_base_url() {
    case "$1" in
        g)   printf 'https://www.google.com/search?q=' ;;
        ddg) printf 'https://duckduckgo.com/?q=' ;;
        yt)  printf 'https://www.youtube.com/results?search_query=' ;;
        gh)  printf 'https://github.com/search?q=' ;;
        aw)  printf 'https://wiki.archlinux.org/index.php?search=' ;;
        aur) printf 'https://aur.archlinux.org/packages?K=' ;;
        rs)  printf 'https://docs.rs/releases/search?query=' ;;
        cr)  printf 'https://crates.io/search?q=' ;;
        so)  printf 'https://stackoverflow.com/search?q=' ;;
        mdn) printf 'https://developer.mozilla.org/en-US/search?q=' ;;
        wp)  printf 'https://en.wikipedia.org/w/index.php?search=' ;;
        *)   return 1 ;;
    esac
}

is_bare_math() {
    local s="$1"
    # Must start with digit, '(', unary '-' followed by digit/'.'/'(', or '.' followed by digit
    [[ "$s" =~ ^([0-9]|\(|-\.?[0-9]|-\(|\.[0-9]) ]] || return 1
    # Must contain a binary/postfix operator or '% of'
    if [[ "$s" =~ [+\*/\^%] ]] || [[ "$s" =~ %[[:space:]]+[oO][fF][[:space:]] ]] || [[ "${s:1}" == *-* ]]; then
        return 0
    fi
    return 1
}

is_url() {
    local s="$1"
    [[ "$s" =~ ^https?://[^[:space:]]+$ ]] && return 0
    # Single token without spaces matching domain.tld (with >=2 alpha TLD) or IPv4, optional port/path/query
    if [[ ! "$s" =~ [[:space:]] ]]; then
        if [[ "$s" =~ ^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)*\.[a-zA-Z]{2,}(:[0-9]+)?([/?#].*)?$ ]] ||
           [[ "$s" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}(:[0-9]+)?([/?#].*)?$ ]]; then
            return 0
        fi
    fi
    return 1
}

resolve_web_target() {
    local s encoded base
    s="$(trim "$1")"

    if is_url "$s"; then
        if [[ "$s" =~ ^https?:// ]]; then
            printf 'url\t%s\n' "$s"
        else
            printf 'url\thttps://%s\n' "$s"
        fi
        return 0
    fi

    if [[ "$s" =~ ^([a-zA-Z]+)[[:space:]]+(.+)$ ]]; then
        local bang="${BASH_REMATCH[1],,}"
        local query
        query="$(trim "${BASH_REMATCH[2]}")"
        if base="$(bang_base_url "$bang")" && [[ -n "$query" ]]; then
            encoded="$(url_encode "$query")"
            printf 'url\t%s%s\n' "$base" "$encoded"
            return 0
        fi
    fi

    base="$(bang_base_url "$DEFAULT_SEARCH")"
    encoded="$(url_encode "$s")"
    printf 'url\t%s%s\n' "$base" "$encoded"
}

resolve_input() {
    local raw="$1"
    local trimmed
    trimmed="$(trim "$raw")"

    case "$raw" in
        "$MENU_CALC")      printf 'calc\t\n'; return 0 ;;
        "$MENU_FILES")     printf 'files\t\n'; return 0 ;;
        "$MENU_SEARCH")    printf 'search_menu\t\n'; return 0 ;;
        "$MENU_APPS")      printf 'apps\t\n'; return 0 ;;
        "$MENU_CLIPBOARD") printf 'clipboard\t\n'; return 0 ;;
    esac

    if [[ -z "$trimmed" ]]; then
        return 1
    fi

    if [[ "$trimmed" == =* ]]; then
        local expr
        expr="$(trim "${trimmed#=}")"
        printf 'calc\t%s\n' "$expr"
        return 0
    fi

    if is_bare_math "$trimmed"; then
        printf 'calc\t%s\n' "$trimmed"
        return 0
    fi

    if [[ "$trimmed" == "f" ]]; then
        printf 'files\t\n'
        return 0
    elif [[ "$trimmed" =~ ^f[[:space:]]+(.+)$ ]]; then
        printf 'files\t%s\n' "$(trim "${BASH_REMATCH[1]}")"
        return 0
    fi

    resolve_web_target "$trimmed"
}

eval_expr() {
    local expr prev_ans="${2:-}"
    expr="$(trim "$1")"
    [[ -z "$expr" ]] && return 1

    if command -v qalc >/dev/null 2>&1; then
        local qalc_expr="$expr"
        if [[ -n "$prev_ans" ]]; then
            qalc_expr="$(python3 -c '
import re, sys
expr, ans = sys.argv[1], sys.argv[2]
print(re.sub(r"\bans\b", f"({ans})", expr, flags=re.IGNORECASE))
' "$expr" "$prev_ans")"
        fi

        local terse pretty
        if ! terse="$(qalc -t "$qalc_expr" 2>/dev/null)"; then
            return 1
        fi
        terse="$(printf '%s\n' "$terse" | head -n 1)"
        terse="$(trim "$terse")"
        if [[ -z "$terse" || "$terse" == error:* ]]; then
            return 1
        fi

        pretty="$(qalc "$qalc_expr" 2>/dev/null | head -n 1 || true)"
        pretty="$(trim "$pretty")"
        if [[ -z "$pretty" || "$pretty" == error:* ]]; then
            pretty="${expr} = ${terse}"
        fi
        printf '%s\n%s\n' "$terse" "$pretty"
        return 0
    fi

    python3 - "$expr" "$prev_ans" <<'PY'
import ast
import math
import operator
import re
import sys

orig_expr = sys.argv[1].strip()
prev_ans = sys.argv[2].strip() if len(sys.argv) > 2 else ""

if not orig_expr:
    sys.exit(1)

def parse_ans(s: str):
    if not s:
        return None
    low = s.lower()
    if low.startswith(("0x", "-0x")):
        return int(s, 16)
    if low.startswith(("0b", "-0b")):
        return int(s, 2)
    if low.startswith(("0o", "-0o")):
        return int(s, 8)
    val = float(s)
    return int(val) if val.is_integer() else val

def safe_pow(a, b):
    if isinstance(b, (int, float)) and abs(b) > 4096:
        raise ValueError("Exponent too large")
    return operator.pow(a, b)

BIN_OPS = {
    ast.Add: operator.add,
    ast.Sub: operator.sub,
    ast.Mult: operator.mul,
    ast.Div: operator.truediv,
    ast.FloorDiv: operator.floordiv,
    ast.Mod: operator.mod,
    ast.Pow: safe_pow,
    ast.LShift: operator.lshift,
    ast.RShift: operator.rshift,
    ast.BitOr: operator.or_,
    ast.BitAnd: operator.and_,
    ast.BitXor: operator.xor,
}

UNARY_OPS = {
    ast.UAdd: operator.pos,
    ast.USub: operator.neg,
    ast.Invert: operator.invert,
}

FUNCS = {
    "sqrt": math.sqrt,
    "sin": math.sin,
    "cos": math.cos,
    "tan": math.tan,
    "asin": math.asin,
    "acos": math.acos,
    "atan": math.atan,
    "log": math.log,
    "log10": math.log10,
    "ln": math.log,
    "exp": math.exp,
    "abs": abs,
    "round": round,
    "floor": math.floor,
    "ceil": math.ceil,
    "pow": safe_pow,
    "hex": lambda x: hex(int(x)),
    "bin": lambda x: bin(int(x)),
    "oct": lambda x: oct(int(x)),
}

CONSTS = {
    "pi": math.pi,
    "e": math.e,
    "tau": math.tau,
}

if prev_ans:
    parsed_ans = parse_ans(prev_ans)
    if parsed_ans is not None:
        CONSTS["ans"] = parsed_ans

def preprocess(s: str) -> str:
    # Support "X% of Y" before converting '^' to '**'
    pct_pat = re.compile(
        r"(\([^()]+\)|\d+(?:\.\d+)?)\s*%\s+of\s+(\([^()]+\)|\d+(?:\.\d+)?)",
        flags=re.IGNORECASE,
    )
    prev = None
    while prev != s:
        prev = s
        s = pct_pat.sub(r"((\1)/100.0*(\2))", s)
    return s.replace("^", "**")

def eval_node(node):
    if isinstance(node, ast.Expression):
        return eval_node(node.body)
    if isinstance(node, ast.Constant):
        if isinstance(node.value, (int, float)) and not isinstance(node.value, bool):
            return node.value
        raise ValueError("Unsupported constant")
    if isinstance(node, ast.Name):
        key = node.id.lower()
        if key in CONSTS:
            return CONSTS[key]
        raise ValueError(f"Unknown identifier: {node.id}")
    if isinstance(node, ast.UnaryOp):
        op_fn = UNARY_OPS.get(type(node.op))
        if op_fn is None:
            raise ValueError("Unsupported unary operator")
        return op_fn(eval_node(node.operand))
    if isinstance(node, ast.BinOp):
        op_fn = BIN_OPS.get(type(node.op))
        if op_fn is None:
            raise ValueError("Unsupported binary operator")
        return op_fn(eval_node(node.left), eval_node(node.right))
    if isinstance(node, ast.Call):
        if not isinstance(node.func, ast.Name) or node.keywords:
            raise ValueError("Unsupported call")
        fn = FUNCS.get(node.func.id.lower())
        if fn is None:
            raise ValueError(f"Unknown function: {node.func.id}")
        args = [eval_node(a) for a in node.args]
        return fn(*args)
    raise ValueError("Unsupported expression")

def format_result(val) -> str:
    if isinstance(val, str):
        return val
    if isinstance(val, bool):
        raise ValueError("Boolean not expected")
    if isinstance(val, int):
        return str(val)
    if isinstance(val, float):
        if not math.isfinite(val):
            raise ValueError("Non-finite result")
        if val.is_integer() and abs(val) < 1e15:
            return str(int(val))
        return format(val, ".12g")
    raise ValueError("Unsupported result type")

try:
    tree = ast.parse(preprocess(orig_expr), mode="eval")
    result = format_result(eval_node(tree))
except Exception as exc:
    print(f"error: {exc}", file=sys.stderr)
    sys.exit(1)

print(result)
print(f"{orig_expr} = {result}")
PY
}

open_detached() {
    nohup "$@" >/dev/null 2>&1 &
    disown || true
}

open_url() {
    open_detached xdg-open "$1"
}

run_files() {
    local initial_query sel target
    initial_query="$(trim "${1:-}")"

    local -a fuzzel_args=(
        --dmenu
        --prompt='󰈞  '
        --placeholder='Search files…'
        --width=64
        --lines=12
        --line-height=28
        --horizontal-pad=22
        --vertical-pad=16
        --inner-pad=10
    )
    if [[ -n "$initial_query" ]]; then
        fuzzel_args+=(--search="$initial_query")
    fi

    sel="$((fd --base-directory "$HOME" --max-depth 7 \
        --exclude .git \
        --exclude node_modules \
        --exclude target \
        --exclude .cache \
        --exclude .gradle \
        --exclude .npm \
        --exclude .local \
        --exclude .mozilla \
        --exclude .java \
        --exclude .vscode \
        --exclude .config/BraveSoftware \
        --exclude __pycache__ || true) | fuzzel "${fuzzel_args[@]}" || true)"

    [[ -z "$sel" ]] && return 0

    target="$HOME/$sel"
    if [[ -d "$target" ]]; then
        open_detached footclient yazi "$target"
    else
        open_detached xdg-open "$target"
    fi
}

run_calc() {
    local initial_expr prev_ans="" mesg=""
    local -a history=()
    initial_expr="$(trim "${1:-}")"

    copy_and_record() {
        local terse="$1" pretty="${2:-}"
        printf '%s' "$terse" | wl-copy
        notify-send -t 1500 "Calculator" "${terse} (copied)"
        prev_ans="$terse"
        if [[ -n "$pretty" ]]; then
            history=("$pretty" "${history[@]}")
            if ((${#history[@]} > 20)); then
                history=("${history[@]:0:20}")
            fi
        fi
        mesg="= ${terse}"
    }

    evaluate_and_record() {
        local expr="$1" out terse pretty
        if out="$(eval_expr "$expr" "$prev_ans" 2>/dev/null)"; then
            terse="$(printf '%s\n' "$out" | sed -n '1p')"
            pretty="$(printf '%s\n' "$out" | sed -n '2p')"
            copy_and_record "$terse" "$pretty"
        else
            mesg="Invalid: ${expr}"
        fi
    }

    if [[ -n "$initial_expr" ]]; then
        evaluate_and_record "$initial_expr"
    fi

    while true; do
        local choice
        local -a fuzzel_args=(
            --dmenu
            --match-mode=exact
            --prompt='󰃬  '
            --placeholder='Calculate…'
            --width=56
            --lines=8
            --minimal-lines
            --line-height=28
            --horizontal-pad=22
            --vertical-pad=16
            --inner-pad=10
        )
        if [[ -n "$mesg" ]]; then
            fuzzel_args+=(--mesg="$mesg")
        fi

        choice="$({
            if ((${#history[@]} > 0)); then
                printf '%s\n' "${history[@]}"
            fi
        } | fuzzel "${fuzzel_args[@]}" || true)"

        choice="$(trim "$choice")"
        [[ -z "$choice" ]] && break

        local is_history=0 item
        for item in "${history[@]}"; do
            if [[ "$choice" == "$item" ]]; then
                is_history=1
                break
            fi
        done

        if ((is_history == 1)); then
            local val="${choice##* = }"
            copy_and_record "$val" ""
            continue
        fi

        local expr="$choice"
        [[ "$expr" == =* ]] && expr="$(trim "${expr#=}")"
        evaluate_and_record "$expr"
    done
}

run_search() {
    local initial_query choice resolved action payload
    initial_query="$(trim "${1:-}")"

    local -a fuzzel_args=(
        --dmenu
        --prompt='󰖟  '
        --placeholder='Search…'
        --width=60
        --lines=0
        --line-height=28
        --horizontal-pad=22
        --vertical-pad=16
        --inner-pad=10
    )
    if [[ -n "$initial_query" ]]; then
        fuzzel_args+=(--search="$initial_query")
    fi

    choice="$(fuzzel "${fuzzel_args[@]}" </dev/null || true)"
    choice="$(trim "$choice")"
    [[ -z "$choice" ]] && return 0

    resolved="$(resolve_web_target "$choice")"
    action="${resolved%%$'\t'*}"
    payload="${resolved#*$'\t'}"
    if [[ "$action" == "url" && -n "$payload" ]]; then
        open_url "$payload"
    fi
}

run_palette() {
    local choice resolved action payload
    choice="$({
        printf '%s\n' \
            "$MENU_CALC" \
            "$MENU_FILES" \
            "$MENU_SEARCH" \
            "$MENU_APPS" \
            "$MENU_CLIPBOARD"
    } | fuzzel --dmenu \
        --match-mode=exact \
        --prompt='󰍉  ' \
        --placeholder='Search or calculate…' \
        --width=58 \
        --lines=5 \
        --line-height=28 \
        --horizontal-pad=22 \
        --vertical-pad=16 \
        --inner-pad=10 || true)"

    [[ -z "$(trim "$choice")" ]] && return 0

    if ! resolved="$(resolve_input "$choice")"; then
        return 0
    fi

    action="${resolved%%$'\t'*}"
    payload="${resolved#*$'\t'}"

    case "$action" in
        calc)        run_calc "$payload" ;;
        files)       run_files "$payload" ;;
        search_menu) run_search "" ;;
        apps)        exec fuzzel ;;
        clipboard)   exec "$CLIPBOARD_SCRIPT" ;;
        url)         open_url "$payload" ;;
    esac
}

cmd="${1:-palette}"
case "$cmd" in
    --eval)
        shift
        [[ $# -lt 1 ]] && { echo "Usage: $0 --eval <expr> [prev_ans]" >&2; exit 2; }
        eval_expr "$1" "${2:-}"
        ;;
    --resolve)
        shift
        [[ $# -lt 1 ]] && { echo "Usage: $0 --resolve <input>" >&2; exit 2; }
        resolve_input "$1"
        ;;
    palette)
        toggle_fuzzel
        run_palette
        ;;
    calc)
        toggle_fuzzel
        shift || true
        run_calc "${*:-}"
        ;;
    files)
        toggle_fuzzel
        shift || true
        run_files "${*:-}"
        ;;
    search)
        toggle_fuzzel
        shift || true
        run_search "${*:-}"
        ;;
    -h|--help)
        cat <<EOF
Usage: $(basename "$0") [palette|calc [expr]|files [query]|search [query]]
       $(basename "$0") --eval <expr> [prev_ans]
       $(basename "$0") --resolve <input>
EOF
        ;;
    *)
        echo "Unknown command: $cmd" >&2
        exit 2
        ;;
esac
