# GDW Vault

**Bóveda local de conexiones para macOS, gratis, con integración MCP y
autorización explícita.**

GDW Vault organiza conexiones SSH, SFTP, FTP, bases de datos, sitios web y APIs.
La aplicación nativa está escrita 100% en Swift y no requiere dependencias
externas. Guarda metadatos en **SQLite**, credenciales en el **Llavero de
macOS** y ofrece herramientas MCP para clientes compatibles, además de una CLI.

No es una bóveda compartida ni un servicio en la nube. La sincronización con
iCloud está desactivada; los datos de la bóveda se usan localmente en esta Mac.
Al conectarse a un servidor remoto, la aplicación envía las credenciales
necesarias a ese destino.

- **Versión:** [VERSION](./VERSION)
- **Costo:** gratis; descarga y uso sin costo. Donaciones opcionales.
- **CLI:** `gdw-vault version`
- **Descargar ahora (recomendado):** [instalador `.pkg` v1.7.3](https://github.com/josecruzchavez/gdw-vault/releases/latest/download/GDW-Vault-1.7.3-universal.pkg)
- **Otras descargas y versiones:** [GitHub Releases](https://github.com/josecruzchavez/gdw-vault/releases/latest)
- **Homebrew:** [tap de GDW Vault](https://github.com/josecruzchavez/homebrew-gdw-vault)
- **Extensión para VS Code / GitHub Copilot (solo macOS):** [GDW Vault MCP en Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=JosCruzChvez.gdw-vault-mcp)
- **Plugin para Claude Code (solo macOS):** instrucciones de [instalación desde el marketplace](#claude-code).
- **Código fuente (opcional):** [guía para compilar e instalar](./DEVELOPMENT.md)
- **Guía práctica MCP:** [instalar, configurar y conectar SSH, MySQL, Magento, WordPress y Joomla](./MCP_GUIDE.md)
- **Cambios:** [CHANGELOG.md](./CHANGELOG.md)
- **Sitio:** [vault.gdw.mx](https://vault.gdw.mx)
- **Guía de releases:** [RELEASING.md](./RELEASING.md)
- **Aviso de uso y seguridad:** [TERMS.md](./TERMS.md)

## Índice

- [Qué problema resuelve](#qué-problema-resuelve)
- [Características](#características)
- [Costo y donaciones](#costo-y-donaciones-pricing)
- [Requisitos](#requisitos)
- [Instalación, actualización y desinstalación](#instalación-actualización-y-desinstalación)
- [Instalación desde una release](#instalación-desde-una-release)
- [Compilar e instalar desde el código fuente](./DEVELOPMENT.md)
- [Extensión MCP para VS Code en Marketplace](https://marketplace.visualstudio.com/items?itemName=JosCruzChvez.gdw-vault-mcp)
- [Plugin para Claude Code](#claude-code)
- [Guía práctica MCP: instalación, configuración y ejemplos](./MCP_GUIDE.md)
- [Uso](#uso)
- [Integración MCP](#integración-mcp)
- [Aviso de uso y seguridad](#aviso-de-uso-y-seguridad)
- [Seguridad y datos](#seguridad-y-datos)
- [Importar conexiones](#importar-conexiones)
- [Ubicación de los datos](#dónde-se-guardan-los-datos)
- [Arquitectura y recuperación](#arquitectura-y-recuperación)
- [Comparativa con herramientas similares](#comparativa-con-herramientas-similares)
- [Limitaciones y siguientes pasos](#limitaciones-y-siguientes-pasos)
- [Historial de versiones](./CHANGELOG.md)

---

## Qué problema resuelve

Cuando trabajas con servidores, bases de datos y servicios web desde distintas
herramientas, necesitas reutilizar conexiones sin copiar passwords a archivos
de configuración o al código del proyecto. GDW Vault mantiene esas conexiones
en un almacén local y permite utilizarlas desde la interfaz, la terminal o un
cliente MCP.

La app aplica controles distintos según la operación: listar datos no equivale
a leer un secreto, y una consulta de lectura no equivale a una escritura
destructiva. Las acciones sensibles requieren confirmación y autenticación local
según el modo de cada conexión.

## Características

- **Almacenamiento local:** SQLite para grupos y metadatos; Llavero de macOS
  para passwords y tokens.
- **Interfaz nativa:** app de barra de estado, administración de conexiones y
  llaves SSH, y pruebas de acceso.
- **Conectividad:** SSH/SFTP/FTP, MySQL, PostgreSQL, sitios web y APIs.
- **Integración MCP:** herramientas para administrar conexiones, consultar
  bases de datos, ejecutar comandos SSH, hacer peticiones HTTP y entregar
  secretos a CLIs locales.
- **Controles por conexión:** modos Lectura, Info, Edición y Unsafe; confirmación
  y Touch ID/contraseña de sesión para operaciones protegidas.
- **Importación:** FileZilla `sites.xml`, OpenSSH config y WinSCP INI.
- **CLI:** listar, importar, eliminar o ejecutar un proceso local con un secreto
  inyectado sin ponerlo en los argumentos.

## Costo y donaciones (Pricing)

**GDW Vault es gratis y no tiene costo de descarga ni de uso.** Precio: **$0**.
Puedes instalarla y usar todas las funciones disponibles sin pago, suscripción
ni compras dentro de la aplicación. Las donaciones son voluntarias, no son
necesarias para usar GDW Vault y no desbloquean funciones.

**English:** GDW Vault is free of charge: **$0 to download, install, and use**.
No payment, subscription, or in-app purchase is required. Donations are
optional and do not unlock features.

## Requisitos

- macOS 13 (Ventura) o posterior.
- Acceso de red a los servidores a los que quieras conectarte.
- Touch ID es opcional: macOS puede pedir la contraseña de inicio de sesión
  como alternativa para autorizar operaciones sensibles.

```
┌─────────────────────────────────────────────────┐
│              GDW Vault (barra de estado)          │
│                                                  │
│  SQLite (vault.db)         Keychain de macOS    │
│  grupos y conexiones  →    passwords cifrados   │
│                                                  │
│  Touch ID para leer secretos                     │
│  Modo MCP: gdw-vault --mcp  →  VS Code/Copilot   │
│  Modo CLI:  gdw-vault list / import              │
└─────────────────────────────────────────────────┘
```

## Instalación, actualización y desinstalación

La aplicación está disponible ya compilada; no necesitas clonar ni compilar el
código para instalarla. Si quieres compilarla desde el código fuente, consulta
la [guía de desarrollo](./DEVELOPMENT.md).

### Instalación completa con Homebrew

```bash
brew install --cask josecruzchavez/gdw-vault/gdw-vault
```

En Homebrew 7, si la primera instalación se detiene porque el cask no es de
confianza, ejecútalo una vez y repite el comando de instalación:

```bash
brew trust --cask josecruzchavez/gdw-vault/gdw-vault
```

El cask instala la app en `/Applications`, registra el LaunchAgent para el
autoinicio y el servicio XPC, y enlaza el comando `gdw-vault` en el directorio
`bin` de Homebrew. Al desinstalarlo con `brew uninstall --cask gdw-vault`, se
retiran esos componentes, pero se conservan la base de datos y las credenciales
del Llavero.

### Instalación desde una release

Para la mayoría, la forma recomendada es el instalador `.pkg` de la release actual **v1.7.3**: descárgalo, ábrelo y sigue el asistente. Deja la app, el servicio local y el comando `gdw-vault` configurados sin pasos manuales.

- [Instalador `.pkg` (recomendado)](https://github.com/josecruzchavez/gdw-vault/releases/latest/download/GDW-Vault-1.7.3-universal.pkg): instala la app y configura el servicio y la CLI.
- [App `.dmg`](https://github.com/josecruzchavez/gdw-vault/releases/latest/download/GDW-Vault-1.7.3-universal.dmg): instalación manual; abre el disco y arrastra **GDW Vault.app** a **Aplicaciones**.
- [App `.zip`](https://github.com/josecruzchavez/gdw-vault/releases/latest/download/GDW-Vault-1.7.3-universal.zip): alternativa manual al DMG.
- [Checksums SHA-256](https://github.com/josecruzchavez/gdw-vault/releases/latest/download/SHA256SUMS.txt).

La app universal funciona en Macs Apple Silicon e Intel, y está firmada y
notarizada por Apple. No necesitas clonar el repositorio ni compilar el código.
Consulta [GitHub Releases](https://github.com/josecruzchavez/gdw-vault/releases/latest)
para ver versiones anteriores y sus notas.

El `.pkg` firmado y notarizado ofrece una instalación automatizada y es la
opción recomendada para la mayoría; el `.dmg` y el `.zip` solo instalan la app.
Si prefieres Homebrew, el Cask automatiza la misma configuración.

#### Configurar el CLI después de instalar el `.dmg` o `.zip`

Este paso solo es necesario si instalaste manualmente el `.dmg` o el `.zip`; el
`.pkg` y Homebrew ya dejan el CLI listo. La app debe estar en
`/Applications/GDW Vault.app`. Crea o actualiza el comando `gdw-vault` para que
ejecute el helper MCP auxiliar (`GDW Vault MCP`), no el ejecutable de la app
GUI: así los procesos de CLI/MCP no se registran en macOS como la app abierta y
abrir GDW Vault desde Aplicaciones siempre funciona.

```bash
APP="/Applications/GDW Vault.app"
CLI="/usr/local/bin/gdw-vault"
APP_EXECUTABLE="$APP/Contents/MacOS/GDW Vault"
MCP="$APP/Contents/Helpers/GDW Vault MCP.app/Contents/MacOS/GDW Vault MCP"
sudo mkdir -p /usr/local/bin
if [ -e "$CLI" ] || [ -L "$CLI" ]; then
  if [ -L "$CLI" ]; then
    TARGET="$(readlink "$CLI")"
    if [ "$TARGET" != "$APP_EXECUTABLE" ] && [ "$TARGET" != "$MCP" ]; then
      echo "$CLI apunta a otro destino; revísalo antes de cambiarlo." >&2
      exit 1
    fi
  elif ! grep -Fqx "exec \"$MCP\" \"\$@\"" "$CLI"; then
    echo "$CLI existe y no pertenece a esta app; revísalo antes de cambiarlo." >&2
    exit 1
  fi
  sudo rm -f "$CLI"
fi
printf '#!/bin/bash\nexec "%s" "$@"\n' "$MCP" | sudo tee "$CLI" >/dev/null
sudo chmod 755 "$CLI"
"$APP/Contents/Resources/InstallSupport/setup-launch-agent.sh" install
```

La actualización del comando requiere una cuenta de administrador; el helper
registra el inicio automático y el servicio XPC para CLI/MCP. Comprueba el
resultado con `which gdw-vault` y `gdw-vault version`. La configuración del
cliente MCP (por ejemplo, VS Code) sigue siendo aparte.

### Desinstalar

Para desinstalar una instalación compilada desde el código fuente, sigue la
[guía de desarrollo](./DEVELOPMENT.md#desinstalar-una-instalación-local).

Si instalaste con Homebrew, ejecuta `brew uninstall --cask gdw-vault`. Para una
instalación desde `.pkg`, ejecuta:

```bash
sudo "/Applications/GDW Vault.app/Contents/Resources/InstallSupport/uninstall-pkg.sh"
```

Detiene el proceso y el LaunchAgent, borra `/Applications/GDW Vault.app`
y el plist de autoinicio. **Conserva** base de datos y Keychain (por seguridad,
para no perder tus accesos por accidente). Para borrarlo todo manualmente:

```bash
rm -rf ~/Library/Application\ Support/GDWVault
# Secretos: Keychain Access → buscar "mx.gdw.vault" → borrar entradas
```

## Uso

### App de barra de estado (GUI)

```bash
open -a "GDW Vault"
```

- Candado verde en la barra de estado.
- Menú con tus grupos (📁) y conexiones por protocolo (🖥 sftp, 📂 ftp, 🌐 web).
- **Importar** → **Desde FileZilla…**, **Desde OpenSSH…** o **Desde WinSCP…**.
- **Administrar conexiones…** → ventana con tabla de todas las conexiones:
  buscador, doble clic para editar, y botones Nueva / Editar / Eliminar.
  Para actualizar las conexiones desde el chat, usa la herramienta MCP
  `refresh_connections`.
- **Grupos…** en la ventana de administración → crear, renombrar o eliminar
  grupos; al eliminar un grupo con conexiones, puedes moverlas a otro.
- El menú de estado incluye **Acerca de**, **Seguridad y uso**, **Buscar
  actualizaciones…**, el registro de diagnóstico y **Salir**.
- **Abrir registro de diagnóstico…** → abre
  `~/Library/Application Support/GDWVault/diagnostics.log`. Registra inicios y
  cierres de proceso, bloqueos del hilo principal y esperas/operaciones SQLite
  lentas; no incluye consultas SQL ni credenciales. Conserva también un archivo
  rotado (`diagnostics.log.1`) para limitar su tamaño.
- **Llaves de acceso…** → ventana para administrar llaves SSH: nombre, ruta
  de la llave pública y de la llave privada (con selector de archivos).
- **Nueva conexión…** (⌘N) → formulario para dar de alta accesos manualmente
  (grupo, nombre, host, puerto, protocolo, usuario, password y notas).
  **Contexto para IA** permite guardar alias, rutas e instrucciones propias
  para esa conexión; se comparte con los clientes MCP en búsquedas y detalles.
  No guardes passwords ni tokens en ese campo.
  Los campos extra dependen del protocolo: **mysql/postgres** piden
  «Base de datos» (obligatoria); **website/admin** piden «URL».
  En **ssh/sftp** puedes elegir autenticación por **Password** o por
  **Llave SSH** (elige una de las llaves guardadas) y usar **Probar acceso…**
  para validar la conexión real antes de guardar. La opción independiente
  **Túnel externo (indicativo)** marca conexiones cuyo acceso depende de
  WireGuard, Adobe Commerce u otro túnel administrado externamente. Es solo una
  etiqueta: GDW Vault no inicia ni detecta el túnel y la opción no sustituye ni
  cambia la autenticación SSH configurada. La opción independiente
  **Permitir lectura de archivos sensibles** viene desactivada y también puede
  cambiarse desde el detalle de la conexión, sin abrir la edición; si se activa,
  cada llamada que mencione un nombre protegido requiere `confirm=true` y Touch
  ID, sin depender del modo de escritura.
  En **website/api** el campo «Auth HTTP» elige cómo se envía el token
  (sin auth, Basic, token en cabecera, cabecera personalizada o query param);
  «Password / token» guarda el secreto en el Keychain.
- Clic en una conexión → detalles → con password aparece **"Copiar password"**
  (pide Touch ID); con llave SSH, **"Copiar comando de conexión"** incluye
  `-i`. También están **"Editar…"** y **"Eliminar…"** (con confirmación; borra
  el secreto del Keychain si existe).
- **Importar** para seleccionar una fuente: FileZilla (`sites.xml`), OpenSSH o
  WinSCP (INI).

### Sincronización entre dispositivos

La sincronización con iCloud está **desactivada temporalmente**. GDW Vault usa
únicamente la base SQLite local y el Keychain de esta Mac; no importa ni exporta
el snapshot de iCloud. Si ya existe un snapshot en iCloud Drive, permanece allí
sin cambios. La sincronización fiable entre Macs queda pendiente de diseño e
implementación.

### CLI (mismo binario)

```bash
gdw-vault list                        # listar conexiones (sin secretos)
gdw-vault import ~/Downloads/sites.xml  # importar FileZilla
gdw-vault delete 14                   # eliminar conexión por id (y su secreto)
gdw-vault exec "Nombre" -- <comando>  # ejecutar con el secreto inyectado
```

`gdw-vault list` muestra una sugerencia para ejecutar **MCP: Reload Servers**
si necesitas que GDW Vault aparezca o se actualice en Copilot. Si no puede
consultar el servicio local, informa el error y muestra la misma sugerencia.

## Integración MCP

Consulta la [guía práctica de MCP](./MCP_GUIDE.md) para ver los pasos de
instalación y configuración, y ejemplos de SSH, MySQL, Magento, WordPress y
Joomla.

### Claude Code

Instala GDW Vault mediante el `.pkg` o Homebrew para configurar la app, el
servicio local y el comando `gdw-vault` que utiliza el plugin. Después, en una
terminal, agrega el marketplace de este repositorio e instala el plugin:

```bash
claude plugin marketplace add josecruzchavez/gdw-vault
claude plugin install gdw-vault@gdw-vault
```

Inicia una sesión nueva de Claude Code. Para comprobar la instalación, ejecuta
`claude mcp list` y confirma que aparece `gdw-vault`. El plugin requiere macOS y
una instalación activa de GDW Vault; la bóveda y sus credenciales permanecen
en esta Mac. Si instalaste la app desde `.dmg` o `.zip`, sigue primero los pasos
de [configuración del CLI](#configurar-el-cli-después-de-instalar-el-dmg-o-zip).

Para actualizar el plugin cuando se publique una nueva versión:

```bash
claude plugin marketplace update gdw-vault
claude plugin update gdw-vault@gdw-vault
```

Para quitarlo:

```bash
claude plugin uninstall gdw-vault@gdw-vault
```

### Configurar VS Code / Copilot

Para usar GDW Vault desde GitHub Copilot en todos tus workspaces, instala la
[extensión GDW Vault MCP desde Visual Studio Marketplace](https://marketplace.visualstudio.com/items?itemName=JosCruzChvez.gdw-vault-mcp)
o búscala en VS Code como **GDW Vault MCP**. Es una extensión para macOS:
requiere tener instalada la aplicación GDW Vault en esa plataforma. Registra
GDW Vault en la configuración global de Copilot y conserva los servidores que
ya tengas.

La configuración manual por workspace sigue disponible en `.vscode/mcp.json`:

```json
{
  "servers": {
    "gdw-vault": {
      "type": "stdio",
      "command": "/Applications/GDW Vault.app/Contents/Helpers/GDW Vault MCP.app/Contents/MacOS/GDW Vault MCP",
      "args": ["--mcp"]
    }
  }
}
```

La configuración manual por workspace se mantiene por compatibilidad. La app
de barra debe estar instalada y activa. Recarga con **MCP: Reload Servers**.
Cada cliente inicia su proceso MCP por stdio; las consultas y mutaciones de
SQLite se envían por XPC al servicio local de la app. No apuntes los clientes
directamente al archivo de la base de datos.

Herramientas disponibles:

| Tool | Touch ID |
|---|---|
| `vault_help` | No (muestra en el chat las capacidades de GDW Vault y sus límites de seguridad) |
| `list_groups` | No |
| `search_connections` | No (búsqueda aproximada por nombre, grupo, protocolo, host, usuario y detalles) |
| `list_connections` | No (consulta la lista actual en cada llamada) |
| `refresh_connections` | No (vuelve a consultar la base de datos y devuelve la lista actualizada) |
| `get_connection` | No (host/usuario/puerto, sin secreto) |
| `get_connection_password` | **Sí** — pide huella antes de entregar |
| `create_connection` | No (requiere group_name, name, protocol) |
| `update_connection` | No (campos omitidos se conservan) |
| `delete_connection` | **Sí** — pide huella antes de borrar |
| `list_keys` | No (llaves SSH: nombre y rutas, sin contenido) |
| `start_permissive_session` | **Sí** — 15 min por defecto; `duration_minutes` permite de 1 a 60 min |
| `db_query` | Lectura: ventana de gracia 15 min · INSERT/UPDATE: Touch ID fresco o sesión permisible · destructivas: **siempre fresco** |
| `ssh_exec` | Allowlist de lectura/cambios conocidos · cambios moderados: Touch ID fresco o sesión permisible · ejecución nativa: **siempre fresco** |
| `ssh_native_exec` | **Unsafe + huella fresca** |
| `run_with_secret` | Proceso local con secreto · nativo: Unsafe + huella fresca |
| `http_request` | Ídem — HTTP con sesión y autenticación de la conexión |

**Aviso de privacidad:** `get_connection_password` devuelve intencionalmente el
password en la respuesta MCP tras Touch ID, si el usuario elige «Proceder
(mostrar en el chat)». Asimismo, `get_connection_command(include_password=true)`
muestra un aviso con opciones para copiar, proceder o cancelar; solo «Proceder»
incluye el password en el comando MCP para MySQL/Postgres. Al elegir copiar, el
comando se devuelve sin password y el secreto va al portapapeles. La opción de
proceder puede exponerlo al cliente MCP/modelo; no la elijas si necesitas que el
secreto permanezca fuera del chat.

Campos por protocolo en create/update:

| Protocolo | Campos extra |
|---|---|
| `ssh`, `sftp`, `ftp`, `ftpes`, `ftps` | solo base (host, port, username, password) |
| `mysql`, `postgres` | `database` (opcional, se puede pedir después) |
| `website` | `url` (opcional) |
| `api` | `url`, `auth_type` (`none`/`basic`/`bearer`/`header`/`query`), `header_name`, `query_param` |

Autenticación por llave en ssh/sftp: pasa `auth: "key"` y `key_name`
(nombre de una llave de `list_keys`); `auth: "password"` (default) la quita.

## Seguridad y datos

### Aviso de uso y seguridad

Al iniciar la interfaz de la app, GDW Vault muestra el aviso y requiere
aceptación explícita. El servidor MCP no muestra este aviso al arrancar; sigue
disponible en el menú de la barra de estado como **Seguridad y uso…**. La
aceptación de la interfaz se guarda en las preferencias locales para esta
versión del aviso.

Los clientes MCP pueden invocar herramientas y transmitir al chat/modelo los
datos que estas devuelvan. Algunas acciones permiten entregar secretos
explícitamente. Usa solo conexiones autorizadas, revisa las solicitudes y
protege los secretos y los sistemas remotos.

La aceptación informa al usuario de los riesgos; **no garantiza por sí sola
eximir al desarrollador de responsabilidad ni reemplaza asesoría legal**. Lee
[TERMS.md](./TERMS.md) y consulta asesoría legal antes de distribuir la
aplicación o establecer términos vinculantes en cualquier jurisdicción.

SQLite guarda metadatos de conexión y no usa cifrado a nivel de aplicación.
macOS limita el acceso a los archivos mediante los permisos de la cuenta; otros
procesos ejecutados por el mismo usuario pueden acceder a esos metadatos. Los
passwords y tokens se guardan por separado en el Llavero de macOS.

### Sesión permisible de edición

`start_permissive_session` requiere una activación manual con Touch ID y vincula
una autorización de 15 minutos por defecto (máximo una hora) a una o ambas
conexiones: pasa `ssh_name`, `database_name` o los dos. El parámetro opcional
`duration_minutes` acepta de 1 a 60 minutos. Cada permiso (`ssh_edit` y
`database_edit`) queda asociado a su conexión. Se aplica a escrituras moderadas en modo **edición** o
**unsafe**: comandos SSH conocidos de cambio y SQL `INSERT`/`UPDATE`. Cada
operación todavía requiere `confirm=true`. Las operaciones destructivas,
ejecución nativa, lectura de secretos y otros protocolos siguen pidiendo
Touch ID fresco o permanecen bloqueados por su política. Las respuestas MCP
indican expresamente cuándo se omitió la huella y cuándo venció la sesión; el
aviso de vencimiento aparece al solicitar la siguiente operación protegida.

La autorización existe únicamente en el proceso MCP que la inició: no se
guarda en disco y debe crearse otra vez cuando ese cliente MCP se reinicia.

### Archivos de configuración protegidos por SSH

Las conexiones SSH/SFTP bloquean por defecto comandos que mencionen estos
nombres (sin distinguir mayúsculas/minúsculas; se admiten sufijos de backup).
Si se habilita el permiso por conexión, cada llamada sensible aún requiere
`confirm=true`; Touch ID se solicita al primer acceso y se reutiliza durante
15 minutos para lecturas de esa conexión. Las escrituras siguen requiriendo
Touch ID fresco.

- Globales: `.env` y variantes `.env.*`.
- WordPress/Magento: `wp-config.php`, `env.php`, `local.xml`.
- Joomla/Drupal: `configuration.php`, `settings.php`.
- PrestaShop/Symfony: `parameters.php`, `parameters.yml`, `app_local.php`,
  `credentials.yml.enc`, `decrypt.private.php`.
- TYPO3/Laravel: `LocalConfiguration.php`, `bootstrap/cache/config.php`.
- CodeIgniter: `Database.php`.
- Rails/Spring/ASP.NET: `master.key`, `application*.properties`,
  `application*.yml`/`application*.yaml`, `appsettings*.json`.
- Ghost: `config.production.json`, `config.staging.json` y
  `config.development.json`.
- Llaves privadas SSH: `id_rsa`, `id_ecdsa`, `id_ed25519`, `id_dsa`,
  `ssh_host_*_key` y archivos `.pem`, `.key`, `.p12`, `.pfx` o `.ppk`.

El contenido de llaves privadas se bloquea siempre y no se devuelve al chat,
incluso si está habilitada la lectura de otros archivos sensibles.

Los programas no reconocidos, intérpretes, comandos compuestos y ejecuciones de
frameworks se clasifican genéricamente como **ejecución nativa**; no hace falta
una regla por CMS. `ssh_native_exec` solo funciona en modo `unsafe` y pide Touch
ID fresco directamente, sin un diálogo adicional. El motivo de Touch ID indica
que el proceso conserva los permisos de la cuenta SSH; la autenticación **no es
un sandbox**. `ssh_exec` también eleva comandos no reconocidos o compuestos a
ejecución nativa, para evitar eludir la regla mediante un intérprete dentro de
una cadena.

Para permitir una excepción a la detección de referencias directas, edita la
conexión en la app de barra y activa **Permitir lectura de archivos sensibles**.
Cada referencia detectada requiere `confirm=true` y Touch ID. No se bloquea el
nombre genérico `config.php`, porque aparece en muchas aplicaciones sin contener
necesariamente credenciales.

Este filtro por nombre es una defensa adicional y no sustituye los permisos del
servidor. Solo reconoce referencias explícitas: un framework puede cargar
indirectamente su configuración al arrancar, y el filtro no lo detectará. Para
restringir realmente lo que un programa nativo puede leer o modificar, usa una
cuenta SSH y una cuenta de base de datos con permisos mínimos o un entorno aislado.

### Entrega de secretos a CLIs (`run_with_secret`)

`run_with_secret` entrega el secreto a un proceso local (variable de entorno o
stdin). En llamadas MCP, stdout y stderr se descartan y solo se devuelve el
código de salida, porque una redacción literal no puede detectar todas las
transformaciones posibles del secreto. La CLI local `gdw-vault exec` sí muestra
la salida en la terminal del operador.

```
run_with_secret(name="Producción", command="pg_dump -h $PGHOST -U app mi_db")
run_with_secret(name="API Stripe",  command="curl -s -H 'X-Key: '$GDW_SECRET ...")
```

- `env_var` (default `GDW_SECRET`) elige el nombre de la variable; `stdin=true`
  lo inyecta por entrada estándar (para clientes que lo piden así).
- El valor **no** viaja en los argumentos ni stdout/stderr del proceso MCP se
  incorporan a la respuesta.
- Si la conexión usa llave SSH, se inyecta la **ruta** de la llave privada.
- Aplica la misma política de modos que `ssh_exec` (lectura → solo comandos de
  lectura; `info` bloquea y muestra el comando de consola; `edición`/`unsafe`
  piden `confirm=true` + huella fresca).
- Equivalente para que lo ejecutes tú: `gdw-vault exec "Nombre" -- <comando>`.

### HTTP/API genérico (`http_request`)

Conexiones `website` y `api` tienen URL y autenticación guardadas; el cliente
mantiene un **cookie jar en memoria** por conexión (vive lo que vive el
servidor MCP, nunca se escribe a disco).

```
http_request(name="Panel", path="/api/v1/health")
http_request(name="Panel", method="POST", path="/api/v1/items",
             body_json={"nombre": "x"}, confirm=true)
```

- `auth_type`: `none`, `basic` (usuario + password), `bearer`, `header`
  (`header_name`) o `query` (`query_param`).
- `path` es relativa a la URL de la conexión; `url` acepta una URL absoluta
  del mismo origen. Las peticiones con credenciales requieren HTTPS y las
  redirecciones a otros orígenes no se siguen.
- `follow_redirects`, `query`, `headers`, `clear_cookies` y `timeout` opcionales.
- Política por modo: `lectura` solo GET/HEAD/OPTIONS; `info` bloquea escritura
  y muestra el `curl` equivalente; `edición` permite POST/PUT/PATCH con
  `confirm=true`; `unsafe` permite todo; `DELETE` solo en `unsafe`.
- La respuesta trae `status`, cabeceras relevantes, cuerpo recortado a 20 KB y
  el número de cookies de sesión. Se omiten query, fragmento y userinfo de las
  URL devueltas; el token y su forma base64 se redactan en el cuerpo.
- Las cookies viven **en memoria** del servidor MCP: al reiniciar VS Code la
  sesión se pierde (vuelve a autenticarte con la primera petición).

Limitación conocida: el HTTP sale directo desde esta Mac; para un panel que
solo responde dentro de una red privada usa `db_query`/`ssh_exec` con `curl`
remoto, o expón el servicio por un túnel propio.

### Modos de seguridad por conexión

Cada conexión mysql/postgres/ssh/sftp tiene un campo **«Modo»** en el
formulario que gobierna qué puede ejecutar el MCP (`db_query`, `ssh_exec` y
`ssh_native_exec`):

Aplica a SQL (`db_query`), SSH (`ssh_exec`), CLIs locales (`run_with_secret`) y
HTTP (`http_request`; lo destructivo es `DELETE`).

| Modo | Lectura | Escritura moderada¹ | Destructiva² | Nativa/arbitraria |
|---|---|---|---|---|
| **Lectura** (default) | ✅ allowlist acotada | 🔒 bloqueado | 🔒 bloqueado | 🔒 bloqueada |
| **Info** | ✅ allowlist acotada | 🔒 + comando para consola | 🔒 + comando para consola | 🔒 bloqueada |
| **Edición** | ✅ allowlist acotada | ✅ `confirm=true` + huella fresca | 🔒 + comando para consola | 🔒 bloqueada |
| **Unsafe** | ✅ allowlist acotada | ✅ `confirm=true` + huella fresca | ✅ `confirm=true` + huella fresca | ✅ huella fresca directa |

¹ SQL: `INSERT`, `UPDATE` · SSH: cambios conocidos como `mkdir`, `cp`, `touch`
² SQL: `DELETE`, `DROP`, `TRUNCATE`, `ALTER` · SSH: `rm`, `dd`, `chmod/chown`, `kill`, `systemctl`, `apt`… Los comandos desconocidos o compuestos se elevan a ejecución nativa.

Otras protecciones incluidas:

- **Túnel automático**: si la BD es local y hay ssh/sftp en el mismo grupo,
  `db_query` abre el túnel solo; sin ssh en el grupo, conecta directo.
- **Matching difuso**: los nombres de conexión aceptan typos
  (`loclahost` → `Localhost`).
- **Ventana de gracia**: un Touch ID exitoso autoriza 15 minutos de
  lecturas; cada respuesta trae el campo `auth` con la auditoría
  (`"Touch ID pedido 1 vez, 3 llamadas reutilizaron la autorización"`).
- Macs sin Touch ID piden el password de sesión; sin ninguna
  autenticación configurada, la operación se rechaza.

> **Ejecución compuesta por SSH**: encadenar pasos con `&&` se considera
> ejecución nativa. Solo se ejecuta mediante `ssh_native_exec` en modo `unsafe`
> y pide Touch ID fresco:
>
> ```
> mkdir -p /tmp/inv && echo inicio > /tmp/inv/log.txt && \
> grep ERROR /var/log/app.log >> /tmp/inv/log.txt && cat /tmp/inv/log.txt
> ```
>
> En modo Unsafe la cadena completa se ejecuta como código nativo; revisa cada
> paso antes de autenticar. Touch ID autoriza la operación, pero no inspecciona
> ni separa internamente sus pasos.

## Importar conexiones

El menú **Importar** admite estos formatos:

- **FileZilla**: importa `sites.xml`; carpetas anidadas se convierten en grupos.
  Los passwords del XML se guardan en el Keychain local.
- **OpenSSH**: importa bloques explícitos `Host` desde un archivo de
  configuración (por ejemplo `~/.ssh/config`), incluidos alias, `HostName`,
  `User`, `Port` e `IdentityFile`. Los bloques comodín, `Match` e `Include` no
  se procesan. La ruta de `IdentityFile` se registra como llave; el contenido
  de la llave privada no se copia al vault.
- **WinSCP**: importa el archivo INI generado o exportado desde la configuración
  de WinSCP. Admite sesiones
  SFTP, SCP y FTP/FTPS. Los passwords cifrados de WinSCP se omiten; las rutas de
  llaves se guardan como referencias locales, y las llaves `.ppk` pueden
  requerir conversión a formato OpenSSH antes de usarse.

Las sesiones sin host o con protocolo no compatible se omiten. Reimportar una
sesión actualiza la conexión existente del mismo grupo sin duplicarla.

## Dónde se guardan los datos

| Dato | Ubicación |
|---|---|
| App instalada | `/Applications/GDW Vault.app` |
| Base de datos | `~/Library/Application Support/GDWVault/vault.db` |
| Secretos | Keychain de sesión, servicio `mx.gdw.vault` |
| Autoinicio | `~/Library/LaunchAgents/mx.gdw.vault.plist` |
| CLI/MCP wrapper | `gdw-vault/gdw-vault` |

## Arquitectura y recuperación

Cada cliente MCP conserva un proceso y un canal stdio independientes, pero no
abre SQLite por su cuenta: las consultas se envían por XPC al servicio
registrado en la sesión del usuario, alojado por la app de barra. El servicio
serializa el acceso a la conexión SQLite; SQLite usa WAL, espera hasta 5
segundos ante un bloqueo y registra errores de consulta. Esto evita que las
instancias de distintos chats compitan directamente por la base.

La app de barra usa un bloqueo de instancia y el LaunchAgent la vuelve a
iniciar tras una salida anormal. Un vigilante detecta si el hilo principal no
responde durante 45 segundos y sale para que LaunchAgent recupere la app. Una
salida normal desde el menú **Salir** no la reinicia. Al instalar o actualizar
con el `.pkg` o Homebrew, se registra el servicio XPC en el LaunchAgent. Para
instalaciones compiladas localmente, consulta la
[guía de desarrollo](./DEVELOPMENT.md). Los errores XPC y SQL se registran en
Console como `GDW Vault`; si la app sigue congelándose, esos registros y el
informe de fallo de macOS ayudarán a identificar la causa concreta.

Las eliminaciones de conexiones y llaves agrupan sus cambios relacionados en
una transacción SQLite, para no dejar tombstones o referencias a medias si una
operación falla.

## Comparativa con herramientas similares

GDW Vault reúne en una aplicación local para macOS la gestión de conexiones y
herramientas MCP para trabajar con SSH/SFTP, bases de datos y servicios HTTP.
Los productos de esta tabla resuelven necesidades relacionadas, pero tienen
enfoques distintos; no son equivalentes directos ni necesariamente excluyentes.

| Producto | Enfoque | Diferencia de enfoque frente a GDW Vault |
|---|---|---|
| [Termius Vault](https://www.termius.com/vault) | Bóvedas cifradas para datos de conexión y opciones para compartirlas con equipos. | Se centra en administrar y usar conexiones SSH; GDW Vault también ofrece herramientas MCP para SSH, SQL y HTTP desde una app local de macOS. |
| [Secretive](https://github.com/maxgoedjen/secretive) | Gestión de llaves SSH con Secure Enclave y autorización local. | Está especializado en llaves SSH. GDW Vault administra conexiones de varios tipos y puede referenciar una llave existente por su ruta; no afirma protegerla con Secure Enclave. |
| [1Password SSH Agent](https://developer.1password.com/docs/ssh/) | Proporciona llaves SSH guardadas en 1Password a clientes SSH. | Complementa el cliente SSH; GDW Vault integra conexiones y herramientas MCP para distintas operaciones, además de SSH. |
| [Infisical MCP Server](https://github.com/Infisical/infisical-mcp-server) | Expone capacidades de una plataforma de secretos a agentes MCP, con restricciones y enmascaramiento configurables. | Es una plataforma de gestión de secretos; GDW Vault está pensado como una app personal de macOS para gestionar conexiones y acceder a servicios. |
| [StrongDM MCP Gateway](https://docs.strongdm.com/ai/mcp-gateway) | Proxy para servidores MCP con políticas y auditoría centralizadas. | Está orientado al control de acceso de organizaciones e infraestructura; GDW Vault prioriza el uso local desde una Mac. |
| [Teleport Session Recording](https://goteleport.com/docs/reference/architecture/session-recording/) | Control y grabación de sesiones SSH y de bases de datos para auditoría. | Se enfoca en el acceso y la auditoría del lado de la infraestructura; no en una bóveda personal de macOS con herramientas MCP. |

El enfoque de GDW Vault es local-first: los metadatos se guardan en SQLite y
los secretos en el Llavero de macOS; la sincronización entre dispositivos está
desactivada. Incluye autorización local y modos de operación por conexión.
Esto describe su diseño, no una afirmación de superioridad o una auditoría de
seguridad comparativa.

La integración MCP tampoco significa que todos los secretos sean invisibles
para el modelo de IA: algunas herramientas pueden devolver explícitamente un
secreto al cliente. Si se usa un modelo remoto, revisa qué datos devuelve cada
herramienta y las políticas del proveedor. El filtro de nombres de archivos
sensible en comandos SSH es heurístico y no sustituye los permisos del servidor.

Consulta el [panorama competitivo detallado](./competitive-landscape.md) para
el alcance, las fuentes y las limitaciones de esta comparación. Las funciones
y condiciones de los productos pueden cambiar; verifica la documentación de
cada proveedor antes de tomar decisiones.

## Limitaciones y siguientes pasos

- Diseñar e implementar sincronización entre Macs (evaluar CloudKit/CKSyncEngine).
  Hasta entonces, la sincronización con iCloud permanece desactivada y los datos
  locales siguen funcionando de forma independiente.
- Instalador remoto mediante `curl` y publicación en Homebrew, con artefactos
  verificables y un flujo de actualización.
- Administración de grupos (renombrar/eliminar) desde la GUI.
- Export/backup cifrado.

## Términos de búsqueda / Search terms

GDW Vault es un **gestor de conexiones para macOS** y una **bóveda local de
credenciales** para SSH/SFTP, MySQL, PostgreSQL y APIs. Incluye un **servidor
MCP para VS Code y GitHub Copilot** y la extensión **GDW Vault MCP** en Visual
Studio Marketplace, exclusiva para macOS. También importa conexiones de
FileZilla, OpenSSH y WinSCP.

**Búsquedas relacionadas:** gestor de conexiones macOS, administrador SSH
para Mac, bóveda local de credenciales, servidor MCP macOS, MCP para VS Code,
MCP para MySQL y PostgreSQL, importar conexiones FileZilla/OpenSSH/WinSCP.

**Related search terms:** macOS connection manager, SSH/SFTP manager, local
secrets vault, MCP server for VS Code and GitHub Copilot, MySQL/PostgreSQL MCP
server, FileZilla/OpenSSH/WinSCP connection importer.
