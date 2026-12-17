# Historial de cambios

## 1.7.3 — 2026-12-16

- Corrige la apertura del menú al abrir una segunda instancia de la app: el
  menú se presenta con `NSMenu.popUp` anclado al icono fuera del callback de la
  notificación distribuida, se agrupan solicitudes duplicadas y se atiende el
  evento `reopen` de macOS. Evita que el hilo principal quede bloqueado en el
  tracking del botón y deje de responder.
- El watchdog del hilo principal se pausa mientras el menú está abierto y
  reinicia su heartbeat al cerrarlo, para no terminar el proceso por dejar un
  menú desplegado.
- Touch ID evalúa `deviceOwnerAuthentication`, de modo que la contraseña del
  equipo funciona como alternativa cuando no se usa biometría o se rechaza la
  solicitud de huella.
- Amplía el registro de diagnóstico: marcas con milisegundos, escritura segura
  entre procesos (`O_APPEND`), eventos de arranque y bloqueo de instancia con
  PID, activación y estado del menú, llamadas a herramientas MCP y evaluación
  de Touch ID.
- Separa la identidad del CLI/MCP de la app GUI: `/usr/local/bin/gdw-vault`
  ejecuta el helper `GDW Vault MCP` auxiliar y nunca el ejecutable principal,
  por lo que abrir GDW Vault desde Aplicaciones o Finder siempre inicia la
  interfaz aunque haya procesos MCP activos. `install.sh`, `preinstall`,
  `postinstall`, `uninstall-pkg.sh` y la guía del CLI migran instalaciones
  anteriores y conservan archivos ajenos; la extensión de VS Code y el cask de
  Homebrew también apuntan al helper.
- Al abrir manualmente la app desde Finder o Aplicaciones se muestra el menú de
  inmediato, aunque la instancia sea la primera; el arranque automático del
  LaunchAgent no abre el menú.

## 1.7.2 — 2026-12-04

- Añade la herramienta MCP `vault_help`, que responde en el chat qué puede
  hacerse con GDW Vault y explica sus límites de seguridad. La ayuda está
  incluida en el servidor empaquetado y no depende del README del repositorio.
- Separa el servidor MCP de la app gráfica en un bundle auxiliar con identidad
  propia. Si se abre otra instancia gráfica, solicita mostrar el icono de la
  instancia existente en la barra de menús, sin confundirla con el proceso MCP.
- Añade `start_permissive_session`: tras Touch ID, permite durante 15 minutos
  por defecto (configurable de 1 a 60) escrituras moderadas en las conexiones
  SSH y/o de base de datos seleccionadas. Cada operación aún requiere
  `confirm=true`; acciones destructivas, ejecución nativa y lectura de secretos
  siguen requiriendo Touch ID fresco. La respuesta MCP deja constancia cuando
  se omite Touch ID y cuando la sesión vence; la sesión vive solo en ese proceso
  MCP.
- Añade administración de grupos: crear, renombrar y eliminar grupos; al
  eliminar uno con conexiones, permite moverlas a otro grupo.
- Reordena el menú de la barra de estado: **Importar** queda debajo de
  **Administrar conexiones…** y las opciones finales quedan como Acerca de,
  Seguridad y uso, Buscar actualizaciones, diagnóstico y Salir. Quita la opción
  de reiniciar y la actualización manual de la interfaz; `refresh_connections`
  sigue disponible mediante MCP.
- Añade importación desde OpenSSH y archivos INI de WinSCP junto con FileZilla.
  Las claves privadas no se copian al vault y las contraseñas cifradas de
  WinSCP no se importan; OpenSSH procesa bloques `Host` explícitos, sin
  `Match`, `Include` ni patrones comodín.

## 1.7.1 — 2026-12-03

- Añade comprobación de versiones de GitHub Releases al iniciar y como máximo
  cada 72 horas, con aviso discreto en el menú y búsqueda manual. No descarga
  ni instala actualizaciones automáticamente.

## 1.7.0 — 2026-12-03

- Añade contexto por conexión para que los clientes MCP reciban instrucciones,
  alias y rutas operativas del usuario; la búsqueda también consulta ese contexto.
- Añade la herramienta MCP `search_connections` para encontrar conexiones por
  palabras relacionadas y aproximadas en sus metadatos, devolviendo candidatos
  ordenados para resolver nombres imprecisos.
- Añade la herramienta MCP `refresh_connections` para volver a consultar la
  lista actual de conexiones y devolver su cantidad, con filtros opcionales.
- Añade recuperación y diagnóstico: el menú permite actualizar las conexiones,
  reiniciar GDW Vault y abrir el registro; se registran cierres inesperados y
  bloqueos del hilo principal, con rotación del log y recuperación mediante el
  LaunchAgent.
- Si el servicio local no puede entregar la lista de conexiones, MCP y CLI
  muestran un error explícito y sugieren abrir GDW Vault y ejecutar
  **MCP: Reload Servers** en VS Code, en lugar de presentar una lista vacía.
- Añade la opción informativa **Túnel externo** al administrar una conexión y
  la muestra en la lista. No inicia ni detecta VPN o túneles.
- El editor de conexiones admite copiar y pegar en sus campos de texto; el
  campo de contraseña permite pegar, pero mantiene bloqueada la copia del
  contenido por seguridad.
- El servidor MCP ejecuta hasta dos herramientas en paralelo sin bloquear la
  atención de mensajes; mantiene seguras las respuestas JSON-RPC y el estado de
  autorización, coordina Touch ID síncrono y serializa las peticiones HTTP que
  usan la misma conexión. SQLite conserva su cola serial.
- Añade pruebas MCP para verificar que `ping` responde durante peticiones HTTP
  simultáneas y que ambas respuestas se correlacionan correctamente.

## 1.6.2 — 2026-10-31

- Corrige los permisos ejecutables de los scripts del instalador `.pkg` y
  valida esos permisos en el workflow antes de construir el paquete.

## 1.6.1 — 2026-10-31

- La instalación con Homebrew registra el LaunchAgent/XPC y enlaza el comando
  `gdw-vault`; al desinstalar conserva la base de datos y el Llavero.
- El release incluye un `.pkg` universal firmado con Developer ID Installer y
  notarizado, con alta del LaunchAgent y un desinstalador que conserva los datos.
- Se recomienda el `.pkg` para la instalación completa; la guía explica cómo
  habilitar manualmente el CLI/XPC al elegir el `.dmg` o `.zip`.

## 1.6.0 — 2026-10-31

- **SSH y procesos con secretos**: intérpretes, programas no reconocidos y
  comandos compuestos se clasifican como ejecución nativa, no como lectura. Se
  añade `ssh_native_exec`, restringido a modo `unsafe`, con Touch ID fresco. No
  se interpone un diálogo extra; el motivo de Touch ID informa del alcance. La
  autenticación no es un sandbox: el proceso conserva los permisos de su cuenta.
- El proceso MCP ya no muestra el aviso de uso al arrancar; el aviso sigue
  disponible desde la interfaz de la app.
- La política genérica de ejecución nativa también se aplica a `run_with_secret`;
  no requiere enumerar CMS o frameworks.

## 1.5.0 — 2026-10-19

- **`run_with_secret`**: entrega el secreto de una conexión a un CLI local por
  variable de entorno o stdin, sin exponerlo al chat (redacta el valor y su
  forma base64 en la salida). Misma política de modos y Touch ID que
  `ssh_exec`. Llave SSH → inyecta la ruta de la llave privada.
- **CLI `gdw-vault exec "Nombre" -- <comando>`**: el mismo broker para el
  operador humano (es el comando que sugiere el modo `info`/`lectura`).
- **`http_request`**: cliente HTTP genérico con cookie jar en memoria para
  conexiones `website` y `api`: `basic`, `bearer`, `header` y `query`, redirects
  opcionales, `DELETE` restringido a modo `unsafe`, cuerpo recortado a 20 KB.
- Nuevo protocolo **`api`** (URL + `auth_type`) y campos «Auth HTTP» /
  «Header/param» en el formulario; los modos ahora también gobiernan HTTP.
- `create_connection`/`update_connection` aceptan `auth_type`, `header_name` y
  `query_param`.

## 1.4.4 — 2026-10-06

- Formulario: Protocolo ahora va antes que Nombre (Grupo → Protocolo → Nombre
  → campos del tipo → Host/Puerto/Usuario/Password → Autenticación/Llave → Notas).

## 1.4.3 — 2026-10-06

- Formulario de conexión reordenado: Grupo, Nombre, Protocolo y después los
  campos específicos del tipo (URL para website/admin, Base de datos para
  mysql/postgres), seguidos de Host, Puerto, Usuario, Password,
  Autenticación/Llave (ssh/sftp) y Notas.

## 1.4.2 — 2026-10-06

- Corregido segundo crash (SIGSEGV en `ConnectionManager.show()`): abrir
  ventanas dentro del callstack de cierre del menú de la barra de estado
  corrompía el estado de animación de AppKit. La apertura de las ventanas de
  administración se difirió al siguiente ciclo del run loop
  (`DispatchQueue.main.async`).
- El botón «Cerrar» de ambas ventanas usa `orderOut` (sin animación de cierre),
  evitando la ruta de `_NSWindowTransformAnimation`.

## 1.4.1 — 2026-10-06

- Corregido crash (SIGSEGV) al cerrar las ventanas de «Administrar conexiones»
  y «Llaves de acceso»: la ventana se liberaba en `windowWillClose` mientras la
  animación de cierre seguía activa. Ahora se conserva en caché y reabrir es
  instantáneo.

## 1.4.0 — 2026-10-06

- **Llaves de acceso SSH**: ventana «Llaves de acceso…» con CRUD completo
  (nombre, rutas de llave pública y privada con selector de archivos, notas).
- **Autenticación por llave en conexiones ssh/sftp**: el formulario permite
  elegir entre Password y Llave SSH y seleccionar una llave guardada; se
  almacena en `key_id` (nueva columna con FK a `keys`).
- **Probar acceso…**: valida la conexión real por llave (`ssh -i … BatchMode`)
  o password (vía `/usr/bin/expect`, usando una variable de entorno y no los
  argumentos). Si el password está vacío al editar, usa el guardado con Touch ID.
- MCP: herramienta `list_keys`; `create_connection`/`update_connection`
  aceptan `auth` (`password`/`key`) y `key_name`.
- La ventana de conexiones muestra el tipo de autenticación.

## 1.3.0 — 2026-10-06

- **Ventana «Administrar conexiones…»**: tabla de conexiones con grupo,
  nombre, protocolo, host y usuario; buscador en vivo, doble clic para editar,
  y botones Nueva / Editar / Eliminar con confirmación.
- Reutiliza el formulario y el store del CRUD 1.2.0; la ventana se recarga tras
  cada alta, baja o cambio.

## 1.2.0 — 2026-10-06

- **CRUD completo de conexiones** (GUI + CLI + MCP):
  - Create: formulario «Nueva conexión…» y herramienta MCP `create_connection`.
  - Read: menú/detalles, CLI `list` y herramientas `list_connections` /
    `get_connection`.
  - Update: botón «Editar…» y herramienta MCP `update_connection` (campos
    omitidos se conservan).
  - Delete: botón «Eliminar…» con confirmación, CLI `delete <id>` y herramienta
    MCP `delete_connection` (pide Touch ID y borra el secreto del Keychain).
- **Campos específicos por protocolo** en una columna `details` (JSON con
  migración automática): mysql/postgres → `database`; website/admin → `url`.
- Formulario dinámico que muestra u oculta campos según el protocolo elegido.
- MCP termina limpiamente al cerrar stdin (EOF).

## 1.1.0 — 2026-10-06

- Formulario GUI **«Nueva conexión…»** para crear conexiones manualmente:
  grupo (existente o nuevo), nombre, host, puerto, protocolo, usuario,
  password y notas.
- **Editar…** desde los detalles de una conexión; conserva el secreto del
  Keychain si no se introduce un password nuevo.
- `Store.updateConnection` actualiza por id y conserva `keychain_account`.

## 1.0.0 — 2026-10-06

- App nativa de barra de estado (Swift, sin dependencias externas).
- SQLite local para grupos y conexiones; secretos en el Keychain de macOS.
- Touch ID para leer o copiar secretos, con fallback a la contraseña del equipo.
- Importador de FileZilla `sites.xml` (carpetas anidadas → grupos;
  passwords base64 → Keychain).
- Servidor MCP por stdio: `list_groups`, `list_connections`, `get_connection`
  y `get_connection_password` (Touch ID).
- CLI: `list`, `import <ruta>` y `version`.
- Instalador/desinstalador con LaunchAgent y firma ad-hoc.
