# Base Sixel, Kitty y rendimiento de imágenes en OpenCode

## 1. Sixel y Kitty en Termux

El soporte Sixel ya está en el `master` oficial de `termux/termux-app` (`e2b18af`, 2026-12-12):

- `terminal-emulator/src/main/java/com/termux/terminal/TerminalSixel.java`
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBitmap.java` (con decodificación TIFF añadida en `29e2f153`, que nuestro parche conserva vía `TiffImage.java`/`decodeByteArray`)
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java` (métodos `sixelStart`/`sixelEnd`/`getSixelBitmap`/`getSixelRect`)
- `terminal-view/src/main/java/com/termux/view/TerminalRenderer.java`

Nuestro parche `patches/0001-termux-kitty-ime.patch` va más allá: mantiene vendorizado con estrategia híbrida el **renderizador Kitty graphics + Sixel/iTerm + cache de filas** derivado de `PickleHik3/termux-launcher` v1.3.0 (`67794593008a8b4e6cac1274085aaeb9347d1976`), con fixes upstream de bitmaps adaptados y TIFF conservado, por lo que OpenCode/OpenTUI detecta `kitty_graphics` y usa Kitty en lugar de Sixel para las fotos. Ver [RENDERING_KITTY.md](RENDERING_KITTY.md).

## 2. Por qué Kitty mejora las fotos en OpenCode

OpenTUI (`protocol="auto"`) elige el protocolo de imagen en este orden: `kitty_graphics` → `sixel` → `blocks`. En una build de Termux que solo tiene Sixel:

- cada thumbnail inline se dibujaba como bitmap Sixel completo;
- en una sesión con muchas fotos, hacer scroll redibuja muchos bitmaps y satura el hilo de UI de `com.termux`;
- el visor a pantalla completa sí conviene dejarlo en `auto` (Sixel/Kitty a resolución completa).

Con el renderer portado, OpenCode negocia Kitty y las imágenes se transmiten una vez al `KittyImageStore`, se colocan con `KittyPlacement` y se dibujan mediante `KittyLayerPainter`, con caches de fila que solo regraban filas de imagen cuando cambia la generación/placement.

Medición histórica en una sesión con ~350 capturas usando solo Sixel (Termux arm64):

| Métrica | Valor |
|---|---:|
| Scroll | 33.3 % de frames con jank, p50 81 ms, p99 300 ms |
| CPU `com.termux` | 66.6 % media, 110 % máx |
| CPU `opencode` | ~7 % media |
| GPU | 3–5 ms (no es el cuello de botella) |

## 3. Parche opcional para builds solo-Sixel

`patches/optional-opencode-media-blocks.patch` cambia una línea de `packages/tui/src/component/media/tile.tsx` para que, si el terminal solo tiene Sixel, los thumbnails inline usen `blocks` y el visor siga en `auto`:

```diff
-      <image source={source.source()} fit="cover" protocol="auto" width="100%" height="100%" onError={source.onError} />
+      <image source={source.source()} fit="cover" protocol="blocks" width="100%" height="100%" onError={source.onError} />
```

`packages/tui/src/component/media/viewer.tsx` sigue con `protocol="auto"`; no se toca.

En la build actual `1002` (con Kitty) **no es necesario** aplicar este parche a OpenCode; se conserva como alternativa para builds de Termux que no tengan Kitty.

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
