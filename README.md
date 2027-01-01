# Termux + OpenCode IME/Gboard + adjuntos de imágenes/archivos + Kitty oficial + dashboard (arm64)

Guía reproducible y parches autocontenidos para reconstruir una build de **Termux** con:

- **IME/Gboard completo para OpenCode**: sugerencias, autocorrección, dictado por voz, toque, portapapeles, pegado compacto atómico e historial, mediante un espejo del prompt sobre el `TerminalView` oficial.
- **Adjuntos de imágenes desde el portapapeles**: Gboard entrega imágenes por Android Commit Content; Termux las guarda como archivo temporal y las adjunta reutilizando el pegado de rutas locales de OpenCode (`[Image N]`), sin Base64 en el prompt; el pegado de texto no cambia.
- **Selector nativo de archivos desde «More»**: opción «Adjuntar archivos…» en el menú contextual de Termux con selección múltiple (`ACTION_OPEN_DOCUMENT`). Los archivos compatibles ≤20 MB se copian a temporal y se adjuntan como chips (`[Image N]`, `[PDF N]`, `[Video N]`, `[SVG: nombre]`); los incompatibles o >20 MB usan su ruta real Android como texto visible, una por línea.
- **Kitty graphics oficial** basado en el PR [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) (`APC _G`), sin código ni dependencias de Termux Launcher.
- **Capa de renderizado y rendimiento propia** encima de esa base: colocaciones Kitty ancladas a filas, caché de imágenes decodificadas, decodificación asíncrona en workers, decodificación base64 en bloque, caché de filas con `RenderNode`, drenaje del PTY por lotes y modo de salida sincronizada (`DECSET 2026`).
- **Transiciones de teclado fluidas sin huecos**: padding IME animado por la app con curvas propias (206 ms al mostrar / 310 ms al ocultar), sin callbacks de `WindowInsetsAnimation` (el gesto de atrás no baja el teclado). En OpenCode (pantalla alternativa) el PTY conserva la altura completa sin reflow y la cuadrícula se desplaza (pan) con el teclado; en el dashboard (buffer normal) se usa un snapshot con crossfade alineado por contenido.
- **Dashboard Termux Home / inicio rápido** con overlay nativo opcional, botones de drawer, paleta de comandos, actualización registrada y sesiones recientes de OpenCode.
- **Sixel/iTerm/TIFF conservados** del renderer oficial de Termux.

La implementación se aplica sobre `termux/termux-app` `master` en `e2b18af` (que ya incluye Sixel y TIFF), añade primero el contenido del PR `#5238` y encima nuestras capas. No requiere modificar OpenCode ni sus datos. La línea anterior basada en Termux Launcher queda preservada como referencia histórica en el fork privado, pero **esta línea no usa ni vendoriza código de Termux Launcher**.

> **Estado de referencia (2027-01-01):** rama `ime-opencode-official-kitty`, commit `0f878ceb` (tag `keyboard-ime-final9-1002-0f878ceb`), build `0.118.3+keyboard-ime-final-9`, `versionCode 1002`, APK arm64-v8a firmada con la testkey pública de Termux (SHA-256 `f8494dbf64635891bcf63db3aa3f22cb685dd4a388aa48dc559ca539d7cda64c`). Sobre `036ac161` añade las transiciones de teclado (parche 0009): padding IME animado con `Choreographer` propio, sin `WindowInsetsAnimation.Callback`; en OpenCode el buffer alternativo mantiene la altura completa del PTY y se desplaza con el overlap IME sin resize/reflow/snapshot; fija la barra de pestañas arriba y la línea de estado abajo; mantiene el prompt centrado en sesiones nuevas; sigue el cursor en diálogos emergentes (`/models`, `/usage`); detecta de forma genérica los toasts flotantes de la parte superior (cualquier variante/mensaje/altura) y los fija bajo la barra de pestañas; al cambiar de sesión aplica el modo correcto antes de adjuntarla para evitar resize/parpadeo. En buffer normal (dashboard/shell) usa snapshot con crossfade alineado por contenido. Tests locales: `terminal-view` 29 + `terminal-emulator` 229 = **258**, 0 fallos. Validado por el usuario en dispositivo (OpenCode 2.7.0 y dashboard de shell): «hasta ahora todo funciona bien» tras validar teclado, cambio de sesión, diálogos, sesión nueva y toasts. Referencia previa validada `036ac161` (tag `good/ime-kitty-official-1002-036ac161`): filas completas tras reposo y caret IME tras espacio consumido en el límite del renglón. Ver [docs/REFERENCE_SNAPSHOT.md](docs/REFERENCE_SNAPSHOT.md).

## Contenido

| Ruta | Para qué sirve |
|---|---|
| [`patches/0001-termux-kitty-graphics-pr5238.patch`](patches/0001-termux-kitty-graphics-pr5238.patch) | Base Kitty graphics del PR oficial `#5238` de Kota Matsumoto (`@kotamat`) sobre `e2b18af`: `KittyImage`, parser/decoder `APC _G`, soporte en `TerminalBitmap`/`TerminalBuffer`/`TerminalEmulator` y sus tests. |
| [`patches/0002-termux-ime-dashboard-official.patch`](patches/0002-termux-ime-dashboard-official.patch) | Nuestras capas sobre el renderer oficial + PR `#5238`: colocaciones Kitty ancladas a filas, caché de imágenes y decodificación asíncrona/en bloque, `TerminalRowCache`, batching de PTY, `DECSET 2026`, bloque IME/Gboard, dashboard/overlay/teclas contextuales, correcciones de modificadores Ctrl/Alt y feedback de teclas extra, y tests. |
| [`patches/0003-ci-official-kitty-build.patch`](patches/0003-ci-official-kitty-build.patch) | CI opcional: tests/build en la rama `ime-opencode-official-kitty` y subida del APK arm64 a un draft release `ime-opencode-1002-official-kitty-test`. |
| [`patches/0004-termux-ime-image-attachments.patch`](patches/0004-termux-ime-image-attachments.patch) | Adjuntos de imágenes desde el portapapeles Android/Gboard: `EditorInfo.contentMimeTypes`, `InputConnection.commitContent` (API 25+), archivo temporal privado, pegado de rutas locales para que OpenCode cree sus adjuntos y espejo IME con `[Image N]`; incluye tests JVM de MIME/magic bytes/chips. |
| [`patches/0005-termux-ime-file-attachments.patch`](patches/0005-termux-ime-file-attachments.patch) | Opción «Adjuntar archivos…» en el menú More de Termux: selector nativo `ACTION_OPEN_DOCUMENT` con multiselección, copia temporal de compatibles ≤20 MB (imágenes/PDF/SVG/vídeo con `rich_media`) con chips `[Image N]`/`[PDF N]`/`[Video N]`/`[SVG: nombre]`, y rutas reales Android visibles una por línea para incompatibles o >20 MB; incluye resolución de proveedores locales y tests JVM. |
| [`patches/0006-termux-ime-agent-prompt-shape.patch`](patches/0006-termux-ime-agent-prompt-shape.patch) | Detección del prompt independiente del agente: `ImePromptText` valida forma/indentación/borde en vez de buscar `Build`/`esc`, `TerminalView` delega en esos helpers y añade tests JVM para Build, Plan, Jailbreak, Shell, agentes personalizados y fallback de borde inferior. |
| [`patches/0007-termux-drawer-catppuccin.patch`](patches/0007-termux-drawer-catppuccin.patch) | Rediseño del drawer nativo: panel de 300dp con fondo redondeado, cabecera `◆ TERMUX` + ajustes, lista de sesiones con índice/estado/ruta y título con elipsis, acciones `Teclado`/`Nueva sesión`/`Inicio`/`Actualizar`/`Comandos` en rejilla con iconos y paleta Catppuccin Mocha (noche) / Latte (día). |
| [`patches/0008-termux-resume-rowcache-ime-wrap-caret.patch`](patches/0008-termux-resume-rowcache-ime-wrap-caret.patch) | Corrige filas en blanco tras reposo/pantalla apagada (`TerminalRowCache` re-graba si `RenderNode.hasDisplayList()` es falso) y el cursor del espejo IME cuando un espacio final cae en el límite del renglón y el wrap de OpenCode lo consume (`ImePromptText.caretOffsetAtVisualColumn`, usado por `TerminalView` en resync/verificación/toque, con test JVM). |
| [`patches/0009-termux-ime-keyboard-transitions.patch`](patches/0009-termux-ime-keyboard-transitions.patch) | Transiciones de teclado sin huecos: `TermuxActivityRootView` anima el padding IME con `Choreographer` (mostrar 206 ms ease-out cuadrático, ocultar 310 ms ease-out cúbico) sin callbacks de animación de insets (evita el peek predictivo del gesto de atrás) y notifica el overlap IME a `TerminalView`; en OpenCode (buffer alternativo) se conserva la altura completa del PTY y se hace pan de la rejilla sin resize/reflow/snapshot, fijando la fila de pestañas arriba y la de estado abajo, manteniendo centrado el prompt de sesiones nuevas, siguiendo el cursor en diálogos emergentes y detectando/fijando de forma genérica los toasts flotantes superiores (cualquier variante); en buffer normal usa snapshot con crossfade alineado por contenido; al cambiar de sesión prepara el modo OpenCode antes de `attachSession` con caché por sesión y fallback al emulador; incluye `TerminalResizePolicy` + test JVM y coordenadas de toque/selección ajustadas. |
| [`patches/optional-opencode-media-blocks.patch`](patches/optional-opencode-media-blocks.patch) | Parche opcional de una línea para OpenCode cuando se usa una build de Termux solo con Sixel: thumbnails inline en `blocks` y visor en `auto`. No es necesario en esta build con Kitty. |
| [`extras/termux-home/`](extras/termux-home/README.md) | Scripts del shell para el dashboard Termux Home (`~/bin/termux-home.sh`, `termux-dashboard`, `termux-update`), configuración, fragmento de `.bashrc` e instalador de un solo comando (`instalar.sh`). |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Espejo IME, pegado compacto, detección de prompt/placeholder, toque, historial, diálogos de búsqueda, dashboard y arquitectura general. |
| [`docs/RENDERING_KITTY.md`](docs/RENDERING_KITTY.md) | Arquitectura Kitty oficial + PR `#5238` + capa de colocaciones ancladas, cachés, asincronía, base64 en bloque y cache de filas. |
| [`docs/UPSTREAM_UPDATE_PLAYBOOK.md`](docs/UPSTREAM_UPDATE_PLAYBOOK.md) | Procedimiento paso a paso para actualizar la base de Termux o el PR Kitty oficial sin depender de Termux Launcher. |
| [`docs/BUILD_TEST_VERIFY.md`](docs/BUILD_TEST_VERIFY.md) | Build local/CI, firma/versionCode, verificación de APK y matriz de pruebas reales. |
| [`docs/SIXEL_OPENCODE.md`](docs/SIXEL_OPENCODE.md) | Base Sixel, Kitty y estado del reporte/PR enviado al paquete `opencode` de Termux. |
| [`docs/REFERENCE_SNAPSHOT.md`](docs/REFERENCE_SNAPSHOT.md) | Datos exactos de la build validada, tests, dispositivo, mediciones y riesgos conocidos. |
| [`LICENSE`](LICENSE) / [`LICENSE.md`](LICENSE.md) | Texto completo GPLv3 y resumen de licencias del repositorio y excepciones heredadas. |
| [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md) | Atribuciones y avisos de Termux, PR `#5238`, Termux Launcher (inspiración), kitty, Terminal Emulator for Android, AOSP, `termux-shared` y OpenCode. |
| [`scripts/verify-apk.sh`](scripts/verify-apk.sh) | Verificación automática de badging, ABI, firma, SHA-256 y presencia de código IME/Kitty/dashboard/adjuntos en DEX. |

## Base oficial y arquitectura

1. **`termux/termux-app` `master` `e2b18af`** (`e2b18af452cd4a67e349e85a2de74b226613717b`): renderer oficial con Sixel, iTerm images, `TerminalBitmap` y decodificación TIFF.
2. **PR `#5238`** (`termux/termux-app#5238`, commit `27eea1b9`, aplicado como `fed55ef6`): añade el protocolo Kitty graphics `APC _G` sobre el renderer oficial (`KittyImage`, `TerminalEmulator`, `TerminalBitmap`, `TerminalBuffer`). Sigue abierto en upstream; nuestro parche 0001 contiene exactamente ese cambio sobre `e2b18af`.
3. **Capas propias (parche 0002)**:
   - **Colocaciones ancladas a filas**: para placements con `i` (image id), `c` y `r`, `KittyPlacement` se ancla a un `TerminalRow` y se dibuja como capa ordenada por `z` sobre la cuadrícula de celdas, desde el bitmap fuente y el rectángulo de origen. Las celdas debajo quedan intactas, así los espacios/borrados que OpenTUI envía después no borran ni parpadean la imagen. Los placements sin `c`/`r` o sin image id siguen usando el camino de celdas bitmap del PR.
   - **Caché de imágenes y decodificación asíncrona**: `KittyImageCache` identifica el contenido por una huella FNV muestreada + formato/dimensiones, reutiliza el bitmap fuente aunque OpenTUI retransmita con nuevos image ids y decodifica en workers (`TermuxKittyDecoder`, 1–2 hilos) las primeras apariciones, aplicando el bitmap en el hilo principal a todos los placements pendientes. Límite: 12 entradas / 32 MiB.
   - **Payload base64 en bloque**: `TerminalEmulator.append` detecta tramos de payload Kitty y `KittyImage.readImageBytes` decodifica cuartetos completos de una vez, contemplando cuartetos parciales entre lecturas del PTY (4 KB) y padding en el camino lento.
   - **Renderizado cacheado**: `TerminalRowCache` graba cada fila en un `RenderNode` (API ≥ 29, canvas hardware) y la reproduce mientras no cambie; la capa Kitty se dibuja después con un `drawBitmap` por placement.
   - **Flujo de salida**: `TerminalSession` drena el PTY en lotes con presupuesto de 4 ms por turno y respeta `DECSET 2026` (synchronized output, timeout 150 ms renovable mientras llegan datos). Los frames Kitty de OpenTUI se muestran completos y sin parpadeo.
4. **IME/Gboard y dashboard**: bloque IME sobre el `TerminalView` oficial, `ImePromptText`, pegado compacto atómico, detección de OpenCode en primer plano, overlay nativo, drawer/paleta/acciones y teclas extra de una sola fila (`extra-keys` / `extra-keys-shell`). Incluye las correcciones de modificadores Ctrl/Alt del IME y del feedback visual de teclas extra.
5. **Adjuntos de imágenes (parche 0004)**: `Api25ImageContent` declara los MIME de imagen aceptados y atiende `commitContent` de Gboard; `ImagePasteBridge` copia el URI a `cache/opencode-paste/`; `TerminalView` pega las rutas temporales mediante bracketed paste para que OpenCode ejecute su `resolvePastedAttachments` existente. `ImeImageAttachment` centraliza MIME/magic bytes y las etiquetas de adjunto; el texto pegado y los gestos del IME no cambian. Límite 20 MB / 32 rutas por lote (límites de OpenCode); formatos compatibles por ruta: `png`, `jpg/jpeg`, `gif`, `webp`, `avif`, `pdf`, `svg` y `mp4/mov/m4v` con `rich_media`.
6. **Selector de archivos (parche 0005)**: `TermuxActivity` añade «Adjuntar archivos…» a `More` solo con OpenCode al frente y lanza `ACTION_OPEN_DOCUMENT` con `EXTRA_ALLOW_MULTIPLE`. `ImagePasteBridge` copia los compatibles ≤20 MB a temporal (nombre saneado) y resuelve la ruta real de incompatibles o >20 MB mediante `AndroidFilePathResolver` (almacenamiento externo, Descargas, MediaStore, documentos de Termux y `_data`). `TerminalView` adjunta primero los compatibles y luego inserta cada ruta incompatible como línea visible; si no hay ruta real (nube), avisa y omite. `TerminalInputConnection` generaliza el espejo para `[PDF N]`, `[Video N]` y `[SVG: nombre]`.

Ver [docs/RENDERING_KITTY.md](docs/RENDERING_KITTY.md) y [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) para el detalle.

## Inicio rápido

Requisitos: `git`, JDK 17, Android SDK/Gradle wrapper del repo (Termux o Linux). Para pruebas reales: dispositivo arm64 con Termux instalado y ADB.

```bash
git clone https://github.com/termux/termux-app.git
cd termux-app
git fetch --tags origin
git checkout -b ime-opencode-official-kitty e2b18af452cd4a67e349e85a2de74b226613717b

P=/ruta/a/termux-opencode-ime-patch
git apply --check "$P/patches/0001-termux-kitty-graphics-pr5238.patch"
git apply "$P/patches/0001-termux-kitty-graphics-pr5238.patch"
git apply --check "$P/patches/0002-termux-ime-dashboard-official.patch"
git apply "$P/patches/0002-termux-ime-dashboard-official.patch"

# Opcional: CI de la rama + draft release (revisa antes el tag/versionCode del workflow)
git apply "$P/patches/0003-ci-official-kitty-build.patch"

# Adjuntos de imágenes desde el portapapeles/Gboard y selector de archivos
git apply --check "$P/patches/0004-termux-ime-image-attachments.patch"
git apply "$P/patches/0004-termux-ime-image-attachments.patch"
git apply --check "$P/patches/0005-termux-ime-file-attachments.patch"
git apply "$P/patches/0005-termux-ime-file-attachments.patch"
git apply --check "$P/patches/0006-termux-ime-agent-prompt-shape.patch"
git apply "$P/patches/0006-termux-ime-agent-prompt-shape.patch"
git apply --check "$P/patches/0007-termux-drawer-catppuccin.patch"
git apply "$P/patches/0007-termux-drawer-catppuccin.patch"
git apply --check "$P/patches/0008-termux-resume-rowcache-ime-wrap-caret.patch"
git apply "$P/patches/0008-termux-resume-rowcache-ime-wrap-caret.patch"
git apply --check "$P/patches/0009-termux-ime-keyboard-transitions.patch"
git apply "$P/patches/0009-termux-ime-keyboard-transitions.patch"

git add -A
git commit -m "feat: official writer + PR 5238 Kitty + IME/dashboard + attachments"
```

Los nueve parches reproducen exactamente el árbol de la build de referencia `0f878ceb` (57 archivos, +12124/−201 contra `e2b18af`; parche 0001: 6 archivos del PR; parche 0002: 37 archivos entre app/terminal/shared; parche 0003: 2 workflows; parche 0004: 7 archivos de adjuntos de imágenes; parche 0005: 7 archivos de selector de archivos y rutas reales; parche 0006: 3 archivos de detección de prompt independiente del agente; parche 0007: 18 archivos de recursos y adaptador del drawer; parche 0008: 4 archivos de caché de filas y caret IME; parche 0009: 9 archivos de transiciones de teclado sobre `036ac161`, +1226/−36).

Tests locales (en Termux o Linux):

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

En Termux `:app:testDebugUnitTest` está bloqueado por el `aapt2` Linux x86_64; esa tarea se valida en CI Linux. Para comprobar `:app:compileDebugJavaWithJavac` localmente en Termux puede pasarse el `aapt2` de Termux:

```bash
./gradlew :app:compileDebugJavaWithJavac \
  -Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2 --offline
```

Build de APK (igual que el workflow):

```bash
export TERMUX_APP_VERSION_NAME="0.118.3+$(git rev-parse --short=7 HEAD)"
export TERMUX_APK_VERSION_TAG="v0.118.3+$(git rev-parse --short=7 HEAD)-apt-android-7-github-debug"
export TERMUX_PACKAGE_VARIANT=apt-android-7
./gradlew assembleDebug
```

El APK queda en `app/build/outputs/apk/debug/`; verifícalo con `bash scripts/verify-apk.sh`.

## Dashboard Termux Home

- Con **Inicio nativo al abrir** desactivado (`show_native_home=false` en `termux_home_options`), el primer arranque crea la sesión inicial ejecutando directamente el dashboard (`termux_dashboard_menu; exec bash -i`), sin mostrar el MOTD/prompt nativo de login. Con el ajuste activado se muestra el overlay nativo de inicio.
- La app añade botones de drawer (`Inicio`, `Actualizar`, `Comandos`), paleta de comandos, actualización en sesión nueva con confirmación si OpenCode está en primer plano, overlay nativo con toggle inmediato, lista de sesiones y teclas extra contextuales (`DASHBOARD`, `UPDATE`, `COMMANDS`, `PASTE`, `DRAWER`).
- Los scripts del dashboard de shell y el prompt están en [`extras/termux-home/`](extras/termux-home/README.md). Sin esos scripts, el botón `Inicio`/primer arranque abrirá la sesión pero no encontrará `termux_dashboard_menu`; para instalarlos en una APK ya instalada ejecuta una vez dentro de Termux:

  ```bash
  curl -fsSL https://raw.githubusercontent.com/rudiel1997/termux-opencode-ime-patch/main/extras/termux-home/instalar.sh | bash
  ```

  Después pulsa **Inicio** en el menú lateral o ejecuta `source ~/.bashrc && termux-dashboard`. Para que aparezcan las sesiones recientes de OpenCode instala `pkg install sqlite` (el comando es `sqlite3`, pero el paquete de Termux se llama `sqlite`) y pulsa `r` en el dashboard. El instalador conserva una configuración existente y no duplica el fragmento de `.bashrc`. El dashboard de shell muestra un cartel grande `TERMUX` centrado sobre la cabecera de doble línea. La configuración por defecto de `extra-keys`/`extra-keys-shell` se mantiene en una sola fila.

## Reglas de oro para actualizar Termux sin romper la instalación

1. **Nunca desinstales ni borres datos** (`pm uninstall`, `pm clear`): se pierde Termux/OpenCode.
2. **Mantén la misma firma** (`testkey_untrusted.jks`, certificado SHA-256 `b6da0148…48ee5e1`) para instalar encima de la build actual.
3. **No bajes el `versionCode`** por debajo del instalado. El fork mantiene `1002` como referencia para esta línea de pruebas; si tu dispositivo tiene instalado un `versionCode` mayor (por ejemplo `1020` de builds previas de Termux Launcher), Android rechazará instalar encima y tendrás que subir el `versionCode` del fork antes de compilar.
4. **No instales por ADB mientras OpenCode/el agente corre en ese mismo dispositivo**: instalar el APK mata la sesión en curso. Copia el APK a `/sdcard/Download/` e instálalo manualmente desde Android.
5. **No toques OpenCode** para esta implementación. El parche de IME/render es solo de Termux.
6. Los logs de diagnóstico del IME están detrás de *Termux → Debugging → Terminal View Key Logging* (desactivado por defecto).

## Actualización futura en 3 pasos

1. Actualizar la base a `termux/termux-app` `master`/release nuevo y, si el PR `#5238` todavía no está fusionado, actualizar el parche 0001 al commit/PR vigente (si ya está fusionado en `master`, omitir 0001).
2. Aplicar `0002-termux-ime-dashboard-official.patch` con `git apply --3way` y resolver conflictos conservando las capas propias: colocaciones Kitty ancladas a filas, cachés, asincronía, base64 en bloque, `DECSET 2026`, IME y dashboard; después aplicar `0004-termux-ime-image-attachments.patch`, `0005-termux-ime-file-attachments.patch`, `0006-termux-ime-agent-prompt-shape.patch`, `0007-termux-drawer-catppuccin.patch`, `0008-termux-resume-rowcache-ime-wrap-caret.patch` y `0009-termux-ime-keyboard-transitions.patch` si se quieren los adjuntos, el selector de archivos, la detección de prompt para cualquier agente, el drawer rediseñado, los arreglos de reanudación/caret al final de línea y las transiciones de teclado fluidas. Ver [docs/UPSTREAM_UPDATE_PLAYBOOK.md](docs/UPSTREAM_UPDATE_PLAYBOOK.md).
3. Ejecutar tests locales + CI, verificar APK con `scripts/verify-apk.sh`, actualizar `THIRD_PARTY_NOTICES.md` si cambia la procedencia y probar en dispositivo con la matriz de [docs/BUILD_TEST_VERIFY.md](docs/BUILD_TEST_VERIFY.md).

## Origen y licencia

Los parches derivan de `termux/termux-app` (GPL-3.0-only), del PR `#5238` de Kota Matsumoto (`@kotamat`) sobre ese mismo proyecto (GPL-3.0-only) y de nuestras capas propias para IME/dashboard/rendimiento. La línea histórica con renderer portado de `PickleHik3/termux-launcher` v1.3.0 queda preservada en el fork privado como referencia, pero no forma parte de estos parches; se reconoce su influencia en las ideas de caché de filas y batching. El protocolo Kitty graphics pertenece a `kovidgoyal/kitty` (GPL-3.0-only) como especificación pública de referencia. Consulta [LICENSE.md](LICENSE.md), [LICENSE](LICENSE), [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) y [docs/RENDERING_KITTY.md](docs/RENDERING_KITTY.md).
