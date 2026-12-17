# Base Sixel en Termux y rendimiento de imágenes en OpenCode

## 1. Sixel en Termux

El soporte Sixel ya está en el `master` oficial de `termux/termux-app` (en la fecha de referencia, commit `29e2f153cbc2434c7a448b16125cd800889ccf15`):

- `terminal-emulator/src/main/java/com/termux/terminal/TerminalSixel.java`
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBitmap.java` (incluye decode TIFF)
- `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java` (métodos `sixelStart`/`sixelEnd`/`getSixelBitmap`/`getSixelRect`)
- `terminal-view/src/main/java/com/termux/view/TerminalRenderer.java` (dibuja bitmaps Sixel)

Por tanto, la base Sixel para el parche IME es simplemente usar `termux/termux-app` `master` (o una release que ya incluya esos commits). Si partes de una release estable antigua sin Sixel, incorpora primero los commits Sixel oficiales de `upstream/master`; no necesitas parches Sixel propios para que Sixel funcione.

El fork privado de referencia (`termux-sixel-arm64`) existía históricamente para tener Sixel antes de que estuviera en `master`, además de conservar `versionCode 1003` y la firma testkey para actualizar sobre la build instalada. Con Sixel ya en upstream, el único parche funcional que aporta este proyecto es el IME/Gboard (`patches/0001-ime-opencode.patch`).

## 2. Lag de thumbnails en OpenCode con Sixel

OpenCode/OpenTUI renderiza las imágenes inline y el visor a pantalla completa con `<image protocol="auto">`. En Termux con Sixel:

- los thumbnails inline se dibujan como bitmaps Sixel;
- en una sesión con muchas fotos, hacer scroll redibuja muchos bitmaps y satura el hilo de UI de `com.termux`;
- el visor a pantalla completa sí conviene dejarlo en `auto` (Sixel a resolución completa; Kitty en Kitty; fallback a bloques donde no hay gráficos).

Medición de referencia en una sesión con ~350 capturas (Termux Sixel arm64):

| Métrica | Valor |
|---|---:|
| Scroll | 33.3 % de frames con jank, p50 81 ms, p99 300 ms |
| CPU `com.termux` | 66.6 % media, 110 % máx |
| CPU `opencode` | ~7 % media |
| GPU | 3–5 ms (no es el cuello de botella) |

Con `protocol="blocks"` en los thumbnails inline (el visor sigue en `auto`) el scroll pasa a ser tan barato como texto y el visor mantiene la imagen a resolución completa.

### Parche (una línea)

`patches/optional-opencode-media-blocks.patch`:

```diff
--- a/packages/tui/src/component/media/tile.tsx
+++ b/packages/tui/src/component/media/tile.tsx
@@ -95,7 +95,7 @@ export function TileImage(props: { item: MediaItem }) {
   return (
     <Show when={!source.failed()} fallback={<TileLabel item={props.item} />}>
-      <image source={source.source()} fit="cover" protocol="auto" width="100%" height="100%" onError={source.onError} />
+      <image source={source.source()} fit="cover" protocol="blocks" width="100%" height="100%" onError={source.onError} />
     </Show>
   )
 }
```

`packages/tui/src/component/media/viewer.tsx` sigue con `protocol="auto"`; no se toca.

### Estado en Termux

Esta misma corrección se probó primero en el fork de Termux `bd-loser/opencode-bionic` (PR #8, fusionado):

- https://github.com/bd-loser/opencode-bionic/pull/8

Enviado al paquete oficial `opencode` de Termux (`termux/termux-packages`), cuyo mantenedor es **Gouranga Das Samrat** (`@GourangaDasSamrat`):

- Issue: https://github.com/termux/termux-packages/issues/34340
- PR: https://github.com/termux/termux-packages/pull/34341
  - añade `packages/opencode/media-blocks-thumbnails.patch` (el mismo parche de una línea);
  - sube `TERMUX_PKG_REVISION` de 3 a 4 para reconstruir el paquete `2.5.1-4`;
  - deja el visor a pantalla completa en `protocol="auto"`.
- Autor: `rudiel1997` (fork `rudiel1997/termux-packages`, rama `opencode-media-blocks`).

Mientras el PR se revisa/fusiona, el parche se puede aplicar manualmente en una copia local de OpenCode (o en el árbol del paquete Termux):

```bash
git apply /ruta/a/termux-opencode-ime-patch/patches/optional-opencode-media-blocks.patch
```

Esto es independiente del parche de IME de Termux: no cambies el APK de Termux para esto.
