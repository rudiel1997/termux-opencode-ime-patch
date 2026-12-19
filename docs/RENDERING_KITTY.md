# Renderizado Kitty oficial, capa de placements y cachés

## 1. Origen de la base

Esta línea parte del renderer oficial de `termux/termux-app` (`e2b18af`), que ya incluye Sixel, iTerm images, `TerminalBitmap` y decodificación TIFF (vía `TiffImage` + `TerminalBitmap.decodeByteArray`). Sobre esa base se añade el contenido del PR oficial [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) de **Kota Matsumoto (`@kotamat`)**, «Implement Kitty graphics protocol as a follow-up to #2973, not a replacement for Sixel» (commit de la PR `27eea1b963dce732e62d4f89ae0a9b71b86a0168`, aplicado en nuestra rama como `fed55ef6`).

La base PR `#5238` aporta (el commit final de la PR parte de `3df69d1`; nuestro parche 0001 aplica su diff de 6 archivos sobre `e2b18af`):

- `KittyImage`: parser de `<control data>` y decodificación incremental de base64 para `APC _G`, con chunks (`m=1`/`m=0`), formatos `f=100` PNG, `f=24` RGB y `f=32` RGBA, acciones `a=t/T/p/q/d`, recortes `x/y/w/h`, `c/r`, `C=1`, `q` y límites de tamaño.
- `TerminalEmulator`: tipo de comando APC `APC_TYPE__KITTY_GRAPHICS`, despacho `doApcKittyGraphics`, respuestas `APC _G`, almacén `mKittyImages` (32 imágenes / 32 MiB en nuestra build; el PR original usaba 8 MiB) y borrado/reset.
- `TerminalBitmap.buildForKittyImage`: camino de celdas bitmap (crop + escala) para placements sin rejilla explícita o sin image id.
- `TerminalBuffer`: almacenamiento/borrado de celdas Kitty y liberación de bitmaps no referenciados.
- Tests `KittyGraphicsTest` (74 tests en el PR) y actualización de `ApcTest`.

No se usa ni se copia código de Termux Launcher. Las ideas de rendimiento de su línea anterior (caché de filas con `RenderNode` y procesamiento del PTY por lotes) se reimplementaron desde cero sobre el renderer oficial, y la página de atribuciones reconoce esa influencia. La especificación del protocolo es pública de `kovidgoyal/kitty` (GPL-3.0-only); no se distribuye código de kitty en esta línea.

## 2. Por qué hizo falta una capa de placements anclada a filas

El PR `#5238` guarda cada placement como **celdas bitmap** dentro de `TerminalBuffer`/`TerminalRow`. Funciona para clientes simples, pero OpenTUI/OpenCode hace algo distinto:

1. Transmite la imagen con `a=t` (a menudo PNG troceado en comandos `m=1`/`m=0` de ~3 KB de payload).
2. La coloca con `a=p` indicando rejilla de celdas (`c`, `r`), a veces coordenadas/subrectángulo (`x`,`y`,`w`,`h`), `i` y `z`.
3. Después limpia o repinta las celdas que hay debajo escribiendo espacios u otros runs de texto —por ejemplo al redibujar su frame en cada scroll o al cambiar el layout—.

Con el enfoque de celdas, esos espacios sobrescriben la celda bitmap: la imagen desaparece, parpadea o se pestañea durante el scroll, y cada aparición puede obligar a decodificar/escalar de nuevo. Nuestra capa separa la imagen de las celdas:

- **`KittyPlacement`** (`terminal-emulator`): guarda `imageId`, `placementId`, bitmap fuente, `z`, columna, fila, rectángulo origen (`sourceX/Y/Width/Height`), nº de columnas/filas y, mientras se decodifica, `contentKey`.
- **`TerminalRow`**: mantiene `ArrayList<KittyPlacement> mKittyPlacements` con los placements cuyo ancla es esa fila; al reciclarse/borrarse la fila se anulan sus anclas (`mAnchor = null`).
- **`TerminalBuffer`**: `putKittyPlacement(placement, externalRow)` ancla el placement a la fila actual del cursor (`allocateFullLineIfNecessary`), sustituye placements con el mismo `imageId`/`placementId` si procede, y registra la lista global. Al hacer scroll, el ancla sigue a la `TerminalRow` (la imagen se mueve con su fila); al borrar filas o cambiar de buffer desaparece. `collectVisibleKittyPlacements(topRow, rowCount, out)` recorre solo filas visibles (más el margen de la colocación más alta) y actualiza la fila externa de cada placement.
- **`TerminalEmulator`**: en `placeKittyImage`, para placements con `i`, `c` y `r` (`hasExplicitCellGrid()`), usa la capa de placements en vez del camino de celdas; valida el rectángulo origen contra las dimensiones del bitmap; mantiene el movimiento de cursor (`C=1`) y las respuestas de error. Los placements sin `i`/`c`/`r` siguen el camino de celdas del PR.
- **`TerminalRenderer`**: tras dibujar las filas (cacheadas o directas), llama a `renderKittyPlacements()`: recoge los placements visibles, los ordena por `z` y dibuja **un `canvas.drawBitmap(bitmap, srcRect, destRect, filtro)` por placement** ajustando el rectángulo origen al rectángulo de celdas (`fontWidth`/`fontLineSpacing`). Si el destino reduce mucho, activa mipmap en el bitmap fuente. Las celdas conservan su texto/fondo para el IME y los repintados de OpenTUI.

Esto también preserva la compatibilidad con la rejilla de texto: `TerminalBuffer.getScreenRowText()` sigue viendo el texto real que hay bajo la imagen, no caracteres de reemplazo.

## 3. Caché de imágenes y decodificación asíncrona

`KittyImageCache` (`terminal-emulator`):

- **Clave por contenido**: para cada `imageId` guarda una clave calculada una sola vez con formato, dimensiones, longitud y una huella FNV-1a muestreada (32 muestras de hasta 128 bytes repartidas por el bitmap). Cuando OpenTUI retransmite la misma imagen con otro `imageId`/placement al cambiar el orden o la visibilidad, la clave coincide y no se decodifica de nuevo.
- **Caché LRU acotada**: `LinkedHashMap` de 12 entradas y 32 MiB de bitmaps; al borrar una imagen o resetear el terminal se limpian mapeos y se invalida la generación de workers pendientes.
- **Primera aparición sin bloquear el hilo principal**:
  - si el bitmap ya está en caché, `placeKittyImage` crea el `KittyPlacement` con el bitmap y se dibuja inmediatamente;
  - si no, crea el placement con `mBitmap = null` y `mContentKey`, y llama a `requestDecode(...)`;
  - `requestDecode` agrupa callbacks por `contentKey` (varios placements de la misma imagen esperan una sola decodificación) y ejecuta `TerminalBitmap.decodeKittyImageSource(...)` en un pool `TermuxKittyDecoder` de 1–2 hilos daemon (según `availableProcessors`);
  - al terminar, el worker vuelve al hilo principal con `TerminalSession.postOnMainThread(...)`; `TerminalEmulator.onKittyImageDecoded(...)` aplica el bitmap a los placements pendientes en `mMainBuffer` y `mAltBuffer` (`applyDecodedKittyBitmap`) y llama a `notifyScreenUpdate()`. El primer bitmap se convierte en fuente reutilizable para todos los placements.
- **Fallo de decodificación**: el worker devuelve `null`, el placement queda pendiente sin bitmap (no se dibuja) sin tumbar la sesión; los errores se registran mediante `Logger`.
- En tests o sin sesión viva se conserva `KittyImageCache.get(...)` síncrono como fallback.

`TerminalBitmap.decodeKittyImageSource(...)` decodifica la fuente completa (PNG con `BitmapFactory` o RGB/RGBA crudo con `createBitmapFromRawPixels`), sin recortar ni escalar por placement: el recorte/escala se hace al dibujar. El camino de celdas del PR mantiene `buildForKittyImage` con su recorte y subsampling para clientes que no pasan rejilla explícita.

## 4. Base64 en bloque y drenaje del PTY

`TerminalEmulator.append(byte[], int)` detecta cuándo está dentro de un payload `APC _G` (`mEscapeState == ESC_APC && mKittyGraphicsPayload != null`) y entrega el tramo completo hasta el siguiente `ESC` (0x1B) a `KittyImage.readImageBytes(...)`, en vez de ejecutar el estado de escape y el decodificador sincronizado por cada carácter.

`readImageBytes`:

- completa un cuarteto parcial que haya dejado la llamada anterior (máximo 3 caracteres) para alinear la decodificación;
- decodifica cuartetos base64 completos (4 caracteres → 3 bytes) en un bucle local, validando tabla y límite de bytes esperado;
- ante `=` o colas irregulares cae a `readImageChar(...)`, conservando las reglas de padding, datos tras padding y errores `EBADDATA`/`EINVAL`/`ENOSPC`;
- como el lector del PTY entrega bloques de 4096 bytes y las lecturas pueden cortar en cualquier punto del payload, el arrastre de bits y los cuartetos parciales entre llamadas son parte normal del camino rápido.

Medición local (JVM, 2 097 152 caracteres base64 → 1,5 MB decodificados): camino por carácter ~51,2 ms (~31 MB/s decodificados) frente a decodificación en bloque ~2,5 ms (~635 MB/s), unas **20×** más rápido. El test `KittyGraphicsTest` cubre splits arbitrarios de append y payloads con padding.

`TerminalSession`:

- `MainThreadHandler` drena la cola PTY en trozos de hasta 64 KB con un presupuesto de **4 ms** por turno; al agotarlo se reprograma `MSG_NEW_INPUT` en vez de retener el hilo principal durante todo el flujo de una imagen.
- `mNewInputMessagePending` evita encolar mensajes duplicados y se resetea al entrar en `handleMessage`.
- `notifyScreenUpdate()` respeta `DECSET 2026`: si el modo está activo no notifica todavía; programa una release única al vencer el plazo. `refreshSynchronizedUpdateDeadline()` renueva el timeout mientras siguen llegando datos (frames Kitty grandes partidos en varios reads).

## 5. Salida sincronizada (`DECSET 2026`)

Añadido en `TerminalEmulator` y `TerminalSession`:

- `DECSET 2026` (`?2026h`/`?2026l`) activa/desactiva el hold; `DECRQM ?2026$p` responde `1`/`2` según el estado efectivo.
- Timeout de seguridad **150 ms** (`SYNCHRONIZED_UPDATE_TIMEOUT_MILLIS`), renovado al procesar más salida; si el programa no envía el reset, el frame retenido se libera igualmente.
- `TerminalSession.notifyScreenUpdate()` retiene las notificaciones mientras el hold esté activo y programa una liberación con `postDelayed(remaining + 1)`; al resetear o vencer, el frame se pinta completo. `reset()` y `RIS` limpian el hold y los placements Kitty de ambos buffers.
- Resultado: OpenTUI puede limpiar y volver a colocar imágenes en varios writes sin que el usuario vea frames intermedios con huecos o parpadeo.

## 6. Caché de filas con `RenderNode`

`TerminalRenderer` mantiene el render oficial directo (`drawRow`) y añade `TerminalRowCache` para API ≥ 29 con canvas hardware (`RecordingCanvas`):

- Cada fila visible tiene un `Slot` con un `RenderNode`; se graba con `renderer.drawRow(...)` solo cuando cambia la fila (`TerminalRow`/generación), el cursor, la selección, columnas, forma de cursor, paleta o vídeo inverso, o cuando la fila lleva celdas bitmap Sixel/iTerm (`mHasTerminalBitmap`, que se redibujan cada frame).
- Las filas sin cambios solo hacen `canvas.drawRenderNode(slot.node)` con traslación Y; no se vuelven a medir/dibujar glifos ni fondos.
- Las placements Kitty **no** se graban dentro de las filas: se dibujan aparte en `renderKittyPlacements()` después de las filas, así un cambio de bitmap/placement no invalida la caché de texto.
- En API < 29, canvas software o tamaño inválido se vuelve al camino directo sin caché.

## 7. Compatibilidad y archivos clave

| Archivo | Papel |
|---|---|
| `terminal-emulator/.../KittyImage.java` | Parser/decoder del PR `#5238` + `z` (z-index) + `readImageBytes` en bloque. |
| `terminal-emulator/.../KittyImageCache.java` | Huella por contenido, LRU 12/32 MiB, workers `TermuxKittyDecoder`, callbacks agrupados, generación. |
| `terminal-emulator/.../KittyPlacement.java` | Placement anclado a `TerminalRow` con bitmap y rectángulo origen. |
| `terminal-emulator/.../TerminalRow.java`, `TerminalBuffer.java` | Anclas por fila, alta/baja/recogida visible, aplicación de bitmaps decodificados. |
| `terminal-emulator/.../TerminalEmulator.java` | `placeKittyImage`, fast path de payload, `DECSET 2026`, `onKittyImageDecoded`, límites 32 imágenes / 32 MiB. |
| `terminal-emulator/.../TerminalSession.java` | Drenaje PTY por lotes 4 ms, `postOnMainThread`, release de salida sincronizada. |
| `terminal-view/.../TerminalRenderer.java`, `TerminalRowCache.java` | Dibujo directo/cacheado de filas + capa de placements ordenada por `z`. |
| `terminal-emulator/src/test/.../KittyGraphicsTest.java`, `KittyPlacementLayerTest.java`, `DecSetTest.java` | Cobertura de protocolo, splits, placement/cache y modo 2026. |
| `terminal-emulator/.../TerminalBitmap.java`, `image/format/tiff/TiffImage.java` | Sixel/TIFF oficiales conservados; decodificación de fuente Kitty y camino de celdas. |

## 8. Cómo actualizar Kitty o el renderer oficial

1. Actualiza `termux/termux-app` a la base nueva y verifica que mantiene Sixel/TIFF.
2. Si el PR `#5238` sigue abierto y publica commits nuevos, regenera `patches/0001-termux-kitty-graphics-pr5238.patch` desde el diff del PR contra la base actual (o toma el commit actualizado) y aplícalo primero. Si el PR ya está fusionado en `master`, sáltate el 0001.
3. Aplica `patches/0002-termux-ime-dashboard-official.patch` con `git apply --3way`. Los conflictos previsibles están en `KittyImage`, `TerminalBitmap`, `TerminalBuffer`, `TerminalEmulator`, `TerminalSession`, `TerminalRenderer`, `TerminalView` y los clientes de la app.
4. Conserva siempre: la capa de placements/anclas, la caché y decodificación asíncrona, el fast path base64, el hold `DECSET 2026`, `TerminalRowCache`, el bloque IME/pegado compacto y el dashboard.
5. Tests locales, CI (Linux), verificación de APK y prueba en dispositivo según [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md). Actualiza [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) si cambia el commit/PR de origen.

## 9. Atribución y licencia

- Base y módulos oficiales: `termux/termux-app` (GPL-3.0-only).
- Kitty graphics base: PR `#5238` de Kota Matsumoto (`@kotamat`) en `termux/termux-app` (GPL-3.0-only).
- Capas propias de placements, cachés, asincronía, base64, `RenderNode`, salida sincronizada, IME/dashboard: desarrollo propio para este fork (GPL-3.0-only), con reconocimiento a las ideas de rendimiento de `PickleHik3/termux-launcher` v1.3.0 (GPL-3.0-only) sin vendorizar su código.
- Protocolo Kitty graphics: especificación pública de `kovidgoyal/kitty` (GPL-3.0-only), sin código copiado en esta línea.

Consulta [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md), [`LICENSE.md`](../LICENSE.md) y [`LICENSE`](../LICENSE).
