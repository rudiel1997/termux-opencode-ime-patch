# Atribuciones y avisos de terceros

Este repositorio contiene parches, documentación y scripts que reutilizan o adaptan código de los
proyectos listados abajo. Se conservan sus avisos de copyright y sus licencias. Los textos
completos de GPLv3, Apache 2.0 y MIT están en [`LICENSE`](LICENSE),
[`licenses/Apache-2.0.txt`](licenses/Apache-2.0.txt) y
[`licenses/MIT.txt`](licenses/MIT.txt), respectivamente.

## Código base y parches derivados

### Termux (`termux/termux-app`)

- **Licencia:** GPL-3.0-only.
- **Copyright:** Termux contributors.
- **Origen:** <https://github.com/termux/termux-app>.
- **Base usada por los parches:** `e2b18af452cd4a67e349e85a2de74b226613717b` (rama `master`), que incluye Sixel, iTerm images, `TerminalBitmap` y decodificación TIFF (`TiffImage`).
- **Uso en este repositorio:** base de la app Termux y de `app/`, `termux-shared/`,
  `terminal-emulator/`/`terminal-view/` (renderer oficial, Sixel iTerm/TIFF y compatibilidad),
  además de la base sobre la que se aplican los tres parches:
  - `patches/0001-termux-kitty-graphics-pr5238.patch` (contenido del PR oficial `#5238`),
  - `patches/0002-termux-ime-dashboard-official.patch` (capas propias),
  - `patches/0003-ci-official-kitty-build.patch` (workflows).

### PR Kitty graphics `#5238` (`termux/termux-app#5238`)

- **Licencia:** GPL-3.0-only (derivado de `termux/termux-app`).
- **Autor:** Kota Matsumoto (`@kotamat`), con contribuciones de los colaboradores de Termux en la base.
- **Origen:** <https://github.com/termux/termux-app/pull/5238>.
- **Título:** «Implement Kitty graphics protocol as a follow-up to #2973, not a replacement for Sixel».
- **Commit de referencia:** `27eea1b963dce732e62d4f89ae0a9b71b86a0168` (2026-08-05, rama del PR basada en `3df69d1`); su cambio final de 6 archivos se aplicó/adaptó sobre `e2b18af` en nuestra rama como `fed55ef6de33c18f4f6c8a18931c4277d77a0412`.
- **Uso en este repositorio:** `patches/0001-termux-kitty-graphics-pr5238.patch` contiene el cambio de la PR sobre `e2b18af`: `KittyImage.java`, `TerminalBitmap.java`, `TerminalBuffer.java`, `TerminalEmulator.java`, `ApcTest.java` y `KittyGraphicsTest.java` (protocolo `APC _G`, parser/decoder base64, formatos PNG/RGB/RGBA, acciones `a=t/T/p/q/d`, chunks, almacén de imágenes y camino de celdas bitmap). Nuestras modificaciones posteriores sobre esos archivos están en el parche 0002 y documentadas en `docs/RENDERING_KITTY.md`.

### Termux Launcher (`PickleHik3/termux-launcher`)

- **Licencia:** GPL-3.0-only (`GPL-3.0` en GitHub).
- **Copyright:** PickleHik3 y Termux Launcher contributors.
- **Origen:** <https://github.com/PickleHik3/termux-launcher>.
- **Versión/commit histórico:** `v1.3.0` (`67794593008a8b4e6cac1274085aaeb9347d1976`, 2026-11-23).
- **Uso en esta línea:** **ninguno directo**. Esta línea no vendoriza módulos ni archivos de Termux Launcher. Se reconoce su influencia en las ideas de rendimiento reimplementadas sobre el renderer oficial: caché de filas con `RenderNode` (`TerminalRowCache`, con un comentario de atribución en el archivo) y drenaje del PTY por lotes en `TerminalSession`. La línea histórica que sí portaba su renderer (tag `good/ime-kitty-launcher-1002-2522c98`) queda preservada en el fork privado solo como referencia y no forma parte de los parches publicados aquí.
- **Avisos adicionales:** Termux Launcher publica sus avisos completos en <https://github.com/PickleHik3/termux-launcher/blob/main/THIRD_PARTY_NOTICES.md>. Al ser GPL-3.0-only, es compatible con la licencia de este repositorio.

### kitty (`kovidgoyal/kitty`)

- **Licencia:** GPL-3.0-only.
- **Copyright:** Kovid Goyal y kitty contributors.
- **Origen:** <https://github.com/kovidgoyal/kitty>.
- **Uso en esta línea:** referencia a la especificación pública del protocolo Kitty graphics (`https://sw.kovidgoyal.net/kitty/graphics-protocol/`) y a comportamientos de terminal (salida sincronizada `DECSET 2026`) en comentarios/documentación. No se copia código fuente de kitty ni se distribuye el binario `kitten` en esta línea. La implementación Java de `KittyImage` procede del PR `#5238` de Termux.

## Código heredado de Termux y otros proyectos

### Terminal Emulator for Android (`jackpal/Android-Terminal-Emulator`)

- **Licencia:** Apache License 2.0.
- **Copyright:** Jack Palevich y colaboradores.
- **Origen:** <https://github.com/jackpal/Android-Terminal-Emulator>.
- **Uso en este repositorio:** código base de `terminal-view` y `terminal-emulator` heredado a través de Termux oficial; los archivos que conservan cabeceras Apache mantienen su licencia. Texto completo en `licenses/Apache-2.0.txt`.

### Android Open Source Project (AOSP)

- **Licencia:** Apache License 2.0.
- **Copyright:** The Android Open Source Project.
- **Uso en este repositorio:** archivos que conservan cabecera Apache de AOSP, como `terminal-view/src/main/java/com/termux/view/support/PopupWindowCompatGingerbread.java`, y porciones de compatibilidad heredadas de Termux. Texto completo en `licenses/Apache-2.0.txt`.

### `termux-shared`

- **Licencia:** MIT con carácter general; GPL-3.0-only para
  `src/main/java/com/termux/shared/termux/*`, con excepciones puntuales documentadas en
  `termux-shared/LICENSE.md` del proyecto Termux.
- **Excepción MIT explícita:** `TermuxPropertyConstants.java` conserva
  `SPDX-License-Identifier: MIT` y su autoría upstream. Texto MIT en `licenses/MIT.txt`.

### Referencias de compatibilidad en archivos heredados

- `WcWidth.java` conserva las referencias upstream a `jquast/wcwidth` y a
  `termux/libandroid-support` / `termux-packages`.
- `TerminalEmulator.java` y otros archivos de terminal conservan comentarios de referencia a
  xterm/libvterm, iTerm2, Ghostty y documentación de secuencias de escape; esas referencias
  pertenecen a sus respectivos proyectos y se mantienen en el código para trazabilidad. No se
  copió código de Ghostty, Windows Terminal ni iTerm2 en esta línea.
- `UrlDetector.java` conserva comentarios que describen decisiones de compatibilidad inspiradas
  en el comportamiento de iTerm2 y kitty para detección de URLs; no se copió código de iTerm2.
- Las referencias a las especificaciones públicas de kitty en `Kitty*` y los comentarios sobre
  comportamientos de terminal se mantienen para trazabilidad.

## Objetos opcionales

`patches/optional-opencode-media-blocks.patch` es un parche de una línea destinado al proyecto
[OpenCode](https://github.com/anomalyco/opencode) (MIT) cuando se usa sobre una build de Termux
solo con Sixel. Este repositorio no distribuye código fuente de OpenCode.

## Nota de cumplimiento

Los avisos de copyright y las cabeceras SPDX/Apache/MIT presentes en los archivos de origen se
conservan en los parches y en este repositorio. Para obtener el código fuente completo de los
componentes GPL-3.0-only de esta línea, aplica los parches `0001`, `0002` y opcionalmente `0003`
sobre `termux/termux-app` en el commit `e2b18af452cd4a67e349e85a2de74b226613717b`, tal como se
describe en el README, y consulta el PR `#5238` de `termux/termux-app` enlazado arriba. El código
propio de esta línea (capas de placements/cachés/asincronía/base64/`RenderNode`/`DECSET 2026`,
IME/Gboard y dashboard) se distribuye bajo GPL-3.0-only.
