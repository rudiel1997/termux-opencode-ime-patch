# Snapshot de referencia validado

## Repositorio y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64`
- Rama: `ime-opencode-suggestions`
- Commit de referencia: `5e33767` (`chore(version): bump versionCode to 1020 for Termux Launcher update compatibility`)
  - `a97117c feat(render): port Kitty graphics and cached renderer from Termux Launcher`
  - `02ffda1 fix(ime): clear prompt mirror when a command dialog hides the prompt`
- Base upstream: `termux/termux-app` `master` `29e2f153cbc2434c7a448b16125cd800889ccf15` (2026-12-10, incluye Sixel y decode TIFF)
- Renderer portado de: `PickleHik3/termux-launcher` `v1.3.0`, commit `67794593008a8b4e6cac1274085aaeb9347d1976` (GPLv3)
- `master` local de trabajo: `e1b131c7ecba47a0e154781c046b25fc533c5a9` (no se tocó)
- Parche completo contra `29e2f153`: `patches/0001-termux-kitty-ime.patch`
  (112 archivos, +27675/−5827 líneas; aplica limpio con `git apply --check`).
- Parche CI opcional: `patches/0002-ci-ime-build.patch` (2 archivos, +27 líneas; aplica limpio).

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1020-arm64.apk` |
| SHA-256 | `e24634f062823436935895849bc8a89259b7116bbd61b0d2901ca1c49fb1cc7f` |
| Tamaño | `38,694,686` bytes |
| package | `com.termux` |
| versionCode | `1020` |
| versionName | `0.118.0+5e33767` |
| ABI | `arm64-v8a` (única en `lib/`) |
| Firma | v1+v2 (JAR + APK Signature Scheme v2) |
| Certificado SHA-256 | `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Firma | testkey pública de Termux (`testkey_untrusted.jks`) |
| Código en DEX | `KittyGraphicsProtocol`, `KittyLayerPainter`, `RowRenderCache`, `mHiddenPromptUi`, `isPromptPlaceholderLine` presentes |
| Draft release de prueba | `ime-opencode-1020-test`, borrado tras copiar el APK |

Se verificó que el `base.apk` instalado tiene exactamente el mismo SHA-256 que el archivo en Descargas. La instalación actualizó sobre Termux Launcher `1.3.0` (`versionCode 1020`, misma testkey) conservando datos (`firstInstallTime` original, `lastUpdateTime 2026-12-17 17:55:02`).

## Tests y CI

- Local:
  - `:terminal-view:testDebugUnitTest`: 10 tests (`ImePromptTextTest`), 0 fallos.
  - `:terminal-emulator:testDebugUnitTest`: 147 tests, 0 fallos.
  - `:app:compileDebugJavaWithJavac` con `-Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2`: PASS.
  - `:app:testDebugUnitTest` local: bloqueado en Termux/arm64 en la práctica diaria; se valida en CI Linux.
- CI Linux (commit `5e33767`):
  - Build push: run `50132888757` — success.
  - Unit tests push: run `50132888578` — success (incluye `:app:testDebugUnitTest`).

## Dispositivo de prueba

| Campo | Valor |
|---|---|
| Modelo | POCO `2602BPC18G` (`dash_global`) |
| Android | 17 / API 37 |
| Pantalla | 1280×2772, densidad 520 |
| Grid PTY | 60 columnas × 30 filas con teclado visible |
| Gboard | `com.google.android.inputmethod.latin` `18.6.11.1002251336-release-arm64-v8a` |
| OpenCode | `2.5.1-3` |

## Pruebas reales pasadas con `5e33767`

- Instalación sobre Termux Launcher `1.3.0` (`versionCode 1020`): actualización correcta, hash exacto, datos conservados.
- `/models`: escribir `/models` con Gboard, Enter → diálogo `Select model` con campo `Search` vacío; escribir `de` muestra `de` en el campo y sugerencias `de / dè / se` (no `modelsde` ni texto del prompt). Escape cierra el diálogo y `Ctrl+X`, `w` cierra la pestaña nueva volviendo a la sesión original.
- Placeholder y escritura Gboard: el fix de placeholder/mirror sigue activo en la build (código `isPromptPlaceholderLine`/`mHiddenPromptUi` presente y probado antes en la misma arquitectura IME).
- Renderizado de fotos: los thumbnails de imágenes del historial de OpenCode se renderizan inline correctamente con el renderer portado; OpenCode/OpenTUI usa Kitty graphics al estar soportado por el terminal.
- Teclas extra: Termux Launcher había reescrito `~/.termux/termux.properties` con claves `tool:` e iconos Nerd Font; se restauró `extra-keys = [[ESC, TAB, CTRL, ALT, LEFT, DOWN, UP, RIGHT, KEYBOARD]]`, se ejecutó `termux-reload-settings` y la fila volvió a mostrar `ESC`, `TAB`, `CTRL`, `ALT`, flechas y teclado.

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente/false por defecto.
- `log_level = 1` (Normal) → el `Logger.logDebug("opencode foreground=...")` no se emite.
- Se mantienen los logs compilados pero desactivados por defecto, para diagnóstico futuro.

## Riesgos residuales

- `terminal-emulator`/`terminal-view` proceden de Termux Launcher v1.3.0 y pierden `TiffImage.java` del upstream `29e2f153`; si se requiere TIFF u otros cambios upstream posteriores, hay que portarlos al módulo Launcher.
- La geometría del prompt sigue asumiendo `startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`; revisar si OpenCode cambia la UI.
- Reconstrucción multilínea heurística en filas de ancho completo; se rechaza si el prompt toca el borde superior.
- Dependencia de keybinds `Ctrl+A`/`Ctrl+E` para movimientos optimizados, con verificación de caret y fallback por flechas.
- Prefijos de placeholder en inglés de OpenCode `2.5.1`; actualizar `ImePromptText.isPromptPlaceholderLine` si cambian.
- `versionCode 1020` y firma testkey son obligatorios para actualizar la instalación actual sin desinstalar; una build futura de Termux Launcher con `versionCode` mayor exigirá subir el nuestro.
