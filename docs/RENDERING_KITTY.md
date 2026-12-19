# Renderizado Kitty y cache de filas (port desde Termux Launcher)

## Origen y estrategia híbrida

El port procede de `PickleHik3/termux-launcher` **v1.3.0**, commit de release `67794593008a8b4e6cac1274085aaeb9347d1976` (GPL-3.0-only), fork de `Termux-Monet/termux-monet` (que a su vez deriva de `termux/termux-app`), en concreto de sus módulos:

- `terminal-emulator/src/main`
- `terminal-view/src/main` (incluidos sus recursos `res/`)

La fuente original del **protocolo** Kitty es `kovidgoyal/kitty` (GPL-3.0-only): `kitty/graphics.c` y la especificación pública del protocolo. Termux Launcher escribió la implementación Java/Android original de esas clases y adaptó directamente de kitty `KittyCursorTrail.java` (de `kitty/cursor_trail.c`) y el manejo de animaciones de `KittyImageStore.java` (siguiendo `graphics.c`); el resto de clases Java son implementación propia de Termux Launcher basada en el protocolo. Los detalles y commits están en [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md).

Al portar inicialmente se sustituyeron los módulos equivalentes de `termux/termux-app` (base con Sixel/TIFF) y se volvió a aplicar encima el parche IME/Gboard propio, más los ajustes de compatibilidad con la app Termux estándar. En el rebase a `e2b18af` se conservaron los fixes upstream aplicables descritos en la sección de compatibilidad.

**Estrategia híbrida:** el renderer vive vendorizado en nuestro fork (no hay dependencia de compilación ni de ejecución con Termux Launcher) y se mantiene como código propio derivado, con atribución GPLv3. No se reemplaza a ciegas en cada actualización: los cambios nuevos de `termux/termux-app` se revisan para descartar los que ya cubre nuestro renderer y portar solo los aplicables, y la migración de piezas hacia el renderer oficial de Termux se hará de forma incremental sin perder Kitty, animaciones, placeholders ni cache de filas.

## Por qué acelera las fotos

1. **Protocolo Kitty graphics completo**:
   - `KittyGraphicsProtocol`, `KittyImageStore`, `KittyPlacement`, `KittyImagePlaceholder`, `KittyUnicodePlaceholder`, `KittyLayerPainter`.
   - Soporta PNG y RGB/RGBA crudo, compresión zlib, transferencia por chunks, imágenes almacenadas por ID/número, placements con recorte, escalado, offsets subcelda y z-index, placeholders Unicode, borrado y animaciones/GIF.
   - Límite de almacén acotado (32 MiB / 256 imágenes según el diseño de Termux Launcher) y decodificación/escalado fuera del hilo principal.
   - También conserva Sixel e iTerm inline images (`TerminalSixel`, `ITermImage`, `TerminalBitmap`).

2. **OpenCode/OpenTUI elige Kitty en `protocol="auto"`**:
   - La lógica de selección de OpenTUI prioriza `kitty_graphics` sobre `sixel` (y `blocks` si no hay gráficos).
   - Con Termux Launcher/este port, OpenCode manda las imágenes una vez al `KittyImageStore` y las dibuja como placements; ya no redibuja grandes bitmaps Sixel en cada frame de scroll.
   - El visor a pantalla completa (`viewer.tsx`, `protocol="auto"`) sigue usando Kitty/Sixel a resolución completa.

3. **Renderer cacheado**:
   - `TerminalRenderer` incluye `RowRenderCache`, `ScrollRenderCache`, `TerminalRowNodes` (nodos de fila cacheados con hardware acceleration en API ≥ 29), `SymbolGlyphCache` y seguimiento de generaciones de imagen/placement.
   - Las filas de texto sin cambios se reproducen desde caché; las filas con imágenes solo se vuelven a grabar cuando cambia la generación de la imagen o su placement.
   - `KittyLayerPainter` dibuja las capas Kitty por debajo/encima del texto.
   - Extras del renderer: shaping de fuentes/ligaduras, cajas de dibujo, text sizing (OSC 66), hipervínculos, cursor trail, etc. (no necesarios para las fotos, pero vienen con el mismo módulo).

## Compatibilidad añadida en nuestra app Termux estándar

La app Termux original (no el launcher de Termux Launcher) necesitó estos ajustes para compilar y funcionar con los módulos nuevos:

- `TerminalView`:
  - se re-aplicó nuestro bloque IME/Gboard completo (`TerminalInputConnection`, `ImePromptText`, resync con cursor real del emulador, toque con clic nativo, historial, placeholder, `mHiddenPromptUi` para diálogos de búsqueda, pegado compacto atómico y expansión de tokens);
  - wrappers de compatibilidad `setTypeface(Typeface)` y `requestAutoFillUsername()` / `requestAutoFillPassword()`;
  - `onPasteRequest(TerminalView)` en `TermuxTerminalViewClient` redirige a `doPaste()`/`pasteText()` para que el pegado pase por el espejo IME.
- `TerminalBuffer`: se añadió `getScreenRowText(int)` para que el espejo IME lea las filas renderizadas y se extendió el almacenamiento Sixel/bitmap con `setSixelRect(int, long, Rect)` reutilizable para el batching de celdas contiguas.
- `TerminalBitmap`: se conserva la detección y decodificación TIFF del upstream (`TiffImage.java`) mediante `decodeByteArray(...)`.
- `TerminalRenderer`: se adaptaron el dibujo agrupado de celdas bitmap (`drawBitmapRun()`) y los overlays de selección/cursor (`drawBitmapOverlayRange()`) y se recalcula el nodo de imágenes cuando cambia el cursor o la selección.
- `TermuxTerminalSessionClientBase`: se eliminaron los `@Override hasLogLevelDebug()`/`hasLogLevelVerbose()` porque la interfaz `TerminalSessionClient` de Termux Launcher ya no los declara.
- `app/build.gradle`: `versionCode 1002`, `versionName "0.118.3"`.
- Recursos y clases de la app para el dashboard/inicio rápido: `TermuxActivity`, `TermuxSessionsListViewController`, `TermuxTerminalExtraKeys`, `ExtraKeysConstants`, `TermuxPropertyConstants`, `TermuxSharedProperties`, layout `activity_termux.xml`, `item_terminal_sessions_list.xml`, iconos y estilos/temas (`values/`, `values-night/`).
- Tests adaptados al módulo nuevo:
  - `KeyHandlerTest` espera `\033[32~` para `KEYCODE_SYSRQ` (comportamiento de Termux Launcher);
  - `OperatingSystemControlTest` usa un payload de 35000 bytes fijo (la constante upstream cambió);
  - `TerminalTestCase` pasa `boldWithBright=false` al constructor de `TerminalEmulator`.
- **TIFF conservado:** se restauró `TiffImage.java` del upstream `e2b18af` y se conectó en `TerminalBitmap.decodeByteArray(...)`, por lo que no se pierde el soporte TIFF que Termux añadió en `29e2f153` (y sus llamadas de decodificación usan `decodeByteArray`).
- **Fixes upstream de bitmaps adaptados en el rebase a `e2b18af`:**
  - `8f175af` (dibujar texto a la izquierda de un bitmap): ya estaba cubierto por el renderer de Termux Launcher, que separa el pase de glifos y el de imágenes y vacía el run de texto antes de una celda bitmap; no se duplicó.
  - `b9b45eb` (agrupar celdas bitmap contiguas de la misma fila): se adaptó al renderer de Launcher con `drawBitmapRun()` y `TerminalBuffer.setSixelRect(..., Rect)` reutilizable.
  - `e2b18af` (overlays semitransparentes de selección/cursor sobre celdas bitmap): se portó `drawBitmapOverlayRange()` a los dos caminos del renderer (directo y cacheado) y se recalcula el nodo de imágenes cuando cambia el cursor o la selección.

## Compatibilidad de actualización

- Termux Launcher edición `com.termux` usó `versionCode 1020` y la misma testkey pública que nuestra build. Esta línea de nuestro fork mantiene `versionCode 1002` como referencia de pruebas (con `versionName 0.118.3`).
- Si en tu dispositivo está instalada una build con `versionCode` mayor (por ejemplo `1020`), Android no permitirá instalar la `1002` encima; sube `versionCode` en `app/build.gradle` (y el `TAG` del workflow) antes de compilar, sin cambiar la firma testkey.
- Si Termux Launcher sube de versión/`versionCode` en el futuro, hay que actualizar nuestros módulos y subir el `versionCode` como mínimo al suyo si se quiere actualizar encima de esa build.

## Cómo actualizar el renderer (flujo híbrido)

1. Actualizar `termux/termux-app` a la base nueva y ver si cambiaron `terminal-emulator`/`terminal-view`. Para cada commit nuevo de upstream, comprobar si el renderer de Launcher ya lo cubre (como `8f175af`), si necesita una adaptación (como `b9b45eb`/`e2b18af`) o si es exclusivo del renderer antiguo.
2. Si una mejora de Termux Launcher/kitty es realmente necesaria, obtener el commit exacto, portar solo la pieza y anotar el commit/atribución en `THIRD_PARTY_NOTICES.md`; no reemplazar los módulos completos a ciegas.
3. Mantener el bloque IME de nuestra rama privada `ime-opencode-suggestions` (ver [ARCHITECTURE.md](ARCHITECTURE.md)), el dashboard y los ajustes de compatibilidad; los conflictos suelen concentrarse en `TerminalView`, `TerminalBuffer`, `TerminalBitmap`, `TerminalRenderer` y los clientes de la app.
4. Ejecutar tests locales/CI y la matriz de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), incluyendo la prueba de `/models` con barra `Search`, la visualización de thumbnails con muchas fotos y TIFF si se toca `TerminalBitmap`.

## Atribución y licencia

Código portado de `https://github.com/PickleHik3/termux-launcher` (tag `v1.3.0`, commit `67794593008a8b4e6cac1274085aaeb9347d1976`, GPL-3.0-only), derivado a su vez de `termux/termux-app` y `Termux-Monet/termux-monet` (GPL-3.0-only). Las adaptaciones de `kovidgoyal/kitty` (GPL-3.0-only) se detallan en [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md). Este proyecto y los parches derivados se distribuyen bajo GPL-3.0-only; consulta [`../LICENSE.md`](../LICENSE.md), [`../LICENSE`](../LICENSE) y las licencias adicionales en [`../licenses/`](../licenses/).
