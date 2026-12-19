# Base Sixel, Kitty y rendimiento de imágenes en OpenCode

## 1. Sixel y Kitty en Termux

El soporte Sixel ya está en el `master` oficial de `termux/termux-app` (`e2b18af`):

- `terminal-emulator/src/main/java/com/termux/terminal/TerminalSixel.java`
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBitmap.java` (con decodificación TIFF añadida en `29e2f153`, conservada vía `TiffImage.java`/`decodeByteArray`)
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java` (`sixelStart`/`sixelEnd`/`getSixelBitmap`/`getSixelRect`)
- `terminal-view/src/main/java/com/termux/view/TerminalRenderer.java`

Esta línea añade encima:

1. `patches/0001-termux-kitty-graphics-pr5238.patch`: el PR oficial [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) de Kota Matsumoto (`@kotamat`) con el parser/decoder Kitty graphics `APC _G` (`KittyImage`, `TerminalBitmap`, `TerminalBuffer`, `TerminalEmulator`), sin tocar Sixel/iTerm/TIFF.
2. `patches/0002-termux-ime-dashboard-official.patch`: nuestra capa sobre el renderer oficial —placements anclados a filas (`KittyPlacement`), `KittyImageCache` + workers asíncronos, base64 en bloque, `TerminalRowCache` con `RenderNode`, drenaje PTY por lotes y `DECSET 2026`— más IME/Gboard y dashboard.

Con eso OpenCode/OpenTUI detecta `kitty_graphics` y lo usa para las fotos, sin depender de Termux Launcher ni de su renderer portado. Ver [RENDERING_KITTY.md](RENDERING_KITTY.md).

## 2. Por qué Kitty mejora las fotos en OpenCode

OpenTUI (`protocol="auto"`) elige el protocolo de imagen en este orden: `kitty_graphics` → `sixel` → `blocks`. En una build de Termux que solo tiene Sixel:

- cada thumbnail inline se dibujaba como bitmap Sixel completo;
- en una sesión con muchas fotos, hacer scroll redibuja muchos bitmaps y satura el hilo de UI de `com.termux`;
- el visor a pantalla completa sí conviene dejarlo en `auto` (Sixel/Kitty a resolución completa).

Con Kitty + nuestra capa:

- cada imagen se transmite una vez y se decodifica una sola vez en workers; la caché por contenido reconoce la misma imagen aunque OpenTUI la retransmita con nuevos `imageId` al cambiar orden/visibilidad;
- las colocaciones viven como capa anclada a la fila, así los espacios/limpiezas de celdas de OpenTUI no borran ni pestañean la imagen;
- las filas de texto se cachean con `RenderNode` y el PTY se drena por lotes; el parseo base64 va en bloque (~20× más rápido que carácter a carácter);
- el modo `DECSET 2026` evita mostrar frames intermedios mientras OpenTUI repinta un frame con imágenes.

Medición histórica en una sesión con ~350 capturas usando **solo Sixel** (Termux arm64, línea anterior; sirve para explicar el problema original):

| Métrica | Valor |
|---|---:|
| Scroll | 33.3 % de frames con jank, p50 81 ms, p99 300 ms |
| CPU `com.termux` | 66.6 % media, 110 % máx |
| CPU `opencode` | ~7 % media |
| GPU | 3–5 ms (no es el cuello de botella) |

Mediciones de la línea oficial con Kitty y nuestras capas en [REFERENCE_SNAPSHOT.md](REFERENCE_SNAPSHOT.md).

## 3. Parche opcional para builds solo-Sixel

`patches/optional-opencode-media-blocks.patch` cambia una línea de `packages/tui/src/component/media/tile.tsx` para que, si el terminal solo tiene Sixel, los thumbnails inline usen `blocks` y el visor siga en `auto`:

```diff
-      <image source={source.source()} fit="cover" protocol="auto" width="100%" height="100%" onError={source.onError} />
+      <image source={source.source()} fit="cover" protocol="blocks" width="100%" height="100%" onError={source.onError} />
```

`packages/tui/src/component/media/viewer.tsx` sigue con `protocol="auto"`; no se toca.

En esta build con Kitty **no es necesario** aplicar este parche a OpenCode; se conserva como alternativa para builds de Termux sin Kitty.

### Estado en Termux (paquete `opencode`)

La misma corrección se probó primero en el fork de Termux `bd-loser/opencode-bionic` (PR #8, fusionado):

- https://github.com/bd-loser/opencode-bionic/pull/8

Enviada al paquete oficial `opencode` de Termux (`termux/termux-packages`), cuyo mantenedor es **Gouranga Das Samrat** (`@GourangaDasSamrat`):

- Issue: https://github.com/termux/termux-packages/issues/34340
- PR: https://github.com/termux/termux-packages/pull/34341
  - añade `packages/opencode/media-blocks-thumbnails.patch` (el parche de una línea);
  - sube `TERMUX_PKG_REVISION` de 3 a 4 para reconstruir el paquete `2.5.1-4`;
  - deja el visor a pantalla completa en `protocol="auto"`.

Mientras el PR se revisa/fusiona, el parche se puede aplicar manualmente en una copia local de OpenCode:

```bash
git apply /ruta/a/termux-opencode-ime-patch/patches/optional-opencode-media-blocks.patch
```

Es independiente del parche de Termux: no cambies el APK de Termux para esto.
