# Snapshot de referencia validado

## Repositorio, rama y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64` (público de documentación/parches: `rudiel1997/termux-opencode-ime-patch`).
- Rama activa: `ime-opencode-official-kitty`.
- Commit de referencia: `c3a1f18f8e9fa2a66936d4d2d4dcda7358ada27e` (`feat(ime): attach clipboard images via OpenCode local paste`).
- Tags de referencia:
  - `good/ime-kitty-official-1002-c3a1f18` → `c3a1f18f` (esta línea, renderer oficial + PR `#5238` + IME/Gboard/dashboard + adjuntos de imágenes).
  - `good/ime-kitty-official-1002-714e216` → `714e216f` (referencia base previa a adjuntos de imágenes, preservada).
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
- Parches contra `e2b18af` (aplican en orden y reproducen exactamente el árbol `c3a1f18f`):
  - `patches/0001-termux-kitty-graphics-pr5238.patch` (6 archivos, +3440/−45): base Kitty del PR `#5238`.
  - `patches/0002-termux-ime-dashboard-official.patch` (37 archivos, +5285/−52): capas propias de renderizado/rendimiento, IME/Gboard, correcciones de teclas extra y dashboard.
  - `patches/0003-ci-official-kitty-build.patch` (2 archivos, +27/−0): workflows `debug_build.yml` y `run_tests.yml`.
  - `patches/0004-termux-ime-image-attachments.patch` (7 archivos, +778/−11): `Api25ImageContent`, `ImagePasteBridge`, `ImeImageAttachment`, enganche en `TerminalView`/clientes de pegado y `ImeImageAttachmentTest`.
- Scripts opcionales de dashboard de shell: `extras/termux-home/`.

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1002-image-paste-wip-arm64.apk` |
| SHA-256 | `34924ea024791070203788b2e30ed17ed8b0104262052b554916ba802a2bdee5` |
| Tamaño | `38,917,222` bytes |
| package | `com.termux` |
| versionCode | `1002` |
| versionName | `0.118.3+ime-image-wip` |
| ABI | `arm64-v8a` (única en `lib/`) |
| Firma | v2 verificada (certificado testkey; empaquetado debug de Termux) |
| Certificado SHA-256 | `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Firma | testkey pública de Termux (`testkey_untrusted.jks`) |
| Código en DEX | `isPromptPlaceholderLine`, `mHiddenPromptUi`, `findPastedTokens`, `openDashboardSession`, `KittyImageCache`, `KittyPlacement`, `TerminalRowCache`, `readImageBytes`, `ImeImageAttachment`, `ImagePasteBridge`, `Api25ImageContent` presentes |
| Actividad de inicio | `com.termux.app.TermuxActivity` (sin Termux Launcher) |
| Draft release de prueba | no usado en esta build local (el run de CI histórico es de `714e216f`) |
| Copia de respaldo | `/data/data/com.termux/files/home/backups/termux-ime-opencode-1002-image-paste-wip-arm64.apk` |

La APK anterior validada `termux-ime-opencode-1002-official-kitty-d537fc6-arm64.apk` y la referencia `714e216f` permanecen en `/data/data/com.termux/files/home/backups/`.

Build histórica preservada (Launcher, no tocar): `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk` y `backups/termux-ime-opencode-1002-GOOD-2522c98-arm64.apk`, SHA-256 `b32ba7dab7213c8bb5c405c93cb0134f50ccbf0a8306c8f1874b51745da5f1c3`.

> **Nota de versionCode:** esta línea mantiene `1002` como referencia de pruebas. Si en el dispositivo está instalada una build con `versionCode` mayor (por ejemplo `1020` de builds previas con Launcher), Android no permitirá instalar la `1002` encima; en ese caso hay que subir `versionCode` en `app/build.gradle` (y el `TAG` del workflow) antes de compilar. La firma testkey debe mantenerse siempre.

## Tests y CI

- Local (Termux):
  - `:terminal-view:testDebugUnitTest`: **21 tests** (`ImePromptTextTest` 15 + `ImeImageAttachmentTest` 6), 0 fallos.
  - `:terminal-emulator:testDebugUnitTest`: **229 tests** (`KittyGraphicsTest`, `KittyPlacementLayerTest`, `DecSetTest` y suite oficial), 0 fallos.
  - Total local: **250 tests, 0 fallos**.
  - `:app:compileDebugJavaWithJavac` correcto con `-Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2`; la suite `:app:testDebugUnitTest` no corre en Termux/arm64 por el `aapt2` Linux x86_64.
- CI Linux (referencia histórica `714e216f`; el commit `c3a1f18f` aún no tiene run de CI propio):
  - Build push (`ime-opencode-official-kitty`): run `50519908403` — success (`apt-android-7` y `apt-android-5`).
  - Unit tests push: run `50519908367` — success (incluye `:app:testDebugUnitTest`).
- Cobertura nueva relevante:
  - `KittyGraphicsTest`: protocolo base del PR, splits de payload y `append` en tamaños arbitrarios 1..19/13 (incluye padding y datos tras padding), invalid base64 en trozos, etc.
  - `KittyPlacementLayerTest`: anclaje a fila al hacer scroll, borrado y limpieza de placements.
  - `DecSetTest`: `?2026h/l`, `DECRQM ?2026$p`, timeout y reset.
  - `ImeImageAttachmentTest`: MIME aceptados y alias, extensión por magic bytes PNG/JPEG/GIF/WebP/AVIF, fallback a MIME declarado y numeración de chips `[Image N]`.

## Dispositivo de pruebas

| Campo | Valor |
|---|---|
| Modelo | POCO `2602BPC18G` (`dash_global`) |
| Android | 17 / API 37 |
| Pantalla | 1280×2772, densidad 520 |
| Grid PTY | 60 columnas × 30 filas con teclado visible |
| Gboard | `com.google.android.inputmethod.latin` `18.6.11.1002251336-release-arm64-v8a` |
| OpenCode | `2.5.1-3` en la base histórica; entorno actual del fork `2.6.4` |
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

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente/false por defecto.
- `log_level = 1` (Normal) → `Logger.logDebug("opencode foreground=...")` no se emite.
- Los logs compilados permanecen desactivados por defecto, útiles para diagnóstico futuro.

## Riesgos residuales y notas

- **Kitty oficial en evolución:** el PR `#5238` sigue abierto. Un commit nuevo del PR puede cambiar `KittyImage`/`TerminalBitmap`/`TerminalEmulator`; actualizar el parche 0001 desde el PR y reaplicar 0002 con `--3way` según [UPSTREAM_UPDATE_PLAYBOOK.md](UPSTREAM_UPDATE_PLAYBOOK.md). Si se fusiona en `master`, omitir 0001 y adaptar 0002.
- **Capa de placements:** asume que OpenTUI coloca con `i`, `c` y `r` explícitos; los placements sin esa rejilla caen al camino de celdas del PR. `X`/`Y` subcelda y `U` placeholders Unicode no están soportados (se ignoran como en el PR). El hold `DECSET 2026` tiene timeout de 150 ms para no congelar la pantalla si el cliente no resetea.
- **Caché de imágenes:** la huella de contenido es FNV muestreada (32×128 bytes) + longitud/dimensiones; colisión prácticamente despreciable para fotos, pero si se manipulara maliciosamente podría reutilizar un bitmap equivocado. Límite 12 entradas / 32 MiB; `mKittyImages` 32 imágenes / 32 MiB. Los workers son daemon (1–2 hilos) y las decodificaciones pendientes se invalidan con `clear()`.
- **Caché de filas:** solo API ≥ 29 con canvas hardware (`RenderNode`); en versiones anteriores usa el render directo oficial. Las filas con celdas Sixel/iTerm (`mHasTerminalBitmap`) se regraban cada frame.
- **Geometría del prompt IME:** asume `startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`. Revisar si OpenCode cambia la UI.
- **Word wrap y pegado compacto:** replican el comportamiento actual de OpenCode 2.x (`[Pasted ~N lines] `, `prompt.paste=compact`, extmark atómico, expansión al repetir pegado/toque). Actualizar `ImePromptText`/`TerminalInputConnection` si OpenCode cambia token o segmentación Unicode.
- **Reconstrucción multilínea:** heurística; se rechaza cuando el prompt toca el borde superior o el contenido es ambiguo, prefiriendo resync/reset.
- **Placeholder en inglés:** actualizar `ImePromptText.isPromptPlaceholderLine` si se localiza o cambia.
- **Adjuntos de imágenes:** el camino Gboard requiere Android 7.1+ (`commitContent`) y que Gboard ofrezca la imagen; solo se aceptan `png/jpeg/gif/webp/avif` (HEIC u otros se ignoran sin cambiar el pegado actual). Límites de OpenCode por paste: 20 MB y 32 rutas; si se superan se separan lotes o se descarta. Los temporales viven en `cache/opencode-paste/` y se podan a los 7 días (los `.part` a la hora). La etiqueta del espejo se predice y el resync existente corrige si OpenCode cambia el contador. La selección múltiple real de Gboard y la composición activa al adjuntar deben verificarse tras actualizaciones de Gboard/OpenCode.
- **versionCode/firma:** respetar `1002` y testkey; una instalación previa con `versionCode` mayor exige subir el nuestro antes de instalar encima.
