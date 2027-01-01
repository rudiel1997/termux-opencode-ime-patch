# Extras: dashboard de Termux Home

Estos archivos son opcionales para la app Termux parcheada: el APK incluye los botones
del drawer (`Inicio`, `Actualizar`, `Comandos`), el overlay nativo y la apertura directa del
dashboard al iniciar, pero el menú del dashboard y el prompt viven en scripts del shell.

## Instalación rápida (APK ya instalada)

Si ya tienes instalada la APK de Termux, ejecuta este comando una sola vez dentro de
Termux para instalar el dashboard y evitar el error `termux_dashboard_menu: command not found`:

```bash
curl -fsSL https://raw.githubusercontent.com/rudiel1997/termux-opencode-ime-patch/main/extras/termux-home/instalar.sh | bash
```

El instalador descarga los scripts, crea `~/.config/termux-home/config.sh` sin sobrescribir
una configuración existente y añade el fragmento a `~/.bashrc` solo si aún no lo tiene.
Después, pulsa **Inicio** en el menú lateral o ejecuta `source ~/.bashrc && termux-dashboard`.
Si el aviso de comando no encontrado viene de una sesión que ya estaba abierta, pulsa
**Inicio** para abrir una sesión de dashboard nueva.

Para que aparezcan las sesiones recientes de OpenCode instala también el cliente de SQLite
(el paquete de Termux se llama `sqlite`, aunque el comando sea `sqlite3`):

```bash
pkg install sqlite
```

Después pulsa `r` en el dashboard o vuelve a abrirlo. Si falta `sqlite3`, el dashboard
muestra `(sin sesiones)` aunque OpenCode tenga sesiones guardadas.

## Instalación manual

Si prefieres copiar los archivos a mano, cópialos a tu `$HOME` y dale permisos de ejecución a los tres comandos:

```bash
mkdir -p "$HOME/bin" "$HOME/.config/termux-home"
cp extras/termux-home/bin/termux-home.sh "$HOME/bin/"
cp extras/termux-home/bin/termux-dashboard "$HOME/bin/"
cp extras/termux-home/bin/termux-update "$HOME/bin/"
cp extras/termux-home/.config/termux-home/config.sh "$HOME/.config/termux-home/"
chmod +x "$HOME/bin/termux-home.sh" "$HOME/bin/termux-dashboard" "$HOME/bin/termux-update"
```

Añade el fragmento de `bashrc.snippet` a tu `~/.bashrc` (sin duplicar el `export PATH` si ya lo tienes).
El dashboard usa `sqlite3` para listar sesiones recientes de OpenCode (`session_v2` en
`~/.local/share/opencode/opencode.db`), `termux-battery-status`/`termux-wifi-connectioninfo`
para el estado y `opencode` para abrir sesiones; si falta `sqlite3` se muestra la sección de
sesiones vacía.

## Comportamiento

- `termux-dashboard`: abre el dashboard manualmente.
- `termux-update`: usa `apt-get` directamente sobre el mirror ya configurado
  (`apt-get update` + `apt-get -y full-upgrade`), sin el rastreo de todos los mirrors de
  `pkg` ni el warning de CLI inestable de `apt`. Registra el log en
  `~/.local/state/termux-home/termux-update.log` y la fecha en `last-update`.
  - `--check` solo actualiza índices.
  - Si el mirror configurado falla, prueba el mirror oficial `packages-cf.termux.dev`
    y, si funciona, corrige el `chosen_mirrors` roto apuntando al mirror real.
  - Repara automáticamente un `chosen_mirrors` que apunte a un destino inexistente
    (como `mirrors/all`) para que `pkg` tampoco recorra los 71 mirrors.
- `termux-home.sh`: define el prompt de dos líneas, el dashboard (`Enter` terminal, `o` OpenCode,
  `u` actualizar, `e` espacio, `l` logs, `r` refrescar, `s` Sesame-root, `1-9` sesiones recientes)
  y carga la configuración de `~/.config/termux-home/config.sh` (`TERMUX_HOME_MAX_SESSIONS`).
  Al terminar la opción `u` (actualizar), el dashboard pausa con «Pulsa Enter para volver al
  dashboard…» y Enter reabre el menú actualizado; `q` sale a la terminal normal.
  La tecla `s` es opcional: si `sesame-root` está en el `PATH` o en `~/bin/sesame-root`, lo ejecuta
  y al terminar sale del dashboard para continuar en la terminal; si no existe, avisa y vuelve al
  dashboard.
  La batería se consulta en vivo con `termux-battery-status` (timeout configurable
  `TERMUX_HOME_BATTERY_TIMEOUT`, 5 s por defecto) y usa la caché solo como respaldo; la IP se
  cachea 120 s con refresco en segundo plano (`status.refresh.lock`) y timeout configurable
  `TERMUX_HOME_STATUS_TIMEOUT` (30 s por defecto) para evitar consultas duplicadas y cierres
  prematuros del socket de Termux:API.
  Las horas del prompt, de las sesiones y de la última actualización de paquetes usan formato de
  12 horas (`7:15 PM`).
  El prompt de dos líneas envuelve todas las secuencias ANSI en `\[...\]` para que Readline
  calcule bien el ancho y no deje restos al navegar por el historial con ↑/↓.
  La interfaz del dashboard usa paleta Tokyo Night (256 colores) con layout retro de barras:
  cartel grande `TERMUX` centrado en la parte superior (5 filas de bloques Unicode con un color
  por letra —cian, azul, violeta, rojo, amarillo y naranja—; 47 columnas cuando la caja mide al
  menos 47, versión compacta de 35 en anchos de 35–48 y se omite por debajo de 35; con `NO_COLOR`
  se muestra en monocromo), cabecera de doble línea, barra de batería con bloques, sesiones en
  dos líneas con `[n]`, acciones rápidas entre corchetes y se adapta al ancho de la terminal
  (se centra en pantallas anchas y evita desbordes en pantallas estrechas).
- El APK abre el dashboard directamente en el primer arranque cuando **Inicio nativo al abrir**
  está desactivado. Si está activado, muestra el overlay nativo de inicio.
