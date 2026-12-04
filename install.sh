#!/bin/bash
# Instala GDW Vault como aplicación de macOS:
#   1. Copia el .app a /Applications
#   2. Crea un LaunchAgent para arrancar al iniciar sesión
#   3. Actualiza el wrapper CLI (gdw-vault) para apuntar a /Applications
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
MCP_EXECUTABLE="$INSTALLED_APP/Contents/Helpers/GDW Vault MCP.app/Contents/MacOS/GDW Vault MCP"

uninstall() {
    echo "==> Deteniendo y desinstalando…"
    bash "$LAUNCH_AGENT_HELPER" remove
    rm -f "$PLIST"
    if [[ -L "$CLI_LINK" && "$(readlink "$CLI_LINK")" == "$MCP_EXECUTABLE" ]] ||
       [[ -f "$CLI_LINK" ]] && grep -Fqx "exec \"$MCP_EXECUTABLE\" \"\$@\"" "$CLI_LINK"; then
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
if [[ -e "$CLI_LINK" && ! -L "$CLI_LINK" ]] &&
   ! grep -Fqx "exec \"$MCP_EXECUTABLE\" \"\$@\"" "$CLI_LINK"; then
    echo "✕ $CLI_LINK existe y no es un enlace simbólico; revísalo antes de cambiarlo." >&2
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

# 3. Wrapper CLI apuntando a la app instalada
echo "==> Actualizando wrapper CLI…"
cat > "$WRAPPER" <<WRAPPER
#!/bin/bash
exec "$MCP_EXECUTABLE" "\$@"
WRAPPER
chmod +x "$WRAPPER"
echo "==> Actualizando enlace CLI global…"
sudo mkdir -p "$(dirname "$CLI_LINK")"
CLI_WRAPPER_TMP="$(mktemp)"
trap 'rm -f "$CLI_WRAPPER_TMP"' EXIT
cat > "$CLI_WRAPPER_TMP" <<WRAPPER
#!/bin/bash
exec "$MCP_EXECUTABLE" "\$@"
WRAPPER
sudo rm -f "$CLI_LINK"
sudo install -m 755 "$CLI_WRAPPER_TMP" "$CLI_LINK"
rm -f "$CLI_WRAPPER_TMP"
trap - EXIT

echo "✓ Instalado:"
echo "  App:        $INSTALLED_APP"
echo "  Autoinicio: $PLIST"
echo "  CLI/MCP:    $WRAPPER"
echo "  CLI global: $CLI_LINK"
