# Snapshot de referencia validado

## Repositorio, rama y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64` (público de documentación/parches: `rudiel1997/termux-opencode-ime-patch`).
- Rama activa: `ime-opencode-official-kitty`.
- Commit de referencia: `0f878ceb` (`feat(ime): generically detect and pin top raised toast overlays above panned viewport`), sobre `1404cafa`, `7933ff42`, `a82d981e`, `85d7e78e`, `4d8281ab`, `e5b79a1c`, `12eb67dc`, `33ceca72`, `e30a9b82`, `2b78ad27`, `79cbd1ae`, `34389d74`, `d608ec5a`, `44bc290e`, `4e1f6766`, `2455fd5d`, `2e5500ff`, `d42a4978`, `edef03b8` y `036ac161`.
- Referencia previa validada: `036ac1610e1e8a235cc2be6abe7b417133bf2f0d` (`fix(view): restore cached rows after resume and preserve IME caret after wrapped space`).
- Tags de referencia:
  - `keyboard-ime-final9-1002-0f878ceb` → `0f878ceb` (build final validada por el usuario; barra de pestañas/estado fijadas, sesión nueva centrada, diálogos y toasts visibles con teclado desplegado).
  - `keyboard-ime-final8-1002-1404cafa` → `1404cafa` (centrado de prompt en sesiones nuevas).
  - `keyboard-ime-final7-1002-7933ff42` → `7933ff42` (mapeo de toques en barra de pestañas fijada).
  - `keyboard-ime-final6-1002-a82d981e` → `a82d981e` (primera versión de barra de pestañas fijada; superada por `7933ff42`).
  - `keyboard-ime-final5-1002-85d7e78e` → `85d7e78e` (pan consciente del cursor para diálogos emergentes con el teclado visible).
  - `keyboard-ime-final4-1002-4d8281ab` → `4d8281ab` (build previa validada; sin parpadeo al cambiar de sesión con teclado visible).
  - `keyboard-ime-final3-1002-e5b79a1c` → `e5b79a1c` (primera iteración del cambio de sesión; corregida por `4d8281ab`).
  - `keyboard-ime-final2-1002-12eb67dc` → `12eb67dc` (build final con pan de pantalla completa en OpenCode y crossfade alineado en buffer normal; sin logs temporales ni `.ime_probe`).
  - `wip/keyboard-ime-pan-1002-33ceca72` → `33ceca72` (iteración validada visualmente por el usuario antes de limitar el pan a OpenCode).
  - `keyboard-ime-final-1002-e30a9b82` → `e30a9b82` (build previa de transiciones de teclado con crossfade; sin logs temporales ni `.ime_probe`).
  - `wip/keyboard-anim10-1002-2b78ad27`, `wip/keyboard-anim9-1002-79cbd1ae` y `wip/keyboard-anim8-1002-34389d74` → iteraciones WIP de la animación de teclado en dispositivo.
  - `good/ime-kitty-official-1002-036ac161` → `036ac161` (esta línea; corrige filas en blanco tras reposo y caret IME tras espacio consumido en el límite del renglón sobre `e3441792`).
  - `good/ime-kitty-official-1002-e3441792` → `e3441792` (referencia previa, preservada; rediseño Catppuccin del drawer nativo).
  - `good/ime-kitty-official-1002-026474dc` → `026474dc` (referencia previa, preservada; detección de prompt independiente del agente).
  - `good/ime-kitty-official-1002-9abc29c0` → `9abc29c0` (referencia previa, preservada; renderer oficial + PR `#5238` + IME/Gboard/dashboard + adjuntos de imágenes + selector de archivos).
  - `good/ime-kitty-official-1002-c3a1f18` → `c3a1f18f` (referencia previa con adjuntos de imágenes por portapapeles, preservada).
  - `good/ime-kitty-official-1002-714e216` → `714e216f` (referencia base previa a adjuntos, preservada).
  - `good/ime-kitty-launcher-1002-2522c98` → `2522c986` (línea histórica preservada con renderer portado de Termux Launcher; no es dependencia de esta línea).
- Base upstream: `termux/termux-app` `master` `e2b18af452cd4a67e349e85a2de74b226613717b` (Sixel, iTerm y decodificación TIFF `29e2f153`).
- Base Kitty: PR oficial [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) de Kota Matsumoto (`@kotamat`), aún abierto; la rama del PR parte de `3df69d1` y su commit final es `27eea1b963dce732e62d4f89ae0a9b71b86a0168`, aplicado/adaptado sobre `e2b18af` en nuestra rama como `fed55ef6de33c18f4f6c8a18931c4277d77a0412` (`Added: Add terminal support for kitty graphics protocol images (APC _G)`).
- Commits propios sobre el PR:
  - `817d3e81` IME/Gboard + dashboard sobre el renderer oficial y PR `#5238`.
  - `cf1c0e37` salida sincronizada `DECSET 2026` con timeout 150 ms renovable.
  - `180353e2` caché de imágenes Kitty y dibujo directo desde bitmap fuente.
  - `05d3cde7` placements Kitty como capa anclada a `TerminalRow` (con `z` y rejilla explícita).
  - `ed55c92b` caché de filas con `RenderNode`, drenaje PTY por lotes (4 ms), caché Kitty 32 imágenes/32 MiB.
  - `a833ed32` decodificación inicial Kitty asíncrona en workers (`TermuxKittyDecoder`) con placements pendientes.
  - `714e216f` decodificación base64 en bloque (`KittyImage.readImageBytes` + fast path en `TerminalEmulator.append`).
  - `205ad97f` aplica modificadores Ctrl/Alt de teclas extra al texto del IME; `f74de286`, `10013b14`, `75b4c8be` y `d537fc6b` corrigen el feedback visual de teclas extra (tinte de fondo, sin remanente azul, flash de 50 ms).
  - `c3a1f18f` adjuntos de imágenes desde el portapapeles Android/Gboard mediante archivo temporal y pegado de rutas locales de OpenCode.
  - `9abc29c0` opción «Adjuntar archivos…» en el menú More: selector nativo múltiple, copia temporal de compatibles ≤20 MB, rutas reales Android para incompatibles o >20 MB y espejo de chips PDF/Video/SVG.
  - `026474dc` detección estructural del prompt para cualquier agente: valida borde/footer/indentación en `ImePromptText` en lugar de buscar `Build`/`esc`, corrigiendo el reset tras enviar y el cambio de pestaña con Jailbreak, Plan, Shell o agentes personalizados.
  - `e3441792` rediseño del drawer nativo con paleta Catppuccin Mocha/Latte: panel de 300dp con esquinas redondeadas y sombra, cabecera `◆ TERMUX` + engranaje de ajustes, lista de sesiones con índice, punto de estado y detalle con elipsis, y acciones en rejilla con iconos y etiquetas completas.
  - `036ac161` dos correcciones: `TerminalRowCache` re-graba las filas cuyo `RenderNode` perdió el display list al liberarse los recursos gráficos (pantalla apagada/reposo) y `ImePromptText.caretOffsetAtVisualColumn` conserva el caret del espejo después de un espacio consumido por el wrap en el límite del renglón, evitando que Gboard repita las sugerencias de la palabra anterior.
  - `edef03b8`..`2b78ad27` transiciones de teclado IME: drenaje/coalescencia de resize con `TerminalResizePolicy`, padding animado con `Choreographer` propio (206 ms mostrar, 310 ms ocultar), sin callbacks de `WindowInsetsAnimation` (elimina el peek predictivo del gesto de atrás), snapshot con crossfade alineado por contenido al mostrar/ocultar, relleno con color de fondo dominante y revelado inmediato del repintado en buffer alternativo. `e30a9b82` retira los logs temporales `ImeAnim` y el sondeo `.ime_probe`. `33ceca72`/`12eb67dc` cambian OpenCode a altura completa sin reflow con pan por overlap IME (limitado a OpenCode en primer plano) y adelantan el crossfade alineado del buffer normal; `12eb67dc` elimina además un clear redundante por frame. `e5b79a1c` cachea el estado OpenCode por sesión y lo aplica antes de `attachSession`; `4d8281ab` usa el emulador de `mTermSession` cuando `mEmulator` aún es null durante el attach (evita que la primera medida use 28 filas y provoque SIGWINCH/parpadeo o deje el layout cortado) y prefiere la señal síncrona de buffer alternativo sobre un caché `false` obsoleto. `85d7e78e` hace que el pan de OpenCode siga la fila del cursor cuando un diálogo enfoca un campo situado por encima de la ventana inferior (`/models`, `/usage`), manteniendo visibles el diálogo y su campo de búsqueda. `a82d981e`/`7933ff42` fijan la fila 0 (pestañas) arriba mientras el teclado está visible y mapean sus toques a la fila 0. `1404cafa` fija también la fila de estado abajo y centra el prompt de sesiones nuevas en la banda intermedia. `0f878ceb` detecta genéricamente los toasts flotantes superiores (rectángulo de superficie elevada anclado a fila 1 y margen derecho, con color deducido de la fila del prompt y soporte para cualquier texto/altura/variante) y los fija bajo la barra de pestañas cubriendo la primera fila visible del contenido; los toques en esas bandas se mapean a sus filas reales.
- Parches contra `e2b18af` (0001–0008 aplican en orden y reproducen `036ac161`; 0009 se aplica encima y reproduce exactamente el árbol `e30a9b82`):
  - `patches/0001-termux-kitty-graphics-pr5238.patch` (6 archivos, +3440/−45): base Kitty del PR `#5238`.
  - `patches/0002-termux-ime-dashboard-official.patch` (37 archivos, +5285/−52): capas propias de renderizado/rendimiento, IME/Gboard, correcciones de teclas extra y dashboard.
  - `patches/0003-ci-official-kitty-build.patch` (2 archivos, +27/−0): workflows `debug_build.yml` y `run_tests.yml`.
  - `patches/0004-termux-ime-image-attachments.patch` (7 archivos, +778/−11): `Api25ImageContent`, `ImagePasteBridge`, `ImeImageAttachment`, enganche en `TerminalView`/clientes de pegado y `ImeImageAttachmentTest`.
  - `patches/0005-termux-ime-file-attachments.patch` (7 archivos, +895/−48): selector `ACTION_OPEN_DOCUMENT`, `AndroidFilePathResolver`, ampliación de `ImagePasteBridge`/`ImeImageAttachment`/`TerminalView`, textos y tests.
  - `patches/0006-termux-ime-agent-prompt-shape.patch` (3 archivos, +164/−36): helpers geométricos en `ImePromptText`, delegación en `TerminalView` y tests para agentes distintos de Build.
  - `patches/0007-termux-drawer-catppuccin.patch` (18 archivos, +376/−109): layout del drawer y de la fila de sesión, adaptador `TermuxSessionsListViewController`, colores `ui_drawer_*` día/noche, estilos/temas, shapes de sesión y fondo del panel, iconos `ic_keyboard`/`ic_add` y textos del drawer.
  - `patches/0008-termux-resume-rowcache-ime-wrap-caret.patch` (4 archivos, +76/−7): `TerminalRowCache` comprueba `RenderNode.hasDisplayList()`, `ImePromptText.caretOffsetAtVisualColumn` mapea el caret en el límite de fila con espacios consumidos, `TerminalView` lo usa en resync/verificación/toque y `ImePromptTextTest` añade el caso de regresión.
  - `patches/0009-termux-ime-keyboard-transitions.patch` (9 archivos, +1226/−36 sobre `036ac161`): `TerminalResizePolicy` + test, `TerminalBuffer.mRenderGeneration`, `TerminalRenderer` pinta siempre el fondo, `TerminalRowCache` con bounds fijos por fila, `TermuxActivityRootView` con animación Choreographer del padding IME y notificación del overlap, `TermuxActivity` con flags edge-to-edge legacy, `TerminalView` con pan de pantalla completa para OpenCode (sin resize/reflow/snapshot), snapshot alineado para buffer normal y coordenadas de toque/selección ajustadas.
- Scripts opcionales de dashboard de shell: `extras/termux-home/`.

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1002-keyboard-ime-final9-arm64.apk` |
| SHA-256 | `f8494dbf64635891bcf63db3aa3f22cb685dd4a389aa48dc559ca539d7cda64c` |
| Tamaño | `38,595,204` bytes |
| package | `com.termux` |
| versionCode | `1002` |
| versionName | `0.118.3+keyboard-ime-final-9` |
| ABI | `arm64-v8a` (única en `lib/`) |
| Firma | v1+v2 verificada (certificado testkey; empaquetado debug de Termux) |
| Certificado SHA-256 | `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Código en DEX | marcadores de `scripts/verify-apk.sh` presentes (`isPromptPlaceholderLine`, `caretOffsetAtVisualColumn`, `openDashboardSession`, `KittyImageCache`, `TerminalRowCache`, `hasDisplayList`, `ImeImageAttachment`, `ImagePasteBridge`, `Api25ImageContent`, `AndroidFilePathResolver`, etc.) |
| Recursos nuevos | `drawer_title`, `drawer_subtitle`, `drawer_sessions_label`, `drawer_actions_label`, `drawer_action_keyboard`, `drawer_action_new_session`, colores `ui_drawer_*`, `drawer_background`, `ic_keyboard`, `ic_add` |
| Actividad de inicio | `com.termux.app.TermuxActivity` (sin Termux Launcher) |
| Verificación | `bash scripts/verify-apk.sh` correcto: badging, ABI arm64-v8a, firma v1+v2 testkey, marcadores DEX y SHA-256 |
| Copia de respaldo | `/data/data/com.termux/files/home/backups/termux-ime-opencode-1002-keyboard-ime-final9-arm64.apk` |
| Logs temporales | ninguno: sin `Log.i("ImeAnim", ...)` ni sondeo `.ime_probe` en esta build |

APKs de referencia previas conservadas en `backups/`: `termux-ime-opencode-1002-keyboard-ime-final8-arm64.apk`, `…-final7-…`, `…-final6-…`, `…-final5-…`, `termux-ime-opencode-1002-keyboard-ime-final4-arm64.apk`, `termux-ime-opencode-1002-keyboard-ime-final3-arm64.apk`, `termux-ime-opencode-1002-keyboard-ime-final2-arm64.apk`, `termux-ime-opencode-1002-keyboard-ime-final-arm64.apk` (hash `d350b4d3…f356`), `termux-ime-opencode-1002-keyboard-ime-pan-wip-arm64.apk`, `termux-ime-opencode-1002-keyboard-anim10-wip-arm64.apk`, `…-anim9-wip-arm64.apk`, `…-anim8-wip-arm64.apk` y `termux-ime-opencode-1002-resume-ime-wip-arm64.apk` (hash `fa876a78…007e`). La APK previamente validada `termux-ime-opencode-1002-drawer-wip-arm64.apk` (hash `7221a491…7e`), `termux-ime-opencode-1002-agent-prompt-wip-arm64.apk` (hash `00c0fd25…779d`), `termux-ime-opencode-1002-attach-files-wip-arm64.apk` (hash `4f9d3f01…1a81`), `termux-ime-opencode-1002-image-paste-wip-arm64.apk` (hash `34924ea0…dee5`) y las referencias `714e216f`/`d537fc6b` permanecen en `/data/data/com.termux/files/home/backups/`.

> **Estado de la build `resume-ime-wip`:** compilada localmente, tests 27+229=256 sin fallos, verificada con `scripts/verify-apk.sh` (badging, ABI arm64-v8a, firma v1+v2 testkey, marcadores DEX nuevos y libs nativas idénticas a la build previa) y **validada por el usuario en dispositivo el 2026-12-24 con OpenCode 2.6.7**: confirmó que (1) tras apagar/bloquear la pantalla y volver a Termux las filas se redibujan completas y (2) al escribir hasta el último carácter de un renglón las sugerencias de Gboard pasan a la palabra siguiente.

Build histórica preservada (Launcher, no tocar): `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk` y `backups/termux-ime-opencode-1002-GOOD-2522c98-arm64.apk`, SHA-256 `b32ba7dab7213c8bb5c405c93cb0134f50ccbf0a8306c8f1874b51745da5f1c3`.

> **Nota de versionCode:** esta línea mantiene `1002` como referencia de pruebas. Si en el dispositivo está instalada una build con `versionCode` mayor (por ejemplo `1020` de builds previas con Launcher), Android no permitirá instalar la `1002` encima; en ese caso hay que subir `versionCode` en `app/build.gradle` (y el `TAG` del workflow) antes de compilar. La firma testkey debe mantenerse siempre.

## Tests y CI

- Local (Termux):
  - `:terminal-view:testDebugUnitTest`: **29 tests** (`ImePromptTextTest` 18 + `ImeImageAttachmentTest` 9 + `TerminalResizePolicyTest` 2), 0 fallos.
  - `:terminal-emulator:testDebugUnitTest`: **229 tests** (`KittyGraphicsTest`, `KittyPlacementLayerTest`, `DecSetTest` y suite oficial), 0 fallos.
  - Total local: **258 tests, 0 fallos**.
  - `:app:compileDebugJavaWithJavac` correcto con `-Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2`; la suite `:app:testDebugUnitTest` no corre en Termux/arm64 por el `aapt2` Linux x86_64.
- CI Linux (referencia histórica `714e216f`; los commits `c3a1f18f`, `9abc29c0`, `026474dc`, `e3441792` y `036ac161` aún no tienen run de CI propio):
  - Build push (`ime-opencode-official-kitty`): run `50519908403` — success (`apt-android-7` y `apt-android-5`).
  - Unit tests push: run `50519908367` — success (incluye `:app:testDebugUnitTest`).
- Cobertura nueva relevante:
  - `KittyGraphicsTest`: protocolo base del PR, splits de payload y `append` en tamaños arbitrarios 1..19/13 (incluye padding y datos tras padding), invalid base64 en trozos, etc.
  - `KittyPlacementLayerTest`: anclaje a fila al hacer scroll, borrado y limpieza de placements.
  - `DecSetTest`: `?2026h/l`, `DECRQM ?2026$p`, timeout y reset.
  - `ImeImageAttachmentTest`: MIME aceptados y alias, extensión por magic bytes PNG/JPEG/GIF/WebP/AVIF, fallback a MIME declarado, clasificación de archivos del selector (imágenes/PDF/SVG/vídeo con `rich_media`), saneado de nombres temporales, numeración independiente de chips `[Image N]`/`[PDF N]`/`[Video N]` y etiquetas `[SVG: nombre]`.
  - `ImePromptTextTest`: añade 2 tests de forma de prompt/footer/borde para Build, Plan, Jailbreak, Shell, agentes personalizados, popup y transcripción; total 17 tests en la clase; `036ac161` añade `caretAtConsumedTrailingSpaceOnFullRowStaysAfterSpace` (18 en total).
  - `TerminalResizePolicyTest`: cubre `shouldPanBottomOnShrink` y `bottomPanOffsetPx` (2 tests).

## Dispositivo de pruebas

| Campo | Valor |
|---|---|
| Modelo | POCO `2602BPC18G` (`dash_global`) |
| Android | 17 / API 37 |
| Pantalla | 1280×2772, densidad 520 |
| Grid PTY | 60 columnas × 30 filas con teclado visible |
| Gboard | `com.google.android.inputmethod.latin` `18.6.11.1002251336-release-arm64-v8a` |
| OpenCode | `2.5.1-3` en la base histórica; entorno actual validado `2.6.7` |
| ADB de pruebas | `192.168.1.218:32877` (inalámbrico; puede desconectarse) |

## Pruebas reales y mediciones

### Validación funcional IME/dashboard (base histórica y port)

- Instalación sobre Termux Launcher `1.3.0` (`versionCode 1020`, misma testkey) en la línea histórica: actualización correcta, hash exacto, datos conservados.
- `/models`: escribir `/models` con Gboard, Enter → diálogo `Select model` con campo `Search` vacío; escribir `de` muestra `de` en el campo y sugerencias normales (no `modelsde` ni texto del prompt). Escape cierra el diálogo y el prompt queda vacío.
- Placeholder y escritura Gboard: activo con `isPromptPlaceholderLine`/`mHiddenPromptUi`.
- Dashboard/overlay/arranque directo, pegado compacto `[Pasted ~N lines]`, borrado atómico y expansión de tokens: cubiertos por tests y validados en la línea de referencia anterior; el bloque IME se mantiene en `817d3e81` sobre el renderer oficial y compila/pasa CI en esta línea. El usuario confirmó la mejora de rendimiento de imágenes/scroll tras `714e216f`.

### Kitty y rendimiento (`ime-opencode-official-kitty`)

- Sesión de prueba con **30 PNG 1920×1080** mostrados en 10 tandas de 3 mediante Kitty; renderizado correcto sin imágenes negras ni pérdidas.
- `gfxinfo` sintético (build previa a la capa de placements/cachés):
  - Pasada 1: 88 frames, 9,09 % janky, p50 7 ms, p90 15 ms, p99 16 ms, GPU 3–4 ms, `High input latency` 66.
  - Pasada 2: 118 frames, 0 % janky, p50 6 ms, p90 8 ms, p99 10 ms, GPU 3–4 ms.
- Captura real con dedo (90 s, `a833ed3`, antes del fast path base64; `diag_real_scroll.mp4` + `dumpsys`):
  - 1560 frames, 31 janky (**1,99 %**), legacy jank 114 (7,31 %).
  - p50 6 ms, p90 9 ms, p95 10 ms, p99 14 ms, máximo ~20 ms; GPU p50 2 ms / p99 4 ms.
  - `High input latency`: **1122**; `Slow UI thread`: 21; `Slow issue draw commands`: 12; `Missed Vsync`: 5.
  - Memoria: PSS total ~126 MB, Native Heap ~30 MB, Dalvik ~15 MB, GL mtrack ~17 MB, GPU caches ~8 MB.
  - Logcat sin crashes, `FATAL EXCEPTION`, ANR ni errores Kitty; sin regresiones de teclado/IME.
- Diagnóstico: el render por frame ya era rápido; el tirón restante al aparecer varias imágenes simultáneas venía del coste de recibir/parsear los payloads Kitty en el hilo principal (miles de comandos APC chunked de OpenTUI con base64 decodificado carácter a carácter y sincronizado).
- Mejora `714e216f` (benchmark local JVM, 2 097 152 caracteres base64 → 1,5 MB decodificados):
  - camino por carácter: **51,2 ms** (~31 MB/s decodificados);
  - `readImageBytes` en bloque: **2,5 ms** (~635 MB/s decodificados);
  - ganancia **~20×** en la decodificación.
- **Validación del usuario tras instalar `714e216f`:** «mejoró significativamente» en la primera carga de varias imágenes y scroll.

### Adjuntos de imágenes (`c3a1f18f`)

- **Validación inicial del usuario:** con la APK `0.118.3+ime-image-wip` instalada, una captura pegada desde el portapapeles/Gboard aparece en OpenCode como adjunto `[Image 1]` y queda respaldada por el archivo temporal `/data/user/0/com.termux/cache/opencode-paste/pasted-1797713997839-2.jpg`; el prompt no recibe Base64.
- Pendiente de matriz completa en dispositivo: pegado de texto normal tras el cambio, composición/acentos/emoji y posición del cursor, varias imágenes si Gboard ofrece multiselección, formatos no soportados y límites de 20 MB.

### Selector de archivos y PDF (`9abc29c0`)

- **Validación del usuario:** desde la opción «Adjuntar archivos…» del menú More se seleccionó `User_guide.pdf`; Termux lo copió a `/data/user/0/com.termux/cache/opencode-paste/User_guide.pdf` (2.634.853 bytes, SHA-256 `6db96e93a97146cb642a0322f4c2217b03fb1c7589f21af93bca7c351f158c9f`, PDF 1.4 de 10 páginas, sin contraseña) y OpenCode mostró el chip `[PDF 1]`.
- El modelo activo (DeepSeek V4.1 Flash) no acepta entrada PDF y OpenCode mostró `ERROR: Cannot read "User_guide.pdf" (this model does not support pdf input)`. El archivo sí quedó accesible en la ruta temporal y su texto se pudo extraer por Python/pypdf (primera página: «Welcome Guide | PFD tools for productive people | www.ilovepdf.com»). Hace falta un modelo con modalidad PDF para enviarlo como adjunto al modelo.
- Pendiente de probar en dispositivo: archivos incompatibles (p. ej. `.docx`/`.zip`) y >20 MB usando ruta real Android, selección mixta, multiselección, vídeo/SVG y proveedores en nube sin ruta (deben avisar y omitirse).

### Detección de prompt para cualquier agente y scripts del dashboard (`026474dc`)

- **Tests JVM:** `ImePromptTextTest` cubre footer/borde para Build, Plan, Jailbreak, Shell y agentes personalizados, footer aún vacío con fallback `╹▀▀…`, popup, transcripción y límites; `:terminal-view` 26/26.
- **Fallo corregido:** el detector anterior exigía `Build` o `esc ` en el footer. Con Jailbreak/Plan u otro agente el prompt se consideraba oculto: no se limpiaba el espejo al enviar y al cambiar de pestaña con el mismo agente quedaba el texto de la sesión anterior. La validación estructural elimina esa dependencia.
- **Scripts del dashboard (`extras/termux-home/`):**
  - `termux-home.sh` cachea batería/IP con lock `status.refresh.lock`, un solo refresco y `TERMUX_HOME_STATUS_TIMEOUT=30` (evita 4 llamadas duplicadas y `Connection refused` de Termux:API); prueba aislada 30/30 y refresco real en 3 s (`battery=37`, `ip=192.168.1.68`).
  - El prompt `PS1` envuelve las secuencias ANSI en `\[...\]`; prueba en PTY: antes de la corrección al pulsar ↑/↓ quedaban restos del borrador anterior, después Readline redibuja desde la columna del prompt y reemplaza la línea limpiamente.

### Rediseño del drawer nativo (`e3441792`)

- **Problema observado en captura del usuario:** el drawer de 240dp tenía solo un engranaje suelto, la sesión se partía en 3 líneas (`▸ [1] ● Dashboard` + ruta/título mezclados), usaba fondo negro plano y los botones inferiores `Actualizar`/`Comandos` quedaban truncados (`Actuali…`, `Coman…`) en una fila de tres.
- **Cambios:** ancho de 300dp, fondo `ui_drawer_bg` con esquinas derechas redondeadas (24dp) y sombra, cabecera `◆ TERMUX` / `Panel rápido` con botón de ajustes de 44dp, etiquetas `SESIONES`/`ACCIONES`, fila de sesión con índice mauve, título en una línea con elipsis, punto de estado y detalle (`~` en teal · título) en una línea, y acciones en rejilla de dos columnas (`Teclado`, `Nueva sesión`, `Inicio`, `Actualizar`) más `Comandos` a ancho completo. Paleta Catppuccin Mocha en `values-night` y Latte en `values`.
- **Verificación:** `:app:compileDebugJavaWithJavac` y `:app:assembleDebug` correctos; APK `0.118.3+drawer-wip` verificado con badging, firma, recursos `ui_drawer_*`/layout y librerías arm64 idénticas a la build previa. Incluido en la build `resume-ime-wip` validada por el usuario en dispositivo el 2026-12-24.

### Filas en blanco tras reposo y sugerencias IME al final del renglón (`036ac161`)

- **Capturas del usuario:** (1) al bloquear/apagar la pantalla y volver a Termux, el TUI de OpenCode solo mostraba la fila de pestañas y la línea de estado/prompt; el resto de filas quedaba negro; (2) al escribir hasta el último carácter de un renglón, Gboard seguía sugiriendo formas de la misma palabra (`queda / quedan / quedarán`) en vez de predicciones de la palabra siguiente.
- **Causa 1:** `TerminalRowCache` marcaba una fila como `valid` pero HWUI puede descartar el display list de un `RenderNode` al liberar recursos gráficos (pantalla apagada/activity detenida). `canvas.drawRenderNode(slot.node)` no dibujaba nada para esas filas hasta que el contenido cambiaba; por eso solo se veían las filas que se re-grababan. **Fix:** incluir `!slot.node.hasDisplayList()` en la condición `changed` para volver a grabar la fila.
- **Causa 2:** con el prompt llenando exactamente el ancho (p. ej. 43 columnas), el `wrap()` de OpenCode consume el espacio final que provoca el salto. El caret del terminal queda en la celda del final de la fila tanto antes como después del espacio consumido; `visualColumnToOffset()` devolvía el offset anterior al espacio y `syncCursorFromPromptCaret()` movía la selección del espejo de 44 a 43, por lo que Gboard veía el cursor aún dentro de la palabra anterior. **Fix:** `ImePromptText.caretOffsetAtVisualColumn()` conserva el offset preferido si cae dentro de espacios finales consumidos al final de la última fila; `TerminalView` lo usa en `syncCursorFromPromptCaret()`, `verifyExpectedCaret()` y el toque.
- **Verificación:** test JVM `caretAtConsumedTrailingSpaceOnFullRowStaysAfterSpace` añadido a `ImePromptTextTest`; `:terminal-view:testDebugUnitTest` 27/27, `:terminal-emulator:testDebugUnitTest` 229/229 (256 totales), APK `0.118.3+resume-ime-wip` compilado/verificado con firma, libs nativas y marcadores `caretOffsetAtVisualColumn`/`hasDisplayList`. **Validación del usuario (2026-12-24, OpenCode 2.6.7):** «funcionó todo perfecto»; confirmadas ambas correcciones (filas completas tras reposo y sugerencias de la palabra siguiente al completar el renglón).

### Transiciones de teclado al mostrar/ocultar (`12eb67dc`, parche 0009)

- **Mecanismo general:** `TermuxActivityRootView` mantiene `decorFitsSystemWindows=true`, flags legacy `LAYOUT_STABLE|LAYOUT_FULLSCREEN|LAYOUT_HIDE_NAVIGATION` y un `OnApplyWindowInsetsListener` de content (sin ningún `WindowInsetsAnimation.Callback`, que reactivaba el peek predictivo en Android 17). El padding IME se anima con el `Choreographer` propio siguiendo la superficie del teclado (mostrar 206 ms ease-out cuadrático; ocultar 310 ms ease-out cúbico) y cada cambio de padding notifica el overlap IME a `TerminalView` (`setImeOverlapPx`).
- **OpenCode / pantalla alternativa (`mUseTextInputType && isAlternateBufferActive()`):** el PTY **no se redimensiona** al mostrar/ocultar el teclado; conserva la altura completa (51 filas) y la cuadrícula se dibuja desplazada hacia arriba por el overlap IME (`-mImeOverlapPx`). El teclado y la barra de teclas extra se mueven con el padding y el contenido los acompaña como un pan puro: sin SIGWINCH, sin reflow de OpenCode, sin captura de bitmap, sin snapshot ni crossfade y sin hueco de fondo. El mapeo de toques, selección, handles, URLs y clics de ratón suma el mismo desplazamiento para seguir dando la fila correcta del grid completo.
- **Buffer normal (dashboard/shell):** se captura el frame visible a un bitmap (`mImeSnapshot`) y se analiza su fondo dominante y la última fila de contenido. Al mostrar, el snapshot se desplaza con la animación y la última línea queda alineada con la rejilla corta, con crossfade (~110 ms) cuando termina la animación. Al ocultar, el resize del PTY se hace al 15 % de la animación, la salida se contabiliza solo tras ese resize, el grid nuevo se desplaza alineado con el snapshot viejo (`-(1-progreso)*offset`) y el crossfade empieza en cuanto hay resize (si no hay salida del programa) o cuando la salida se asienta; el hueco se rellena con el color de fondo dominante. El fundido ya no espera 390 ms ni 1,2 s.
- **Temporización/rendimiento:** en OpenCode no hay bitmap de ~11 MB ni render de snapshot por transición; el coste por frame durante la animación es un `invalidate()` y el pan de una cuadrícula ya cacheada (51 filas). Se eliminó además un `drawColor` redundante por frame en el camino con offset. En buffer normal las transiciones siguen siendo puntuales (dashboard) y usan `postOnAnimation` (~120 Hz) para el fade.
- **Cambio de sesión:** al cambiar de sesión se prepara el modo OpenCode antes de `attachSession` (`prepareOpencodeInputTypeForSession`): se usa el caché por sesión y la señal síncrona `isAlternateBufferActive()`; una sesión de pantalla completa sin caché se trata provisionalmente como OpenCode hasta el sondeo inmediato. Durante `attachSession()` (`mEmulator` aún null), `isAltFullRowsMode()` resuelve el emulador desde `mTermSession`, de modo que la primera medida ya calcula 51 filas y no envía SIGWINCH; así no hay resize/reflow ni parpadeo al volver con el teclado visible, ni queda el layout cortado.
- **Diálogos emergentes con teclado visible:** `getAltPanOffsetY()` calcula el pan a partir del cursor del emulador cuando `isCursorEnabled()` y la fila del cursor está por encima de la ventana inferior (`cursorRow - 3` con clamp a las filas ocultas disponibles); así los Select de OpenCode (`/models`, `/usage`, etc., con campo de búsqueda enfocado arriba) quedan visibles y escribibles con Gboard, mientras el resto del tiempo se mantiene el anclaje inferior. Todas las conversiones de toque/selección usan el mismo desplazamiento real (`getAltPanShiftPx()`).
- **Barra de pestañas, estado y sesión nueva:** con teclado visible se fija la fila 0 (pestañas) arriba y la última fila (estado) abajo; la banda intermedia se desplaza. Si el cursor está en un prompt centrado verticalmente (sesión nueva, sin historial), la banda conserva la proporción vertical del cursor en lugar de anclarlo al fondo, evitando el hueco descompensado. Los toques sobre las filas fijadas se mapean a sus filas reales.
- **Toasts flotantes genéricos:** `ensureAltTopOverlayDetected()` analiza la cuadrícula (cacheado por actualización de pantalla, no por frame) y detecta cualquier toast de OpenCode como un bloque de fondo elevado anclado a la fila 1 y al margen derecho; el color elevado se deduce de la fila del prompt (sin hardcodear tema) y no depende del texto, variante, ancho ni altura. Las filas detectadas se fijan bajo la pestaña superior y sus toques se mapean al toast.
- **Validación en dispositivo:** grabaciones de pantalla + `logcat` en OpenCode y dashboard. El usuario confirmó en `33ceca72` el pan de OpenCode, en `4d8281ab` el cambio de sesión, en `85d7e78e` los diálogos emergentes y en `1404cafa`/`0f878ceb` la barra de pestañas, sesión nueva y toasts: «hasta ahora todo funciona bien».

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente/false por defecto. La build final no incluye logs `ImeAnim` ni escritura de `.ime_probe`.
- `log_level = 1` (Normal) → `Logger.logDebug("opencode foreground=...")` no se emite.
- Los logs compilados permanecen desactivados por defecto, útiles para diagnóstico futuro.

## Riesgos residuales y notas

- **Kitty oficial en evolución:** el PR `#5238` sigue abierto. Un commit nuevo del PR puede cambiar `KittyImage`/`TerminalBitmap`/`TerminalEmulator`; actualizar el parche 0001 desde el PR y reaplicar 0002 con `--3way` según [UPSTREAM_UPDATE_PLAYBOOK.md](UPSTREAM_UPDATE_PLAYBOOK.md). Si se fusiona en `master`, omitir 0001 y adaptar 0002.
- **Capa de placements:** asume que OpenTUI coloca con `i`, `c` y `r` explícitos; los placements sin esa rejilla caen al camino de celdas del PR. `X`/`Y` subcelda y `U` placeholders Unicode no están soportados (se ignoran como en el PR). El hold `DECSET 2026` tiene timeout de 150 ms para no congelar la pantalla si el cliente no resetea.
- **Caché de imágenes:** la huella de contenido es FNV muestreada (32×128 bytes) + longitud/dimensiones; colisión prácticamente despreciable para fotos, pero si se manipulara maliciosamente podría reutilizar un bitmap equivocado. Límite 12 entradas / 32 MiB; `mKittyImages` 32 imágenes / 32 MiB. Los workers son daemon (1–2 hilos) y las decodificaciones pendientes se invalidan con `clear()`.
- **Caché de filas:** solo API ≥ 29 con canvas hardware (`RenderNode`); en versiones anteriores usa el render directo oficial. Las filas con celdas Sixel/iTerm (`mHasTerminalBitmap`) se regraban cada frame. Desde `036ac161` también se re-graba cualquier fila cuyo `RenderNode.hasDisplayList()` sea falso (HWUI descarta display lists al liberar recursos gráficos, p. ej. en reposo).
- **Geometría del prompt IME:** asume `startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`. La forma se detecta por prefijo box-drawing, footer con contenido desde columna 5 o borde inferior `▀`/`▄` (cualquier agente); revisar si OpenCode cambia la UI.
- **Word wrap y pegado compacto:** replican el comportamiento actual de OpenCode 2.x (`[Pasted ~N lines] `, `prompt.paste=compact`, extmark atómico, expansión al repetir pegado/toque). Actualizar `ImePromptText`/`TerminalInputConnection` si OpenCode cambia token o segmentación Unicode. Un espacio final consumido por el wrap en el límite exacto del renglón se conserva en el espejo con `caretOffsetAtVisualColumn()`; si cambia el algoritmo de wrap de OpenCode, revisar ese helper y su test.
- **Reconstrucción multilínea:** heurística; se rechaza cuando el prompt toca el borde superior o el contenido es ambiguo, prefiriendo resync/reset.
- **Placeholder en inglés:** actualizar `ImePromptText.isPromptPlaceholderLine` si se localiza o cambia.
- **Adjuntos de imágenes:** el camino Gboard requiere Android 7.1+ (`commitContent`) y que Gboard ofrezca la imagen; solo se aceptan `png/jpeg/gif/webp/avif` (HEIC u otros se ignoran sin cambiar el pegado actual). Límites de OpenCode por paste: 20 MB y 32 rutas; si se superan se separan lotes o se descarta. Los temporales viven en `cache/opencode-paste/` y se podan a los 7 días (los `.part` a la hora). La etiqueta del espejo se predice y el resync existente corrige si OpenCode cambia el contador. La selección múltiple real de Gboard y la composición activa al adjuntar deben verificarse tras actualizaciones de Gboard/OpenCode.
- **Selector de archivos y rutas reales:** compatibles ≤20 MB se copian a `cache/opencode-paste/` (nombre saneado sin espacios); incompatibles o >20 MB no se copian y se resuelven a ruta real Android (ExternalStorage/Downloads/MediaStore/TermuxDocuments/`_data`). Proveedores en nube sin ruta real se omiten con toast. El pegado de rutas visibles usa un bracketed paste por ruta con 250 ms de espera; rutas extremadamente largas (>150 caracteres) pueden activar la compactación normal de OpenCode. El PDF/vídeo/imagen/audio requiere que el modelo declare esa modalidad; OpenCode reemplaza el adjunto por un error de texto si no la soporta (caso observado con PDF y DeepSeek V4.1 Flash).
- **versionCode/firma:** respetar `1002` y testkey; una instalación previa con `versionCode` mayor exige subir el nuestro antes de instalar encima.
