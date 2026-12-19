# Snapshot de referencia validado

## Repositorio y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64`
- Rama: `ime-opencode-suggestions`
- Commit de referencia: `e02738db` (`fix: direct dashboard startup, real IME caret on pasted tokens and atomic paste editing`)
  - `db69946 fix: cold-start opencode detection, paste IME restart and compact extra-keys reload`
  - `e2bcf52 fix: dashboard prompt errors, compact paste mirror and native home overlay`
  - `5627c33 fix: make native home toggle immediate and stateful`
  - `526f709 style: vibrant dashboard colors, quick action buttons and themed UI`
  - `2146c3b feat: add Termux home dashboard, quick update and contextual actions`
  - `72bb61e fix(ime): native prompt click caret sync and stale-screen guard`
  - `b853935 fix(ime): avoid restart loop while hidden dialog keeps focus`
  - `5e33767 chore(version): bump versionCode to 1020 for Termux Launcher update compatibility` (referencia anterior; la línea actual usa `1002`)
- Base upstream: `termux/termux-app` `master` `29e2f153cbc2434c7a448b16125cd800889ccf15` (incluye Sixel y decodificación TIFF)
- Renderer portado de: `PickleHik3/termux-launcher` `v1.3.0`, commit `67794593008a8b4e6cac1274085aaeb9347d1976` (GPLv3)
- Parche completo contra `29e2f153`: `patches/0001-termux-kitty-ime.patch`
  (128 archivos, +29168/−5924 líneas; aplica limpio con `git apply --check`).
- Parche CI opcional: `patches/0002-ci-ime-build.patch` (2 archivos; aplica limpio y usa el tag `ime-opencode-1002-test`).
- Scripts opcionales de dashboard de shell: `extras/termux-home/`.

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk` |
| SHA-256 | `404c2869ca7cd24f1f5eefdec35e2ed5c88608ee8cc95980cdff6d1ff28a031f` |
| Tamaño | `38,720,133` bytes |
| package | `com.termux` |
| versionCode | `1002` |
| versionName | `0.118.3+e02738d` |
| ABI | `arm64-v8a` (única en `lib/`) |
| Firma | v1+v2 (JAR + APK Signature Scheme v2) |
| Certificado SHA-256 | `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Firma | testkey pública de Termux (`testkey_untrusted.jks`) |
| Código en DEX | `isPromptPlaceholderLine`, `mHiddenPromptUi`, `findPastedTokens`, `openDashboardSession`, `KittyGraphicsProtocol`, `KittyLayerPainter` presentes |
| Draft release de prueba | `ime-opencode-1002-test`, borrado tras copiar el APK |

> **Nota de versionCode:** esta línea mantiene `1002` como referencia de pruebas. Si en el dispositivo está instalada una build con `versionCode` mayor (por ejemplo `1020` de Termux Launcher o builds privadas previas), Android no permitirá instalar la `1002` encima; en ese caso hay que subir `versionCode` en `app/build.gradle` (y el `TAG` del workflow) antes de compilar. La firma testkey debe mantenerse siempre.

## Tests y CI

- Local (Termux):
  - `:terminal-view:testDebugUnitTest`: 14 tests (`ImePromptTextTest`), 0 fallos.
  - `:terminal-emulator:testDebugUnitTest`: 147 tests, 0 fallos.
  - `:app:compileDebugJavaWithJavac` local no se ejecutó en esta validación por el `aapt2` Linux x86_64 de Termux; se puede probar con `-Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2` y se valida en CI Linux.
- CI Linux (commit `e02738d`):
  - Build push: run `50470871612` — success (`apt-android-7` y `apt-android-5`).
  - Unit tests push: run `50470871559` — success (incluye `:app:testDebugUnitTest`).
  - Los runs `pull_request` duplicados se cancelaron manualmente.

## Dispositivo de pruebas históricas

Datos de la validación real de la base IME/Kitty anterior (`5e33767`):

| Campo | Valor |
|---|---|
| Modelo | POCO `2602BPC18G` (`dash_global`) |
| Android | 17 / API 37 |
| Pantalla | 1280×2772, densidad 520 |
| Grid PTY | 60 columnas × 30 filas con teclado visible |
| Gboard | `com.google.android.inputmethod.latin` `18.6.11.1002251336-release-arm64-v8a` |
| OpenCode | `2.5.1-3` en la base histórica; el entorno actual del fork usa `2.6.4` |

## Pruebas reales pasadas en la base histórica (`5e33767`)

- Instalación sobre Termux Launcher `1.3.0` (`versionCode 1020`, misma testkey): actualización correcta, hash exacto, datos conservados.
- `/models`: escribir `/models` con Gboard, Enter → diálogo `Select model` con campo `Search` vacío; escribir `de` muestra `de` en el campo y sugerencias normales (no `modelsde` ni texto del prompt). Escape cierra el diálogo y el prompt queda vacío.
- Placeholder y escritura Gboard: el fix de placeholder/mirror sigue activo con `isPromptPlaceholderLine`/`mHiddenPromptUi`.
- Renderizado de fotos: los thumbnails de imágenes del historial de OpenCode se renderizan inline con Kitty; OpenCode/OpenTUI usa Kitty graphics al estar soportado por el terminal.

## Verificación de los cambios de `e02738d` (2026-12-19)

- APK compilado en CI, badging verificado (`com.termux`, `versionCode 1002`, `versionName 0.118.3+e02738d`, `arm64-v8a`), firma testkey verificada por CI/script y hash copiado a Descargas.
- Cobertura unitaria nueva en `ImePromptTextTest`:
  - pegado compacto `[Pasted ~N lines]` y detección de tokens;
  - borrado atómico con Backspace y conteo de operaciones de borrado;
  - movimiento de cursor izquierda/derecha alrededor del token;
  - word wrap de OpenCode con `[`, puntuación y espacios, y reconstrucción sin espacios fantasma.
- Cambios de dashboard/overlay y arranque directo verificados por compilación CI; pendiente de confirmación manual en dispositivo del usuario para el flujo visual final (primer arranque con `show_native_home=false`, overlay nativo y pegado compacto real con Gboard en distintas posiciones).

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente/false por defecto.
- `log_level = 1` (Normal) → el `Logger.logDebug("opencode foreground=...")` no se emite.
- Se mantienen los logs compilados pero desactivados por defecto, para diagnóstico futuro.

## Riesgos residuales

- `terminal-emulator`/`terminal-view` proceden de Termux Launcher v1.3.0 y pierden `TiffImage.java` del upstream `29e2f153`; si se requiere TIFF u otros cambios upstream posteriores, hay que portarlos al módulo Launcher.
- La geometría del prompt sigue asumiendo `startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`; revisar si OpenCode cambia la UI.
- El word wrap replica espacios y puntuación ASCII/español común; si OpenCode/OpenTUI cambia su segmentación Unicode de líneas, revisar `ImePromptText.wrap()` y añadir casos a `ImePromptTextTest`.
- El pegado compacto asume el comportamiento actual de OpenCode 2.x: token virtual `[Pasted ~N lines] ` con extmark atómico, Backspace que borra el token completo y expansión al pegar el mismo texto junto al token. Si OpenCode cambia `prompt.paste` o el renderizado del token, actualizar `ImePromptText`/`TerminalInputConnection`.
- La reconstrucción multilínea heurística en filas de ancho completo mantiene riesgo en prompts muy largos/ambiguos; se rechaza si el prompt toca el borde superior.
- Dependencia de keybinds `Ctrl+A`/`Ctrl+E` para movimientos optimizados, con verificación de caret y fallback por flechas.
- Prefijos de placeholder en inglés de OpenCode; actualizar `ImePromptText.isPromptPlaceholderLine` si cambian.
- `versionCode 1002` y firma testkey deben respetarse; una instalación previa con `versionCode` mayor exige subir el nuestro antes de instalar encima.
