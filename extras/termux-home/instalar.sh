#!/data/data/com.termux/files/usr/bin/bash
# Instalador del dashboard de shell Termux Home para la APK ya instalada.
# Uso recomendado:
#   curl -fsSL https://raw.githubusercontent.com/rudiel1997/termux-opencode-ime-patch/main/extras/termux-home/instalar.sh | bash
# También funciona desde una copia local del repo: bash extras/termux-home/instalar.sh

set -u

BASE_URL="${TERMUX_HOME_BASE_URL:-https://raw.githubusercontent.com/rudiel1997/termux-opencode-ime-patch/main/extras/termux-home}"
HOME_DIR="${HOME:-/data/data/com.termux/files/home}"
BIN_DIR="$HOME_DIR/bin"
CONFIG_DIR="$HOME_DIR/.config/termux-home"
BASHRC="$HOME_DIR/.bashrc"

say() { printf '%s\n' "$*"; }
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }

TMP_DIR=""
cleanup() {
    if [ -n "$TMP_DIR" ] && [ -d "$TMP_DIR" ]; then
        rm -rf "$TMP_DIR"
    fi
}
trap cleanup EXIT

SCRIPT_PATH="${BASH_SOURCE[0]:-}"
SCRIPT_DIR=""
if [ -n "$SCRIPT_PATH" ] && [ -f "$SCRIPT_PATH" ]; then
    SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" 2>/dev/null && pwd || true)"
fi

SRC_DIR=""
if [ -n "$SCRIPT_DIR" ] \
    && [ -f "$SCRIPT_DIR/bin/termux-home.sh" ] \
    && [ -f "$SCRIPT_DIR/bin/termux-dashboard" ] \
    && [ -f "$SCRIPT_DIR/bin/termux-update" ] \
    && [ -f "$SCRIPT_DIR/.config/termux-home/config.sh" ] \
    && [ -f "$SCRIPT_DIR/bashrc.snippet" ]; then
    SRC_DIR="$SCRIPT_DIR"
    say "Usando archivos locales de $SRC_DIR"
else
    TMP_DIR="$HOME_DIR/.cache/termux-home-install.$$"
    mkdir -p "$TMP_DIR/bin" "$TMP_DIR/.config/termux-home" \
        || fail "No se pudo crear la carpeta temporal: $TMP_DIR"
    SRC_DIR="$TMP_DIR"

    download() {
        local url="$1" dest="$2"
        if command -v curl >/dev/null 2>&1; then
            curl -fsSL --retry 2 --connect-timeout 15 "$url" -o "$dest"
        elif command -v wget >/dev/null 2>&1; then
            wget -q -O "$dest" "$url"
        else
            fail "No se encontró curl ni wget. Instala curl con: pkg install curl"
        fi
    }

    say "Descargando dashboard desde GitHub..."
    download "$BASE_URL/bin/termux-home.sh" "$SRC_DIR/bin/termux-home.sh" \
        || fail "No se pudo descargar termux-home.sh. Revisa tu conexión a Internet."
    download "$BASE_URL/bin/termux-dashboard" "$SRC_DIR/bin/termux-dashboard" \
        || fail "No se pudo descargar termux-dashboard. Revisa tu conexión a Internet."
    download "$BASE_URL/bin/termux-update" "$SRC_DIR/bin/termux-update" \
        || fail "No se pudo descargar termux-update. Revisa tu conexión a Internet."
    download "$BASE_URL/.config/termux-home/config.sh" "$SRC_DIR/.config/termux-home/config.sh" \
        || fail "No se pudo descargar config.sh. Revisa tu conexión a Internet."
    download "$BASE_URL/bashrc.snippet" "$SRC_DIR/bashrc.snippet" \
        || fail "No se pudo descargar bashrc.snippet. Revisa tu conexión a Internet."
fi

install_script() {
    local src="$1" dest="$2"
    mkdir -p "$(dirname "$dest")" || fail "No se pudo crear $(dirname "$dest")"
    if [ -f "$dest" ]; then
        cp -p "$dest" "$dest.bak" 2>/dev/null || true
        say "Actualizando $(basename "$dest") (copia previa en $(basename "$dest").bak)"
    fi
    cp "$src" "$dest" || fail "No se pudo copiar $(basename "$dest") a $dest"
    chmod 700 "$dest" || fail "No se pudo hacer ejecutable $dest"
}

install_script "$SRC_DIR/bin/termux-home.sh" "$BIN_DIR/termux-home.sh"
install_script "$SRC_DIR/bin/termux-dashboard" "$BIN_DIR/termux-dashboard"
install_script "$SRC_DIR/bin/termux-update" "$BIN_DIR/termux-update"

mkdir -p "$CONFIG_DIR" || fail "No se pudo crear $CONFIG_DIR"
if [ -f "$CONFIG_DIR/config.sh" ]; then
    say "Conservando configuración existente: $CONFIG_DIR/config.sh"
else
    cp "$SRC_DIR/.config/termux-home/config.sh" "$CONFIG_DIR/config.sh" \
        || fail "No se pudo copiar config.sh"
    chmod 600 "$CONFIG_DIR/config.sh" 2>/dev/null || true
    say "Creada configuración en $CONFIG_DIR/config.sh"
fi

mkdir -p "$HOME_DIR" || fail "No se pudo crear $HOME_DIR"
if [ -f "$BASHRC" ] && grep -q 'termux-home\.sh' "$BASHRC" 2>/dev/null; then
    say "$BASHRC ya carga termux-home.sh"
else
    {
        if [ -s "$BASHRC" ]; then
            printf '\n'
        fi
        cat "$SRC_DIR/bashrc.snippet"
        printf '\n'
    } >> "$BASHRC" || fail "No se pudo actualizar $BASHRC"
    say "Añadido el arranque del dashboard a $BASHRC"
fi

say ""
say "Listo. Dashboard instalado correctamente."
say ""
say "Para abrirlo ahora mismo: pulsa \"Inicio\" en el menú lateral de Termux."
say "También puedes ejecutar:"
say ""
say "  source ~/.bashrc && termux-dashboard"
say ""
say "Si aún aparece \"termux_dashboard_menu: command not found\", es de la sesión"
say "antigua que ya estaba abierta: pulsa \"Inicio\" para abrir el dashboard nuevo."
say ""
if ! command -v sqlite3 >/dev/null 2>&1; then
    say "Opcional: para ver las sesiones recientes de OpenCode ejecuta: pkg install sqlite3"
fi
if ! command -v termux-battery-status >/dev/null 2>&1; then
    say "Opcional: para batería e IP instala la app Termux:API y ejecuta: pkg install termux-api"
fi
if ! command -v opencode >/dev/null 2>&1; then
    say "Nota: OpenCode no está en el PATH; el dashboard lo usará cuando esté instalado."
fi
