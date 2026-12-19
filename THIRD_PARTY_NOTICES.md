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
- **Base usada por el parche:** `e2b18af452cd4a67e349e85a2de74b226613717b` (rama `master`).
- **Uso en este repositorio:** base de la app Termux y de `app/`, `termux-shared/`,
  `terminal-emulator/`/`terminal-view/` (Sixel, TIFF, renderer y compatibilidad), además de la
  base sobre la que se aplican `patches/0001-termux-kitty-ime.patch` y
  `patches/0002-ci-ime-build.patch`.

### Termux:Monet (`Termux-Monet/termux-monet`)

- **Licencia:** GPL-3.0-only.
- **Copyright:** Termux:Monet contributors.
- **Origen:** <https://github.com/Termux-Monet/termux-monet>.
- **Uso en este repositorio:** linaje upstream del fork Termux Launcher, del que proceden los
  módulos de terminal portados; se reconoce su copyright junto con el de Termux.

### Termux Launcher (`PickleHik3/termux-launcher`)

- **Licencia:** GPL-3.0-only (`GPL-3.0` en GitHub).
- **Copyright:** PickleHik3 y Termux Launcher contributors.
- **Origen:** <https://github.com/PickleHik3/termux-launcher>.
- **Versión/commit de procedencia:** `v1.3.0` (`67794593008a8b4e6cac1274085aaeb9347d1976`, «release: v1.3.0», 2026-11-23).
- **Origen del código Kitty Java:** las clases Java de Kitty graphics de Termux Launcher (`KittyGraphicsProtocol`, `KittyImageStore`, `KittyPlacement`, `KittyLayerPainter`, etc.) nacen en `PickleHik3/termux-launcher` a partir del commit `2242b8c2ff8e6ad385ce3dfdf9ef0790efe93f3e` (2026-07-28, «feat(terminal): complete kitty modernization foundation»), después de que el proyecto naciera como fork de `Termux-Monet/termux-monet`; no provienen del `termux-app` oficial.
- **Uso en este repositorio:** los módulos `terminal-emulator`/`terminal-view` (Kitty graphics,
  Sixel/iTerm, renderer cacheado con `RowRenderCache`/`TerminalRowNodes`, detección de foco y
  soporte de terminal) fueron portados a nuestro fork desde Termux Launcher v1.3.0. Nuestro fork
  mantiene esos archivos como código propio derivado (estrategia híbrida), con cambios locales
  documentados en `docs/RENDERING_KITTY.md` y `docs/ARCHITECTURE.md`. No hay dependencia de
  compilación ni de ejecución con el proyecto Launcher.
- **Avisos adicionales:** Termux Launcher publica sus avisos completos en
  <https://github.com/PickleHik3/termux-launcher/blob/main/THIRD_PARTY_NOTICES.md>. Los
  componentes de terceros que afectan al código portado en este repositorio se detallan abajo.

### kitty (`kovidgoyal/kitty`)

- **Licencia:** GPL-3.0-only.
- **Copyright:** Kovid Goyal y kitty contributors.
- **Origen:** <https://github.com/kovidgoyal/kitty>.
- **Uso en este repositorio:**
  - `terminal-view/src/main/java/com/termux/view/KittyCursorTrail.java` adapta
    `kitty/cursor_trail.c` a Java/Android; se conserva su cabecera SPDX y la referencia al commit
    de kitty `ce459fb1a44b72a2e40a223b74c7aa078d7df5f1` usado por Termux Launcher.
  - El manejo de animaciones de `terminal-emulator/src/main/java/com/termux/terminal/KittyImageStore.java`
    sigue la lógica de `kitty/graphics.c`.
  - Las implementaciones Java de los protocolos kitty (`KittyGraphicsProtocol`, `KittyImageStore`,
    `KittyPlacement`, `KittyUnicodePlaceholder`, `KittyTextSizing`, `KittyKeyEncoder`,
    `KittyClipboard`, `KittyNotifications`, `KittyLayerPainter`, subrayados y protocolos de
    teclado/gráficos asociados) implementan las especificaciones públicas de kitty; las
    referencias y URLs de cada protocolo están en los comentarios de los archivos.
  - Este repositorio no distribuye el binario `kitten` de kitty.

## Código heredado de Termux y otros proyectos

### Terminal Emulator for Android (`jackpal/Android-Terminal-Emulator`)

- **Licencia:** Apache License 2.0.
- **Copyright:** Jack Palevich y colaboradores.
- **Origen:** <https://github.com/jackpal/Android-Terminal-Emulator>.
- **Uso en este repositorio:** código base de `terminal-view` y `terminal-emulator` heredado a
  través de Termux/Termux Launcher. Texto completo en `licenses/Apache-2.0.txt`.

### Android Open Source Project (AOSP)

- **Licencia:** Apache License 2.0.
- **Copyright:** The Android Open Source Project.
- **Uso en este repositorio:** archivos que conservan cabecera Apache de AOSP, como
  `terminal-view/src/main/java/com/termux/view/support/PopupWindowCompatGingerbread.java`, y
  porciones de compatibilidad de terminal heredadas de Termux/Launcher. Texto completo en
  `licenses/Apache-2.0.txt`.

### Windows Terminal (`microsoft/terminal`)

- **Licencia:** MIT.
- **Copyright:** Microsoft Corporation y Windows Terminal contributors.
- **Origen:** <https://github.com/microsoft/terminal>.
- **Uso en este repositorio:** `ClipboardCleanup.forPaste` (en `terminal-emulator`) replica la
  lógica `TrimPaste` de Windows Terminal, según documenta el propio archivo. Texto MIT en
  `licenses/MIT.txt`.

### Ghostty (`ghostty-org/ghostty`)

- **Licencia:** MIT.
- **Copyright:** Ghostty contributors.
- **Origen:** <https://github.com/ghostty-org/ghostty>.
- **Uso en este repositorio:** `ClipboardCleanup.forCopy` sigue el comportamiento
  `clipboard-trim-trailing-spaces` de Ghostty y algunos comentarios/ajustes de padding del
  renderer (`window-padding-color = extend`) están inspirados en Ghostty. Texto MIT en
  `licenses/MIT.txt`.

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
  xterm/libvterm y documentación de secuencias de escape; esas referencias pertenecen a sus
  respectivos proyectos y se mantienen en el código para trazabilidad.
- `UrlDetector.java` conserva comentarios que describen decisiones de compatibilidad inspiradas
  en el comportamiento de iTerm2 y kitty para detección de URLs; no se copió código de iTerm2.
- Las referencias a las especificaciones públicas de kitty en `Kitty*` y los comentarios sobre
  comportamientos de Ghostty/Windows Terminal se mantienen en los archivos para trazabilidad.

## Objetos opcionales

`patches/optional-opencode-media-blocks.patch` es un parche de una línea destinado al proyecto
[OpenCode](https://github.com/anomalyco/opencode) (MIT) cuando se usa sobre una build de Termux
solo con Sixel. Este repositorio no distribuye código fuente de OpenCode.

## Nota de cumplimiento

Los avisos de copyright y las cabeceras SPDX/Apache/MIT presentes en los archivos de origen se
conservan en los parches y en este repositorio. Para obtener el código fuente completo de los
componentes GPL-3.0-only, aplica `patches/0001-termux-kitty-ime.patch` sobre `termux/termux-app`
en el commit `e2b18af452cd4a67e349e85a2de74b226613717b` y consulta los commits de
`PickleHik3/termux-launcher` y `kovidgoyal/kitty` enlazados arriba.
