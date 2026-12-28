#!/bin/bash
set -f

input=$(cat)

if [ -z "$input" ]; then
    printf "Claude"
    exit 0
fi

# ── Colors ──────────────────────────────────────────────
blue='\033[38;2;0;153;255m'
orange='\033[38;2;255;176;85m'
green='\033[38;2;0;175;80m'
cyan='\033[38;2;86;182;194m'
red='\033[38;2;255;85;85m'
yellow='\033[38;2;230;200;0m'
white='\033[38;2;220;220;220m'
magenta='\033[38;2;180;140;255m'
dim='\033[2m'
reset='\033[0m'

sep=" ${dim}│${reset} "

# ── Helpers ─────────────────────────────────────────────
format_tokens() {
    local num=$1
    if [ "$num" -ge 1000000 ]; then
        awk "BEGIN {printf \"%.1fm\", $num / 1000000}"
    elif [ "$num" -ge 1000 ]; then
        awk "BEGIN {printf \"%.0fk\", $num / 1000}"
    else
        printf "%d" "$num"
    fi
}

color_for_pct() {
    local pct=$1
    if [ "$pct" -ge 90 ]; then printf "$red"
    elif [ "$pct" -ge 70 ]; then printf "$yellow"
    elif [ "$pct" -ge 50 ]; then printf "$orange"
    else printf "$green"
    fi
}

build_bar() {
    local pct=$1
    local width=$2
    [ "$pct" -lt 0 ] 2>/dev/null && pct=0
    [ "$pct" -gt 100 ] 2>/dev/null && pct=100

    local filled=$(( pct * width / 100 ))
    local empty=$(( width - filled ))
    local bar_color
    bar_color=$(color_for_pct "$pct")

    local filled_str="" empty_str=""
    for ((i=0; i<filled; i++)); do filled_str+="◆"; done
    for ((i=0; i<empty; i++)); do empty_str+="◇"; done

    printf "${bar_color}${filled_str}${dim}${empty_str}${reset}"
}

iso_to_epoch() {
    local iso_str="$1"

    local epoch
    epoch=$(date -d "${iso_str}" +%s 2>/dev/null)
    if [ -n "$epoch" ]; then
        echo "$epoch"
        return 0
    fi

    local stripped="${iso_str%%.*}"
    stripped="${stripped%%Z}"
    stripped="${stripped%%+*}"
    stripped="${stripped%%-[0-9][0-9]:[0-9][0-9]}"

    if [[ "$iso_str" == *"Z"* ]] || [[ "$iso_str" == *"+00:00"* ]] || [[ "$iso_str" == *"-00:00"* ]]; then
        epoch=$(env TZ=UTC date -j -f "%Y-%m-%dT%H:%M:%S" "$stripped" +%s 2>/dev/null)
    else
        epoch=$(date -j -f "%Y-%m-%dT%H:%M:%S" "$stripped" +%s 2>/dev/null)
    fi

    if [ -n "$epoch" ]; then
        echo "$epoch"
        return 0
    fi

    return 1
}

format_reset_time() {
    local iso_str="$1"
    local style="$2"
    [ -z "$iso_str" ] || [ "$iso_str" = "null" ] && return

    local epoch
    if [[ "$iso_str" =~ ^[0-9]+$ ]]; then
        epoch="$iso_str"
    else
        epoch=$(iso_to_epoch "$iso_str")
    fi
    [ -z "$epoch" ] && return

    local result=""
    case "$style" in
        time)
            result=$(LC_TIME=C date -j -r "$epoch" +"%H:%M" 2>/dev/null)
            [ -z "$result" ] && result=$(LC_TIME=C date -d "@$epoch" +"%H:%M" 2>/dev/null)
            ;;
        datetime)
            result=$(LC_TIME=C date -j -r "$epoch" +"%H:%M (%b %-d)" 2>/dev/null | sed 's/  / /g')
            [ -z "$result" ] && result=$(LC_TIME=C date -d "@$epoch" +"%H:%M (%b %-d)" 2>/dev/null | sed 's/  / /g')
            ;;
        *)
            result=$(LC_TIME=C date -j -r "$epoch" +"%b %-d" 2>/dev/null)
            [ -z "$result" ] && result=$(LC_TIME=C date -d "@$epoch" +"%b %-d" 2>/dev/null)
            ;;
    esac
    printf "%s" "$result"
}

# ── Extract JSON data ───────────────────────────────────
model_name=$(echo "$input" | jq -r '.model.display_name // "Claude"')

size=$(echo "$input" | jq -r '.context_window.context_window_size // 200000')
[ "$size" -eq 0 ] 2>/dev/null && size=200000

input_tokens=$(echo "$input" | jq -r '.context_window.current_usage.input_tokens // 0')
cache_create=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
cache_read=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
current=$(( input_tokens + cache_create + cache_read ))

used_tokens=$(format_tokens $current)
total_tokens=$(format_tokens $size)

if [ "$size" -gt 0 ]; then
    pct_used=$(( current * 100 / size ))
else
    pct_used=0
fi

# 優先用 stdin 的 effort.level（session 實際值，含中途切換）；
# 舊版或模型不支援 effort 時無此欄位 → 退回設定檔
effort=$(echo "$input" | jq -r '.effort.level? // empty' 2>/dev/null)
settings_path="$HOME/.claude/settings.json"
if [ -z "$effort" ] && [ -f "$settings_path" ]; then
    effort=$(jq -r '.effortLevel // "default"' "$settings_path" 2>/dev/null)
fi

# ── LINE 1: Model │ Context % │ Directory (branch) │ Session │ Thinking ──
pct_color=$(color_for_pct "$pct_used")
cwd=$(echo "$input" | jq -r '.cwd // ""')
[ -z "$cwd" ] || [ "$cwd" = "null" ] && cwd=$(pwd)
dirname=$(basename "$cwd")

git_branch=""
git_dirty=""
if git -C "$cwd" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git_branch=$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null)
    if [ -n "$(git -C "$cwd" status --porcelain 2>/dev/null)" ]; then
        git_dirty="*"
    fi
fi

session_duration=""
session_start=$(echo "$input" | jq -r '.session.start_time // empty')
if [ -n "$session_start" ] && [ "$session_start" != "null" ]; then
    start_epoch=$(iso_to_epoch "$session_start")
    if [ -n "$start_epoch" ]; then
        now_epoch=$(date +%s)
        elapsed=$(( now_epoch - start_epoch ))
        if [ "$elapsed" -ge 3600 ]; then
            session_duration="$(( elapsed / 3600 ))h$(( (elapsed % 3600) / 60 ))m"
        elif [ "$elapsed" -ge 60 ]; then
            session_duration="$(( elapsed / 60 ))m"
        else
            session_duration="${elapsed}s"
        fi
    fi
fi

# 視窗寬度/高度由 Claude Code 透過 COLUMNS / LINES 環境變數帶入 (v2.1.153+)。
# 取不到時 (0/空) → 走寬版，避免誤判把資訊砍掉。
term_cols="${COLUMNS:-0}"
term_lines="${LINES:-0}"
[[ "$term_cols" =~ ^[0-9]+$ ]] || term_cols=0
[[ "$term_lines" =~ ^[0-9]+$ ]] || term_lines=0

compact_mode=0
if { [ "$term_cols" -gt 0 ] && [ "$term_cols" -lt 100 ]; } || \
   { [ "$term_lines" -gt 0 ] && [ "$term_lines" -lt 25 ]; }; then
    compact_mode=1
fi

# 單行模式精簡模型名：移除 " context"、去括號前空格（保留版號前空格）
# 例：Opus 4.8 (1M context) → Opus 4.8(1M)
model_display="$model_name"
if [ "$compact_mode" -eq 1 ]; then
    model_display=$(printf "%s" "$model_name" | sed -E 's/ context//g; s/ \(/(/g')
fi

case "$effort" in
    high|xhigh|max) effort_icon="${magenta}●${reset}" ;;
    medium)         effort_icon="${blue}◑${reset}" ;;
    low)            effort_icon="${dim}◔${reset}" ;;
    *)              effort_icon="${dim}◑${reset}" ;;
esac

line1="${blue}${model_display}${reset} ${effort_icon}"
line1+="${sep}"
line1+="✍️ ${pct_color}${pct_used}%${reset}"
# prompt cache 冷熱：熱時顯示到期時刻（到期時 Claude Code 會自動重跑本 script 轉為 cold）
cache_warm=$(echo "$input" | jq -r 'if .prompt_cache.warm == null then empty else .prompt_cache.warm end')
cache_expires=$(echo "$input" | jq -r '.prompt_cache.expires_at // empty')
if [ "$cache_warm" = "true" ] && [ -n "$cache_expires" ]; then
    line1+="${sep}🔥 ${white}$(format_reset_time "$cache_expires" "time")${reset}"
elif [ "$cache_warm" = "false" ]; then
    line1+="${sep}${red}❄︎ cold${reset}"
fi
line1+="${sep}"
line1+="${cyan}${dirname}${reset}"
# 單行模式下分支多半與目錄名重複又過長，僅在寬版顯示分支
if [ -n "$git_branch" ] && [ "$compact_mode" -ne 1 ]; then
    line1+=" ${green}(${git_branch}${red}${git_dirty}${green})${reset}"
elif [ -n "$git_dirty" ] && [ "$compact_mode" -eq 1 ]; then
    # 單行模式仍保留 dirty 標記（不顯示分支名）
    line1+=" ${red}${git_dirty}${reset}"
fi
if [ -n "$session_duration" ]; then
    line1+="${sep}"
    line1+="${dim}⏱ ${reset}${white}${session_duration}${reset}"
fi

# ── Line 2-3: Rate limit lines (native, from $input) ──────────────
rate_lines=""
rate_compact=""
cache_file="${TMPDIR:-/tmp}/claude_statusline_ratelimits.json"

# 使用外部模型 API（自訂 endpoint 或自帶 key）時，訂閱額度不適用 → 不顯示額度行
if [ -n "$ANTHROPIC_BASE_URL" ] || [ -n "$ANTHROPIC_AUTH_TOKEN" ] || [ -n "$ANTHROPIC_API_KEY" ]; then
    printf "%b" "$line1"
    exit 0
fi

rate_limits_raw=$(echo "$input" | jq -r '.rate_limits // empty')
if [ -n "$rate_limits_raw" ] && [ "$rate_limits_raw" != "null" ]; then
    echo "$rate_limits_raw" > "$cache_file"
elif [ -f "$cache_file" ]; then
    rate_limits_raw=$(cat "$cache_file")
fi

five_hour_pct=$(echo "$rate_limits_raw" | jq -r '.five_hour.used_percentage // empty' 2>/dev/null)
seven_day_pct=$(echo "$rate_limits_raw" | jq -r '.seven_day.used_percentage // empty' 2>/dev/null)

# rate_compact: 窄/矮視窗單行版用的精簡額度（省略 reset 時間與長條圖）
if [ -n "$five_hour_pct" ] || [ -n "$seven_day_pct" ]; then
    bar_width=10

    if [ -n "$five_hour_pct" ]; then
        five_hour_pct=$(printf "%.0f" "$five_hour_pct")
        five_hour_reset_iso=$(echo "$rate_limits_raw" | jq -r '.five_hour.resets_at // empty' 2>/dev/null)
        five_hour_reset=$(format_reset_time "$five_hour_reset_iso" "time")
        five_hour_bar=$(build_bar "$five_hour_pct" "$bar_width")
        five_hour_pct_color=$(color_for_pct "$five_hour_pct")
        five_hour_pct_fmt=$(printf "%3d" "$five_hour_pct")
        rate_lines+="${white}current${reset} ${five_hour_bar} ${five_hour_pct_color}${five_hour_pct_fmt}%${reset} ${dim}⟳${reset} ${white}${five_hour_reset}${reset}"
        rate_compact+="${sep}${dim}5h${reset} ${five_hour_pct_color}${five_hour_pct}%${reset}"
    fi

    if [ -n "$seven_day_pct" ]; then
        seven_day_pct=$(printf "%.0f" "$seven_day_pct")
        seven_day_reset_iso=$(echo "$rate_limits_raw" | jq -r '.seven_day.resets_at // empty' 2>/dev/null)
        seven_day_reset=$(format_reset_time "$seven_day_reset_iso" "datetime")
        seven_day_bar=$(build_bar "$seven_day_pct" "$bar_width")
        seven_day_pct_color=$(color_for_pct "$seven_day_pct")
        seven_day_pct_fmt=$(printf "%3d" "$seven_day_pct")
        [ -n "$rate_lines" ] && rate_lines+="\n"
        rate_lines+="${white}weekly${reset}  ${seven_day_bar} ${seven_day_pct_color}${seven_day_pct_fmt}%${reset} ${dim}⟳${reset} ${white}${seven_day_reset}${reset}"
        rate_compact+="${sep}${dim}7d${reset} ${seven_day_pct_color}${seven_day_pct}%${reset}"
    fi

    # TODO: extra_usage (付費額外用量) — 原本透過 OAuth API 取得 .extra_usage.is_enabled /
    # .utilization / .used_credits / .monthly_limit，待官方在 rate_limits 欄位支援後補回。
fi

# ── Output ──────────────────────────────────────────────
# compact_mode 已於組 line1 前依 COLUMNS / LINES 判定
if [ "$compact_mode" -eq 1 ]; then
    # 窄/矮：全部壓縮成一行
    printf "%b" "$line1"
    [ -n "$rate_compact" ] && printf "%b" "$rate_compact"
else
    # 寬：維持原本的三行版 (line1 + 兩條長條圖)
    printf "%b" "$line1"
    [ -n "$rate_lines" ] && printf "\n\n%b" "$rate_lines"
fi

exit 0
