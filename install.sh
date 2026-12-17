#!/bin/bash
# Instala GDW Vault como aplicación de macOS:
#   1. Copia el .app a /Applications
#   2. Crea un LaunchAgent para arrancar al iniciar sesión
#   3. Actualiza el wrapper local y el enlace simbólico CLI hacia /Applications
#
# Uso:
#   ./install.sh            instalar
#   ./install.sh uninstall  desinstalar

set -euo pipefail

APP_NAME="GDW Vault"
APP_DIR="$(cd "$(dirname "$0")" && pwd)/build/$APP_NAME.app"
INSTALLED_APP="/Applications/$APP_NAME.app"
PLIST="$HOME/Library/LaunchAgents/mx.gdw.vault.plist"
WRAPPER="$(cd "$(dirname "$0")" && pwd)/gdw-vault"
CLI_LINK="/usr/local/bin/gdw-vault"
LAUNCH_AGENT_HELPER="$(dirname "$0")/scripts/setup-launch-agent.sh"
APP_EXECUTABLE="$INSTALLED_APP/Contents/MacOS/GDW Vault"
MCP_EXECUTABLE="$INSTALLED_APP/Contents/Helpers/GDW Vault MCP.app/Contents/MacOS/GDW Vault MCP"

# El .pkg instala $CLI_LINK como symlink a APP_EXECUTABLE. Las versiones
# anteriores de install.sh creaban un script wrapper hacia MCP_EXECUTABLE;
# se reconoce para migrarlo sin confundirlo con un archivo ajeno.
legacy_wrapper_matches() {
    local expected
    expected="#!/bin/bash
exec \"$MCP_EXECUTABLE\" \"\$@\""
    [[ -f "$CLI_LINK" && ! -L "$CLI_LINK" ]] || return 1
    [[ "$(cat "$CLI_LINK" 2>/dev/null || true)" == "$expected" ]]
}

owned_cli_target() {
    local target="$1"
    [[ "$target" == "$APP_EXECUTABLE" || "$target" == "$MCP_EXECUTABLE" ]]
}

uninstall() {
    echo "==> Deteniendo y desinstalando…"
    bash "$LAUNCH_AGENT_HELPER" remove
    rm -f "$PLIST"
    if [[ -L "$CLI_LINK" ]] && owned_cli_target "$(readlink "$CLI_LINK")"; then
        sudo rm -f "$CLI_LINK"
    elif legacy_wrapper_matches; then
        sudo rm -f "$CLI_LINK"
    fi
    rm -rf "$INSTALLED_APP"
    echo "✓ Desinstalado. La base de datos (~/Library/Application Support/GDWVault) y el Keychain se conservan."
}

if [[ "${1:-}" == "uninstall" ]]; then
    uninstall
    exit 0
fi

[[ -d "$APP_DIR" ]] || { echo "✕ No existe $APP_DIR — ejecuta ./build.sh primero"; exit 1; }
if [[ -L "$CLI_LINK" ]] && ! owned_cli_target "$(readlink "$CLI_LINK")"; then
    echo "✕ $CLI_LINK apunta a otro destino; revísalo antes de cambiarlo." >&2
    exit 1
elif [[ -e "$CLI_LINK" && ! -L "$CLI_LINK" ]] && ! legacy_wrapper_matches; then
    echo "✕ $CLI_LINK existe y no pertenece a esta app; revísalo antes de cambiarlo." >&2
    exit 1
fi

# Firma antes de sustituir la app instalada, para conservarla si la firma falla.
SIGN_IDENTITY="${GDW_SIGN_IDENTITY:-GDW Development}"
SIGNING_IDENTITIES="$(security find-identity -v -p codesigning 2>/dev/null)"
if [[ -z "${GDW_SIGN_IDENTITY:-}" ]] &&
   ! grep -Fq "$SIGN_IDENTITY" <<< "$SIGNING_IDENTITIES"; then
    SIGN_IDENTITY="-"
fi

echo "==> Firmando con '$SIGN_IDENTITY'…"
"$(dirname "$0")/scripts/sign-app.sh" "$APP_DIR" "$SIGN_IDENTITY"

# 1. Copiar a /Applications
echo "==> Instalando en /Applications…"
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true
sudo rm -rf "$INSTALLED_APP"
sudo cp -R "$APP_DIR" "$INSTALLED_APP"
codesign --verify --strict "$INSTALLED_APP"

# 2. LaunchAgent: arranca al iniciar sesión y registra el servicio XPC
echo "==> Registrando LaunchAgent…"
GDW_VAULT_APP_PATH="$INSTALLED_APP" bash "$LAUNCH_AGENT_HELPER" install

# Eliminar la copia de build/: solo debe existir UNA app (la instalada),
# si no Spotlight/Launchpad la muestran duplicada.
rm -rf "$APP_DIR"

# 3. Wrapper local del repositorio y enlace simbólico CLI global
echo "==> Actualizando wrapper CLI…"
cat > "$WRAPPER" <<WRAPPER
#!/bin/bash
exec "$MCP_EXECUTABLE" "\$@"
WRAPPER
chmod +x "$WRAPPER"
echo "==> Actualizando enlace simbólico CLI global…"
sudo mkdir -p "$(dirname "$CLI_LINK")"
if [[ -e "$CLI_LINK" || -L "$CLI_LINK" ]]; then
    # Symlink propio o wrapper legado ya validados al inicio.
    sudo rm -f "$CLI_LINK"
fi
sudo ln -s "$APP_EXECUTABLE" "$CLI_LINK"

echo "✓ Instalado:"
echo "  App:        $INSTALLED_APP"
echo "  Autoinicio: $PLIST"
echo "  CLI/MCP:    $WRAPPER"
echo "  CLI global: $CLI_LINK"
