# shellcheck shell=bash
# Biblioteca de inicio de Termux: dashboard, prompt y utilidades.
# Se carga desde ~/.bashrc en shells interactivos.

TERMUX_HOME_CONFIG="${TERMUX_HOME_CONFIG:-$HOME/.config/termux-home/config.sh}"
TERMUX_HOME_MAX_SESSIONS=5

if [ -r "$TERMUX_HOME_CONFIG" ]; then
    # shellcheck disable=SC1090
    . "$TERMUX_HOME_CONFIG"
fi
[ -n "${TERMUX_HOME_MAX_SESSIONS:-}" ] || TERMUX_HOME_MAX_SESSIONS=5
# Compatibilidad con configuraciones antiguas
[ -n "${TERMUX_HOME_MAX_PROJECTS:-}" ] && TERMUX_HOME_MAX_SESSIONS="$TERMUX_HOME_MAX_PROJECTS"

_TH_USE_COLOR=0
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    _TH_USE_COLOR=1
fi
_th_color() {
    if [ "$_TH_USE_COLOR" = "1" ]; then
        printf '%b' "$1"
    else
        printf '%s' ""
    fi
}

# Tokyo Night (aproximación 256 colores) con layout retro de barras.
_th_reset=$(_th_color '\033[0m')
_th_bold=$(_th_color '\033[1m')
_th_text=$(_th_color '\033[38;5;153m')
_th_subtext=$(_th_color '\033[38;5;153m')
_th_muted=$(_th_color '\033[38;5;103m')
_th_dim=$(_th_color '\033[38;5;60m')
_th_border=$(_th_color '\033[38;5;60m')
_th_bar_bg=$(_th_color '\033[38;5;237m')
_th_cyan=$(_th_color '\033[38;5;117m')
_th_green=$(_th_color '\033[38;5;149m')
_th_yellow=$(_th_color '\033[38;5;179m')
_th_red=$(_th_color '\033[38;5;210m')
_th_blue=$(_th_color '\033[38;5;111m')
_th_orange=$(_th_color '\033[38;5;215m')
_th_magenta=$(_th_color '\033[38;5;141m')
_th_mauve=$(_th_color '\033[38;5;141m')
_th_teal=$(_th_color '\033[38;5;117m')
_th_white=$(_th_color '\033[1;38;5;153m')
_th_lightblue=$(_th_color '\033[38;5;111m')

_th_human_size() {
    local bytes="${1:-0}"
    awk -v b="$bytes" 'BEGIN {
        split("B KB MB GB TB", u, " ");
        i = 1;
        while (b >= 1024 && i < 5) { b /= 1024; i++ }
        if (i == 1) printf "%.0f %s", b, u[i];
        else if (b >= 100) printf "%.0f %s", b, u[i];
        else printf "%.1f %s", b, u[i];
    }'
}

_TH_CACHE_DIR="$HOME/.cache/termux-home"
_TH_STATUS_CACHE="$_TH_CACHE_DIR/status"
_TH_STATUS_LOCK="$_TH_CACHE_DIR/status.refresh.lock"
_TH_STATUS_TIMEOUT="${TERMUX_HOME_STATUS_TIMEOUT:-30}"
if ! [[ "$_TH_STATUS_TIMEOUT" =~ ^[1-9][0-9]*$ ]]; then
    _TH_STATUS_TIMEOUT=30
fi
_TH_BATTERY_TIMEOUT="${TERMUX_HOME_BATTERY_TIMEOUT:-5}"
if ! [[ "$_TH_BATTERY_TIMEOUT" =~ ^[1-9][0-9]*$ ]]; then
    _TH_BATTERY_TIMEOUT=5
fi

_th_refresh_status_cache() {
    mkdir -p "$_TH_CACHE_DIR" 2>/dev/null || return 0
    local lock="$_TH_STATUS_LOCK" now mtime max_age
    if [ -d "$lock" ]; then
        now=$(date +%s)
        mtime=$(stat -c '%Y' "$lock" 2>/dev/null || printf '0')
        max_age=$((_TH_STATUS_TIMEOUT * 2 + 10))
        if [ $((now - mtime)) -lt "$max_age" ]; then
            return 0
        fi
        rm -rf "$lock" 2>/dev/null || true
    fi
    mkdir "$lock" 2>/dev/null || return 0

    local pid
    (
        trap 'rm -rf "$lock"' EXIT
        local battery="" ip=""
        if command -v termux-battery-status >/dev/null 2>&1; then
            battery=$(timeout "$_TH_STATUS_TIMEOUT" termux-battery-status 2>/dev/null | sed -n 's/.*"percentage": *\([0-9][0-9]*\).*/\1/p' | head -n1)
        fi
        if command -v termux-wifi-connectioninfo >/dev/null 2>&1; then
            ip=$(timeout "$_TH_STATUS_TIMEOUT" termux-wifi-connectioninfo 2>/dev/null | sed -n 's/.*"ip": *"\([0-9.]*\)".*/\1/p' | head -n1)
        fi
        printf 'battery=%s\nip=%s\nts=%s\n' "$battery" "$ip" "$(date +%s)" > "$_TH_STATUS_CACHE.tmp" 2>/dev/null
        mv -f "$_TH_STATUS_CACHE.tmp" "$_TH_STATUS_CACHE" 2>/dev/null
    ) </dev/null >/dev/null 2>&1 &
    pid=$!
    disown "$pid" 2>/dev/null || true
}

_th_status_cache_get() {
    local key="$1" now ts
    now=$(date +%s)
    if [ ! -r "$_TH_STATUS_CACHE" ]; then
        _th_refresh_status_cache
        return 0
    fi
    ts=$(sed -n 's/^ts=//p' "$_TH_STATUS_CACHE" | head -n1)
    if [ -z "$ts" ] || [ $((now - ts)) -gt 120 ]; then
        _th_refresh_status_cache
    fi
    sed -n "s/^${key}=//p" "$_TH_STATUS_CACHE" | head -n1
}

_th_battery() {
    local cap=""
    # Consulta en vivo para no mostrar un porcentaje obsoleto de la caché.
    if command -v termux-battery-status >/dev/null 2>&1; then
        cap=$(timeout "$_TH_BATTERY_TIMEOUT" termux-battery-status 2>/dev/null | sed -n 's/.*"percentage": *\([0-9][0-9]*\).*/\1/p' | head -n1)
    fi
    if [ -z "$cap" ]; then
        cap=$(_th_status_cache_get battery)
    fi
    [ -n "$cap" ] && printf '%s%%' "$cap"
}

_th_ip() {
    _th_status_cache_get ip
}

_th_update_summary() {
    local stamp="$HOME/.local/state/termux-home/last-update"
    if [ -r "$stamp" ]; then
        local raw pretty
        raw=$(cat "$stamp" 2>/dev/null)
        pretty=$(date -d "$raw" '+%d/%m %-I:%M %p' 2>/dev/null || printf '%s' "$raw")
        printf '%s' "$pretty"
    else
        printf 'nunca'
    fi
}

_th_short_path() {
    local path="$1"
    case "$path" in
        "$HOME") printf '~' ;;
        "$HOME"/*) printf '~%s' "${path#"$HOME"}" ;;
        *) printf '%s' "$path" ;;
    esac
}

_th_find_sessions() {
    _TH_SESSION_IDS=()
    _TH_SESSION_TITLES=()
    _TH_SESSION_DIRS=()
    _TH_SESSION_WHENS=()
    local db="$HOME/.local/share/opencode/opencode.db"
    [ -r "$db" ] || return 0
    command -v sqlite3 >/dev/null 2>&1 || return 0
    local max="${TERMUX_HOME_MAX_SESSIONS:-5}"
    local sid title dir when
    while IFS=$'\t' read -r sid title dir when; do
        [ -n "$sid" ] || continue
        _TH_SESSION_IDS+=("$sid")
        _TH_SESSION_TITLES+=("$title")
        _TH_SESSION_DIRS+=("$dir")
        _TH_SESSION_WHENS+=("$when")
    done < <(timeout 1 sqlite3 -readonly -separator $'\t' "$db" \
        "SELECT id,
                COALESCE(NULLIF(replace(replace(replace(title, char(9), ' '), char(10), ' '), char(13), ' '), ''), '(sin título)'),
                COALESCE(NULLIF(directory, ''), '$HOME'),
                strftime('%d/%m ', time_updated / 1000, 'unixepoch', 'localtime') ||
                ltrim(strftime('%I:%M %p', time_updated / 1000, 'unixepoch', 'localtime'), '0')
         FROM session_v2
         WHERE parent_id IS NULL
         ORDER BY time_updated DESC
         LIMIT $max;" 2>/dev/null)
}

_th_truncate() {
    local text="$1" max="$2"
    if [ "${#text}" -le "$max" ]; then
        printf '%s' "$text"
    else
        printf '%s…' "${text:0:$((max - 1))}"
    fi
}

# Helpers de render del dashboard (layout retro con barras, ancho responsive).
_th_rule() {
    local n="$1" ch="${2:-─}" out
    [ "$n" -gt 0 ] || return 0
    printf -v out '%*s' "$n" ''
    printf '%s' "${out// /$ch}"
}

_th_term_cols() {
    local cols="${COLUMNS:-}"
    if ! [[ "$cols" =~ ^[0-9]+$ ]] || [ "$cols" -le 0 ]; then
        cols=$(stty size < /dev/tty 2>/dev/null | awk '{print $2}')
    fi
    if ! [[ "$cols" =~ ^[0-9]+$ ]] || [ "$cols" -le 0 ]; then
        cols=54
    fi
    printf '%s' "$cols"
}

_th_plain_row() {
    local content="$1" plain_len="$2" inner="$3" pad
    pad=$((inner - plain_len))
    [ "$pad" -lt 0 ] && pad=0
    printf '%*s %s%s%*s\n' "${_TH_DASH_MARGIN:-1}" "" "$content" "$_th_reset" "$pad" ""
}

_th_double_rule() {
    local left="$1" right="$2" inner="$3"
    printf '%*s%s%s%s%s%s\n' "${_TH_DASH_MARGIN:-1}" "" \
        "$_th_border" "$left" "$(_th_rule "$inner" "═")" "$right" "$_th_reset"
}

_th_double_row() {
    local content="$1" plain_len="$2" inner="$3" pad
    pad=$((inner - plain_len))
    [ "$pad" -lt 0 ] && pad=0
    printf '%*s%s║%s%s%s%*s%s║%s\n' "${_TH_DASH_MARGIN:-1}" "" \
        "$_th_border" "$_th_reset" "$content" "$_th_reset" "$pad" "" "$_th_border" "$_th_reset"
}

_th_retro_header() {
    local box_w="$1" model="$2" android="$3"
    local inner=$((box_w - 2))
    local model_disp="${model:-?}"
    local android_plain=""
    [ -n "$android" ] && android_plain="Android $android"
    local max_model
    if [ -n "$android_plain" ]; then
        max_model=$((inner - 4 - 10 - ${#android_plain} - 1))
        [ "$max_model" -lt 4 ] && android_plain=""
    fi
    if [ -z "$android_plain" ]; then
        max_model=$((inner - 4 - 10 - 1))
    fi
    [ "$max_model" -lt 4 ] && max_model=4
    if [ "${#model_disp}" -gt "$max_model" ]; then
        model_disp=$(_th_truncate "$model_disp" "$max_model")
    fi
    local title_plain="  TERMUX // ${model_disp}"
    local title_colored="  ${_th_yellow}${_th_bold}TERMUX${_th_reset} ${_th_orange}${_th_bold}//${_th_reset} ${_th_text}${model_disp}${_th_reset}"
    local spaces
    if [ -n "$android_plain" ]; then
        local gap=$((inner - ${#title_plain} - ${#android_plain} - 2))
        [ "$gap" -lt 1 ] && gap=1
        printf -v spaces '%*s' "$gap" ''
        title_colored+="${spaces}${_th_muted}${android_plain}${_th_reset}  "
        title_plain+="${spaces}${android_plain}  "
    else
        title_colored+="  "
        title_plain+="  "
    fi
    _th_double_rule "╔" "╗" "$inner"
    _th_double_row "$title_colored" "${#title_plain}" "$inner"
    _th_double_rule "╚" "╝" "$inner"
}

# Cartel grande TERMUX en la parte superior, centrado. Usa bloques Unicode con
# un color Tokyo Night por letra (cian→azul→violeta→rojo→amarillo→naranja).
# Hay dos tamaños para no desbordar en terminales estrechas: 47 columnas si la
# caja mide al menos 47, 35 si mide al menos 35; en anchos menores se omite.
_th_banner() {
    local cols="$1" box_w="$2" width margin i r
    local -a glyphs colors lines row
    if [ "$box_w" -ge 47 ]; then
        width=47
        glyphs=(
            "███████|  ███  |  ███  |  ███  |  ███  "
            "███████|██     |██████ |██     |███████"
            "██████ |██   ██|██████ |██  ██ |██   ██"
            "██   ██|███ ███|██ █ ██|██   ██|██   ██"
            "██   ██|██   ██|██   ██|██   ██| █████ "
            "██   ██| ██ ██ |  ███  | ██ ██ |██   ██"
        )
    elif [ "$box_w" -ge 35 ]; then
        width=35
        glyphs=(
            "█████|  █  |  █  |  █  |  █  "
            "█████|█    |████ |█    |█████"
            "████ |█  █ |████ |█  █ |█  █ "
            "█   █|██ ██|█ █ █|█   █|█   █"
            "█   █|█   █|█   █|█   █| ███ "
            "█   █| █ █ |  █  | █ █ |█   █"
        )
    else
        return 0
    fi

    margin=$(( (cols - width) / 2 ))
    [ "$margin" -lt 0 ] && margin=0
    colors=("$_th_cyan" "$_th_blue" "$_th_magenta" "$_th_red" "$_th_yellow" "$_th_orange")
    lines=("" "" "" "" "")
    for ((i=0; i<6; i++)); do
        IFS='|' read -r -a row <<< "${glyphs[$i]}"
        for ((r=0; r<5; r++)); do
            lines[r]+="${colors[$i]}${row[$r]}"
            [ "$i" -lt 5 ] && lines[r]+=" "
        done
    done
    for ((r=0; r<5; r++)); do
        printf '%*s%s%s\n' "$margin" "" "${lines[$r]}" "$_th_reset"
    done
    printf '\n'
}

_th_retro_actions() {
    local inner="$1"
    local -a keys=("Enter" "o" "u" "1-5" "e" "l" "r" "s" "q")
    local -a labels=("Terminal" "OpenCode" "Actualizar" "Sesión" "Espacio" "Logs" "Refrescar" "Sesame-root" "Salir")
    local n=${#keys[@]} ncols gap i c r width total rows pad spaces
    local -a col_w
    for ncols in 3 2 1; do
        col_w=()
        for ((c=0; c<ncols; c++)); do col_w[c]=0; done
        for ((i=0; i<n; i++)); do
            c=$((i % ncols))
            width=$(( ${#keys[$i]} + 3 + ${#labels[$i]} ))
            [ "$width" -gt "${col_w[$c]}" ] && col_w[$c]=$width
        done
        for gap in 2 1; do
            total=0
            for ((c=0; c<ncols; c++)); do
                total=$((total + col_w[c]))
                [ "$c" -lt $((ncols - 1)) ] && total=$((total + gap))
            done
            if [ "$total" -le $((inner - 1)) ]; then
                rows=$(( (n + ncols - 1) / ncols ))
                for ((r=0; r<rows; r++)); do
                    local line_colored="" line_plain="" first=1
                    for ((c=0; c<ncols; c++)); do
                        i=$((r * ncols + c))
                        [ "$i" -lt "$n" ] || continue
                        local k="${keys[$i]}" l="${labels[$i]}"
                        local cell_plain="[$k] $l"
                        local cell_colored="${_th_yellow}${_th_bold}[$k]${_th_reset} ${_th_text}${l}${_th_reset}"
                        if [ "$first" = "1" ]; then
                            first=0
                        else
                            printf -v spaces '%*s' "$gap" ''
                            line_colored+="$spaces"
                            line_plain+="$spaces"
                        fi
                        line_colored+="$cell_colored"
                        line_plain+="$cell_plain"
                        pad=$((col_w[c] - ${#cell_plain}))
                        if [ "$pad" -gt 0 ]; then
                            printf -v spaces '%*s' "$pad" ''
                            line_colored+="$spaces"
                            line_plain+="$spaces"
                        fi
                    done
                    _th_plain_row "$line_colored" "${#line_plain}" "$inner"
                done
                return 0
            fi
        done
    done
}

termux_dashboard_render() {
    _th_find_sessions
    local model android battery avail ip opencode_state db_size last_update
    model=$(getprop ro.product.model 2>/dev/null | tr -d '\r')
    android=$(getprop ro.build.version.release 2>/dev/null | tr -d '\r')
    battery=$(_th_battery)
    avail=$(df -h "$HOME" 2>/dev/null | awk 'NR==2 {print $4}')
    ip=$(_th_ip)
    if pgrep -f 'opencode/index.js' >/dev/null 2>&1; then
        opencode_state="activo"
        opencode_color="$_th_green$_th_bold"
        opencode_dot="●"
    else
        opencode_state="inactivo"
        opencode_color="$_th_text"
        opencode_dot="○"
    fi
    db_size=""
    if [ -f "$HOME/.local/share/opencode/opencode.db" ]; then
        db_size=$(_th_human_size "$(stat -c '%s' "$HOME/.local/share/opencode/opencode.db" 2>/dev/null || echo 0)")
    fi
    last_update=$(_th_update_summary)

    local bat_color="$_th_dim" bat_num=""
    bat_num="${battery%\%}"
    if [ -n "$bat_num" ] && [[ "$bat_num" =~ ^[0-9]+$ ]]; then
        if [ "$bat_num" -le 15 ]; then bat_color="$_th_red"
        elif [ "$bat_num" -lt 40 ]; then bat_color="$_th_yellow"
        else bat_color="$_th_green"
        fi
    fi

    local cols box_w inner
    cols=$(_th_term_cols)
    box_w=$((cols - 2))
    [ "$box_w" -gt 58 ] && box_w=58
    [ "$box_w" -lt 40 ] && box_w=40
    [ "$box_w" -gt "$cols" ] && box_w=$cols
    inner=$((box_w - 2))
    _TH_DASH_MARGIN=$(( (cols - box_w) / 2 ))
    [ "$_TH_DASH_MARGIN" -lt 0 ] && _TH_DASH_MARGIN=0

    printf '\n'
    _th_banner "$cols" "$box_w"
    _th_retro_header "$box_w" "$model" "$android"
    _th_plain_row "" 0 "$inner"

    local bat_val="${battery:-n/d}"
    local bar_w=16 bar_fill=0
    if [ -n "$bat_num" ] && [[ "$bat_num" =~ ^[0-9]+$ ]]; then
        bar_fill=$(( (bat_num * bar_w + 50) / 100 ))
        [ "$bar_fill" -lt 0 ] && bar_fill=0
        [ "$bar_fill" -gt "$bar_w" ] && bar_fill=$bar_w
    fi
    local bar_filled="" bar_empty=""
    if [ "$bar_fill" -gt 0 ]; then
        printf -v bar_filled '%*s' "$bar_fill" ''
        bar_filled=${bar_filled// /█}
    fi
    if [ "$bar_fill" -lt "$bar_w" ]; then
        printf -v bar_empty '%*s' "$((bar_w - bar_fill))" ''
        bar_empty=${bar_empty// /░}
    fi
    local bat_plain="Batería  [${bar_filled}${bar_empty}] ${bat_val}"
    local bat_colored="${_th_muted}Batería${_th_reset}  ${_th_muted}[${_th_reset}${bat_color}${bar_filled}${_th_bar_bg}${bar_empty}${_th_reset}${_th_muted}]${_th_reset} ${bat_color}${_th_bold}${bat_val}${_th_reset}"
    _th_plain_row "$bat_colored" "${#bat_plain}" "$inner"

    local avail_val="${avail:-?}" ip_val="${ip:-n/d}"
    ip_val=$(_th_truncate "$ip_val" 24)
    local net_plain="Libre    ${avail_val}    IP ${ip_val}"
    local net_colored="${_th_muted}Libre${_th_reset}    ${_th_cyan}${_th_bold}${avail_val}${_th_reset}    ${_th_muted}IP${_th_reset} ${_th_blue}${_th_bold}${ip_val}${_th_reset}"
    _th_plain_row "$net_colored" "${#net_plain}" "$inner"

    local oc_plain="OpenCode ${opencode_dot} ${opencode_state}"
    local oc_colored="${_th_muted}OpenCode${_th_reset} ${opencode_color}${opencode_dot} ${opencode_state}${_th_reset}"
    if [ -n "$db_size" ]; then
        oc_plain+=" · ${db_size}"
        oc_colored+=" ${_th_dim}·${_th_reset} ${_th_muted}${db_size}${_th_reset}"
    fi
    _th_plain_row "$oc_colored" "${#oc_plain}" "$inner"

    local pkg_plain="Últ. actualización ${last_update}"
    local pkg_colored="${_th_muted}Últ. actualización${_th_reset} ${_th_yellow}${_th_bold}${last_update}${_th_reset}"
    _th_plain_row "$pkg_colored" "${#pkg_plain}" "$inner"

    _th_plain_row "" 0 "$inner"

    local count="${#_TH_SESSION_IDS[@]}"
    local sec_title="Sesiones recientes"
    local sec_left="── "
    local count_plain="${count}"
    local dashes=$((inner - ${#sec_left} - ${#sec_title} - 1 - 1 - ${#count_plain}))
    [ "$dashes" -lt 2 ] && dashes=2
    local sec_rule
    sec_rule=$(_th_rule "$dashes")
    local sec_colored="${_th_dim}${sec_left}${_th_reset}${_th_yellow}${_th_bold}${sec_title}${_th_reset}${_th_dim} ${sec_rule} ${_th_reset}${_th_orange}${_th_bold}${count_plain}${_th_reset}"
    local sec_plain="${sec_left}${sec_title} ${sec_rule} ${count_plain}"
    _th_plain_row "$sec_colored" "${#sec_plain}" "$inner"

    _th_plain_row "" 0 "$inner"

    if [ "$count" -gt 0 ]; then
        local i=0 sid title dir when short_dir title_show spaces
        local num_w=${#count}
        local prefix_len=$((num_w + 3))
        local title_max=$((inner - prefix_len - 2))
        [ "$title_max" -lt 12 ] && title_max=12
        for sid in "${_TH_SESSION_IDS[@]}"; do
            title="${_TH_SESSION_TITLES[$i]}"
            dir="${_TH_SESSION_DIRS[$i]}"
            when="${_TH_SESSION_WHENS[$i]}"
            title_show=$(_th_truncate "$title" "$title_max")
            local line1_plain="[$((i + 1))] ${title_show}"
            local line1_colored="${_th_yellow}${_th_bold}[$((i + 1))]${_th_reset} ${_th_white}${title_show}${_th_reset}"
            _th_plain_row "$line1_colored" "${#line1_plain}" "$inner"

            short_dir=$(_th_short_path "$dir")
            local meta_max=$((inner - 2 - prefix_len - ${#when} - 5))
            [ "$meta_max" -lt 6 ] && meta_max=6
            short_dir=$(_th_truncate "$short_dir" "$meta_max")
            printf -v spaces '%*s' "$prefix_len" ''
            local line2_plain="${spaces}${when}  ·  ${short_dir}"
            local line2_colored="${spaces}${_th_yellow}${when}${_th_reset}  ${_th_dim}·${_th_reset}  ${_th_cyan}${short_dir}${_th_reset}"
            _th_plain_row "$line2_colored" "${#line2_plain}" "$inner"
            i=$((i + 1))
        done
    else
        local empty_plain="(sin sesiones)"
        _th_plain_row "${_th_dim}${empty_plain}${_th_reset}" "${#empty_plain}" "$inner"
    fi

    _th_plain_row "" 0 "$inner"
    if [ -t 1 ]; then
        _th_retro_actions "$inner"
    fi
}
termux_dashboard_menu() {
    local key sid dir title status
    while true; do
        termux_dashboard_render
        printf '%*s%s❯%s ' "$(( ${_TH_DASH_MARGIN:-1} + 1 ))" "" "$_th_orange$_th_bold" "$_th_reset"
        while true; do
            IFS= read -rsn1 key
            local read_rc=$?
            if [ "$read_rc" -eq 0 ]; then
                break
            fi
            if [ "$read_rc" -gt 128 ] && [ "$read_rc" -ne 130 ] && [ -t 0 ]; then
                # Interrupted by terminal resize / background job: repaint and keep waiting.
                printf '\n'
                continue 2
            fi
            printf '\n'
            return 0
        done
        case "$key" in
            ''|$'\n'|$'\r'|q|Q)
                printf '\n'
                return 0
                ;;
            u|U)
                printf '\n'
                termux-update
                printf '\n%sPulsa Enter para volver al dashboard...%s' "$_th_dim" "$_th_reset"
                IFS= read -r _
                ;;
            o|O)
                printf '\n'
                command opencode
                return $?
                ;;
            e|E)
                printf '\n'
                termux-espacio
                printf '\n%sPulsa Enter para volver al dashboard...%s' "$_th_dim" "$_th_reset"
                IFS= read -r _
                ;;
            l|L)
                printf '\n'
                termux-logs
                printf '\n%sPulsa Enter para volver al dashboard...%s' "$_th_dim" "$_th_reset"
                IFS= read -r _
                ;;
            r|R)
                printf '\n'
                _th_refresh_status_cache
                sleep 1
                ;;
            s|S)
                printf '\n'
                if command -v sesame-root >/dev/null 2>&1; then
                    command sesame-root
                    return $?
                elif [ -x "$HOME/bin/sesame-root" ]; then
                    "$HOME/bin/sesame-root"
                    return $?
                fi
                printf '%sNo se encontró sesame-root (PATH o ~/bin/sesame-root).%s\n' "$_th_yellow" "$_th_reset"
                printf '\n%sPulsa Enter para volver al dashboard...%s' "$_th_dim" "$_th_reset"
                IFS= read -r _
                ;;

            [1-9])
                local idx=$((key - 1))
                sid="${_TH_SESSION_IDS[$idx]:-}"
                if [ -n "$sid" ]; then
                    title="${_TH_SESSION_TITLES[$idx]:-}"
                    dir="${_TH_SESSION_DIRS[$idx]:-$HOME}"
                    printf '\n%sAbriendo sesión:%s %s%s%s\n' "$_th_green" "$_th_reset" "$_th_white" "$title" "$_th_reset"
                    [ -d "$dir" ] && cd "$dir" || cd "$HOME"
                    command opencode --session "$sid" "$dir"
                    return $?
                else
                    printf '\n%sNo hay sesión en esa posición.%s\n\n' "$_th_yellow" "$_th_reset"
                fi
                ;;
            *)
                printf '\n%sTecla no reconocida. Enter para continuar...%s' "$_th_yellow" "$_th_reset"
                IFS= read -rsn1 _
                printf '\n'
                ;;
        esac
    done
}

termux-dashboard() {
    termux_dashboard_menu "$@"
}

termux-update() {
    "$HOME/bin/termux-update" "$@"
}

_th_du_section() {
    local title="$1" root="$2" kb path
    printf '\n  %s▌%s %s%s%s\n' "$_th_orange" "$_th_reset" "$_th_white" "$title" "$_th_reset"
    local -a dirs=()
    local d
    while IFS= read -r -d '' d; do
        dirs+=("$d")
    done < <(find "$root" -mindepth 1 -maxdepth 1 -type d -print0 2>/dev/null)
    if [ "${#dirs[@]}" -eq 0 ]; then
        printf '    %s(sin subcarpetas)%s\n' "$_th_dim" "$_th_reset"
        return 0
    fi
    du -sk "${dirs[@]}" 2>/dev/null | sort -rn | while IFS=$'\t' read -r kb path; do
        [ -n "$kb" ] || continue
        printf '    %s%9s%s  %s%s%s\n' "$_th_green" "$(_th_human_size "$((kb * 1024))")" "$_th_reset" \
            "$_th_lightblue" "${path/#$HOME/~}" "$_th_reset"
    done
}

termux-espacio() {
    printf '%sCalculando uso de disco en Termux...%s %s(puede tardar)%s\n' \
        "$_th_cyan" "$_th_reset" "$_th_dim" "$_th_reset"
    _th_du_section "Home" "$HOME"
    _th_du_section "Prefijo Termux" "$PREFIX"
    printf '\n  %sTotal:%s\n' "$_th_bold" "$_th_reset"
    du -sh "$HOME" "$PREFIX" 2>/dev/null | while IFS=$'\t' read -r size path; do
        printf '    %s%9s%s  %s%s%s\n' "$_th_green" "$size" "$_th_reset" "$_th_lightblue" "${path/#$HOME/~}" "$_th_reset"
    done
}

termux-logs() {
    local f
    local upd="$HOME/.local/state/termux-home/termux-update.log"
    if [ -r "$upd" ]; then
        printf '%s--- termux-update.log (últimas 20 líneas) ---%s\n' "$_th_cyan" "$_th_reset"
        tail -n 20 "$upd"
    fi
    local oc_log
    oc_log=$(ls -t "$HOME/.local/share/opencode/log"/*.log 2>/dev/null | head -n1)
    if [ -n "$oc_log" ] && [ -r "$oc_log" ]; then
        printf '%s--- %s (últimas 15 líneas) ---%s\n' "$_th_cyan" "$(basename "$oc_log")" "$_th_reset"
        tail -n 15 "$oc_log"
    fi
    if [ -r "$PREFIX/var/log/apt/term.log" ]; then
        printf '%s--- apt/term.log (últimas 15 líneas) ---%s\n' "$_th_cyan" "$_th_reset"
        tail -n 15 "$PREFIX/var/log/apt/term.log"
    fi
}

_termux_git_prompt() {
    local dir="$PWD" branch="" changes gitdir="$PWD/.git" head=""
    if [ -f "$gitdir/HEAD" ]; then
        IFS= read -r head < "$gitdir/HEAD" 2>/dev/null || true
        case "$head" in
            "ref: refs/heads/"*) branch="${head#ref: refs/heads/}" ;;
            "ref: "*) branch="${head##*/}" ;;
            *) branch="${head:0:7}" ;;
        esac
        if command -v timeout >/dev/null 2>&1; then
            changes=$(timeout 0.25 git --no-optional-locks -C "$dir" status --porcelain=v1 --untracked-files=no 2>/dev/null | wc -l | tr -d ' ')
        else
            changes=$(git --no-optional-locks -C "$dir" status --porcelain=v1 --untracked-files=no 2>/dev/null | wc -l | tr -d ' ')
        fi
        local dim="\[${_th_dim}\]"
        local green="\[${_th_green}\]"
        local orange="\[${_th_orange}\]"
        local change_part=""
        if [ "${changes:-0}" -gt 0 ]; then
            change_part=" ${orange}●${green}${changes}"
        fi
        printf ' %s(%s%s%s%s)' "$dim" "$green" "${branch:-?}" "$change_part" "$dim"
    fi
}

_termux_prompt_command() {
    local status=$?
    local now
    printf -v now '%(%I:%M %p)T' -1
    now="${now#0}"
    local dir
    dir=$(_th_short_path "$PWD")
    local gitpart
    gitpart=$(_termux_git_prompt)
    local status_part=""
    if [ "$status" -ne 0 ]; then
        status_part=" \[${_th_red}\][exit $status]\[${_th_reset}\]"
    fi
    # Readline must know every ANSI color sequence is zero-width; without \[...\]
    # wrappers it miscounts the prompt width and history navigation leaves old text behind.
    PS1="\n\[${_th_cyan}\]${dir}${gitpart}\[${_th_reset}\] \[${_th_muted}\]${now}\[${_th_reset}\]${status_part}\n\[${_th_orange}\]\[${_th_bold}\]❯\[${_th_reset}\] "
}

if [ -n "${BASH_VERSION:-}" ]; then
    case ";${PROMPT_COMMAND:-};" in
        *";_termux_prompt_command;"*) ;;
        *) PROMPT_COMMAND="_termux_prompt_command${PROMPT_COMMAND:+; $PROMPT_COMMAND}" ;;
    esac
fi
