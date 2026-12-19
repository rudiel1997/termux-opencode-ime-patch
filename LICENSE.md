# Licencia de este repositorio

Los parches, la documentación, los scripts y el resto del contenido original de
`termux-opencode-ime-patch` se distribuyen bajo **GNU General Public License v3.0 only
(GPL-3.0-only)**, salvo los archivos o fragmentos que conserven otra licencia upstream indicada
en sus cabeceras o en [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

- Texto completo de GPLv3: [`LICENSE`](LICENSE).
- Atribuciones, autores, commits de origen y componentes de terceros:
  [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).
- Texto completo de Apache License 2.0: [`licenses/Apache-2.0.txt`](licenses/Apache-2.0.txt).
- Texto completo de MIT: [`licenses/MIT.txt`](licenses/MIT.txt).

## Código derivado y fuente correspondiente

Este repositorio distribuye parches y documentación derivados de:

- [`termux/termux-app`](https://github.com/termux/termux-app) — GPL-3.0-only;
- [`Termux-Monet/termux-monet`](https://github.com/Termux-Monet/termux-monet) — GPL-3.0-only;
- [`PickleHik3/termux-launcher`](https://github.com/PickleHik3/termux-launcher) — GPL-3.0-only;
- [`kovidgoyal/kitty`](https://github.com/kovidgoyal/kitty) — GPL-3.0-only.

El código fuente correspondiente de la implementación se obtiene aplicando
`patches/0001-termux-kitty-ime.patch` sobre `termux/termux-app` en el commit base
`e2b18af452cd4a67e349e85a2de74b226613717b`; los commits y enlaces de cada proyecto de origen
están documentados en [`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md).

## Excepciones heredadas de Termux y termux-shared

- **Terminal Emulator for Android** (`jackpal/Android-Terminal-Emulator`) usa Apache License 2.0
  en código heredado de `terminal-view` y `terminal-emulator`.
- **Android Open Source Project** usa Apache License 2.0 en archivos que conservan su cabecera
  Apache, como `PopupWindowCompatGingerbread.java`.
- El código de `termux-shared` conserva su propia licencia upstream: MIT con carácter general,
  GPL-3.0-only para `src/main/java/com/termux/shared/termux/*` y excepciones puntuales indicadas
  por Termux; `TermuxPropertyConstants.java` está marcado explícitamente como MIT (`SPDX-License-Identifier: MIT`).
- `KittyCursorTrail.java` conserva su cabecera `SPDX-License-Identifier: GPL-3.0-only` y su
  atribución a `kitty/cursor_trail.c` de Kovid Goyal y colaboradores de kitty.
- Los fragmentos que adaptan comportamientos de **Ghostty** y **Windows Terminal** (MIT) se
  identifican en `THIRD_PARTY_NOTICES.md`; el texto completo de MIT está en
  [`licenses/MIT.txt`](licenses/MIT.txt).
- `patches/optional-opencode-media-blocks.patch` es un parche opcional de una línea para
  **OpenCode** (MIT) y no forma parte del código fuente de este repositorio; el aviso está en
  `THIRD_PARTY_NOTICES.md`.

Este software se distribuye **sin garantía alguna**, hasta donde lo permite la ley aplicable.
