# Renderizado Kitty y cache de filas (port desde Termux Launcher)

## Origen

El port procede de `PickleHik3/termux-launcher` **v1.3.0**, commit de release `67794593008a8b4e6cac1274085aaeb9347d1976` (GPLv3), en concreto de sus módulos:

- `terminal-emulator/src/main`
- `terminal-view/src/main` (incluidos sus recursos `res/`)

En nuestra rama se sustituyeron los módulos equivalentes de `termux/termux-app` `29e2f153` y se volvió a aplicar encima el parche IME/Gboard propio, más pequeños ajustes de compatibilidad con la app Termux estándar.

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
  - se re-aplicó nuestro bloque IME/Gboard completo (`TerminalInputConnection`, `ImePromptText`, resync, toque, historial, placeholder, `mHiddenPromptUi` para diálogos de búsqueda);
  - wrappers de compatibilidad `setTypeface(Typeface)` y `requestAutoFillUsername()` / `requestAutoFillPassword()`;
  - `onPasteRequest(TerminalView)` en `TermuxTerminalViewClient` redirige a `doPaste()`/`pasteText()` para que el pegado pase por el espejo IME.
- `TerminalBuffer`: se añadió `getScreenRowText(int)` para que el espejo IME lea las filas renderizadas.
- `TermuxTerminalSessionClientBase`: se eliminaron los `@Override hasLogLevelDebug()`/`hasLogLevelVerbose()` porque la interfaz `TerminalSessionClient` de Termux Launcher ya no los declara.
- `app/build.gradle`: `versionCode 1020`.
- Tests adaptados al módulo nuevo:
  - `KeyHandlerTest` espera `\033[32~` para `KEYCODE_SYSRQ` (comportamiento de Termux Launcher);
  - `OperatingSystemControlTest` usa un payload de 35000 bytes fijo (la constante upstream cambió);
  - `TerminalTestCase` pasa `boldWithBright=false` al constructor de `TerminalEmulator`.
- Se perdió `TiffImage.java` del upstream `29e2f153` porque el módulo de Termux Launcher no lo incluye; si en el futuro se necesita TIFF, habrá que portarlo a `TerminalBitmap` del módulo Launcher.

## Compatibilidad de actualización

- Termux Launcher edición `com.termux` usa `versionCode 1020` y la misma testkey pública que nuestra build; por eso nuestro fork usa también `1020` y se instala encima conservando datos.
- Si el usuario instala Termux Launcher entre medias, su app reescribe `~/.termux/termux.properties` con claves `tool:` e iconos Nerd Font; al volver a nuestro Termux estándar hay que restaurar `extra-keys` y ejecutar `termux-reload-settings`.
- Si Termux Launcher sube de versión/`versionCode` en el futuro, hay que actualizar nuestros módulos y subir el `versionCode` como mínimo al suyo.

## Cómo actualizar el renderer

1. Obtener el tag nuevo de `PickleHik3/termux-launcher` y anotar su commit.
2. Reemplazar `terminal-emulator/src/main` y `terminal-view/src/main` por los del tag nuevo.
3. Volver a aplicar el bloque IME de nuestra rama privada `ime-opencode-suggestions` (ver [ARCHITECTURE.md](ARCHITECTURE.md)) y los ajustes de compatibilidad listados arriba; los conflictos se concentran en `TerminalView` (`onCreateInputConnection`, `onKeyDown`, `inputCodePoint`, `onScreenUpdated`, `sendMouseEventCode`, `onDetachedFromWindow`), `TerminalBuffer` y los clientes de la app.
4. Ejecutar tests locales/CI y la matriz de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), incluyendo la prueba de `/models` con barra `Search` y la visualización de thumbnails con muchas fotos.

## Atribución y licencia

Código portado de `https://github.com/PickleHik3/termux-launcher` (tag `v1.3.0`, commit `67794593008a8b4e6cac1274085aaeb9347d1976`), publicado bajo GPLv3. Este proyecto y los parches derivados se distribuyen bajo GPLv3; consulta [`../LICENSE.md`](../LICENSE.md).
