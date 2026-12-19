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

- [`termux/termux-app`](https://github.com/termux/termux-app) — GPL-3.0-only, base `e2b18af` y renderer oficial;
- PR Kitty graphics [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) de Kota Matsumoto (`@kotamat`) — GPL-3.0-only;
- [`PickleHik3/termux-launcher`](https://github.com/PickleHik3/termux-launcher) — GPL-3.0-only (solo reconocimiento de ideas de rendimiento; su código no forma parte de esta línea);
- [`kovidgoyal/kitty`](https://github.com/kovidgoyal/kitty) — GPL-3.0-only (especificación pública del protocolo y comportamiento de salida sincronizada; sin código copiado en esta línea).

El código fuente correspondiente de la implementación se obtiene aplicando, en orden,
`patches/0001-termux-kitty-graphics-pr5238.patch` y
`patches/0002-termux-ime-dashboard-official.patch` sobre `termux/termux-app` en el commit base
`e2b18af452cd4a67e349e85a2de74b226613717b`; `patches/0003-ci-official-kitty-build.patch` es
opcional para CI. Los commits y enlaces de cada proyecto de origen están documentados en
[`THIRD_PARTY_NOTICES.md`](THIRD_PARTY_NOTICES.md). La línea histórica con renderer portado de
Termux Launcher (tag `good/ime-kitty-launcher-1002-2522c98` en el fork privado) no forma parte de
estos parches.

## Excepciones heredadas de Termux y termux-shared

- **Terminal Emulator for Android** (`jackpal/Android-Terminal-Emulator`) usa Apache License 2.0
  en código heredado de `terminal-view` y `terminal-emulator` a través de Termux oficial.
- **Android Open Source Project** usa Apache License 2.0 en archivos que conservan su cabecera
  Apache, como `PopupWindowCompatGingerbread.java`.
- El código de `termux-shared` conserva su propia licencia upstream: MIT con carácter general,
  GPL-3.0-only para `src/main/java/com/termux/shared/termux/*` y excepciones puntuales indicadas
  por Termux; `TermuxPropertyConstants.java` está marcado explícitamente como MIT (`SPDX-License-Identifier: MIT`).
- Las referencias a **OpenCode** y su parche opcional de una línea (`optional-opencode-media-blocks.patch`,
  MIT) se identifican en `THIRD_PARTY_NOTICES.md`; no forman parte del código fuente de este repositorio.

Este software se distribuye **sin garantía alguna**, hasta donde lo permite la ley aplicable.
