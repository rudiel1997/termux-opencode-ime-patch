# Snapshot de referencia validado

## Repositorio y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64`
- Rama: `ime-opencode-suggestions`
- Commit de referencia: `2522c986407b1ca62555db6ae92db2279be5eb8f` (`chore: rebase IME/Kitty/dashboard on termux-app master e2b18af`), único commit de la rama sobre la base upstream actual.
- Base upstream: `termux/termux-app` `master` `e2b18af452cd4a67e349e85a2de74b226613717b` (incluye Sixel y decodificación TIFF añadida en `29e2f153`).
- Historial previo al rebase: rama `backup/ime-e02738d` (local y remoto) en `e02738db` (`fix: direct dashboard startup, real IME caret on pasted tokens and atomic paste editing`), con la línea de commits anterior sobre la base `29e2f153` (dashboard, detección de OpenCode, overlay nativo, IME, teclas contextuales, etc.).
- Renderer portado de: `PickleHik3/termux-launcher` `v1.3.0`, commit `67794593008a8b4e6cac1274085aaeb9347d1976` (GPL-3.0-only), fork de `Termux-Monet/termux-monet`; las clases Java de Kitty graphics nacen en `PickleHik3/termux-launcher` desde `2242b8c` (2026-07-28). Estrategia híbrida: renderer vendorizado en el fork, migración incremental al renderer oficial y revisión commit a commit de los fixes upstream.
- Parche completo contra `e2b18af`: `patches/0001-termux-kitty-ime.patch`
  (127 archivos, +29311/−4512 líneas; aplica limpio con `git apply --check`; conserva TIFF y adapta
  batching de bitmaps `b9b45eb` y overlays `e2b18af`, mientras `8f175af` ya estaba cubierto).
- Parche CI opcional: `patches/0002-ci-ime-build.patch` (2 archivos; aplica limpio y usa el tag `ime-opencode-1002-test`).
- Scripts opcionales de dashboard de shell: `extras/termux-home/`.

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk` |
| SHA-256 | `b32ba7dab7213c8bb5c405c93cb0134f50ccbf0a8306c8f1874b51745da5f1c3` |
| Tamaño | `38,738,167` bytes |
| package | `com.termux` |
| versionCode | `1002` |
| versionName | `0.118.3+2522c98` |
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
- CI Linux (commit `2522c98`):
  - Build push: run `50493540800` — success (`apt-android-7` y `apt-android-5`).
  - Unit tests push: run `50493540792` — success (incluye `:app:testDebugUnitTest`).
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

## Verificación de los cambios de `2522c98` (2026-12-19)

- APK compilado en CI, badging verificado (`com.termux`, `versionCode 1002`, `versionName 0.118.3+2522c98`, `arm64-v8a`), firma testkey verificada por CI/script y hash copiado a Descargas.
- Cobertura unitaria nueva en `ImePromptTextTest`:
  - pegado compacto `[Pasted ~N lines]` y detección de tokens;
  - borrado atómico con Backspace y conteo de operaciones de borrado;
  - movimiento de cursor izquierda/derecha alrededor del token;
  - word wrap de OpenCode con `[`, puntuación y espacios, y reconstrucción sin espacios fantasma.
- Rebase sobre `e2b18af`: parche de 127 archivos (+29311/−4512) verificado con `git apply --check` en checkout limpio; `TiffImage.java` restaurado y conectado en `TerminalBitmap.decodeByteArray(...)`; tests locales 14/14 en `terminal-view` y 147/147 en `terminal-emulator`; CI Linux `50493540800` (Build) y `50493540792` (Unit tests) en success.
- APK de `2522c98` descargado del draft `ime-opencode-1002-test` (borrado después), verificado con `scripts/verify-apk.sh` (`com.termux`, `versionCode 1002`, `versionName 0.118.3+2522c98`, `arm64-v8a`, firma testkey v1+v2, marcadores IME/Kitty/dashboard en DEX, SHA-256 `b32ba7da…f1c3`) y copiado a `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk`.
- Cambios de dashboard/overlay y arranque directo heredados de `e02738d` y reaplicados en el rebase; verificados por compilación CI, pendiente de confirmación manual en dispositivo del usuario para el flujo visual final (primer arranque con `show_native_home=false`, overlay nativo y pegado compacto real con Gboard en distintas posiciones).

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente/false por defecto.
- `log_level = 1` (Normal) → el `Logger.logDebug("opencode foreground=...")` no se emite.
- Se mantienen los logs compilados pero desactivados por defecto, para diagnóstico futuro.

## Riesgos residuales

- Estrategia híbrida: `terminal-emulator`/`terminal-view` proceden de Termux Launcher v1.3.0 y se mantienen vendorizados con atribución GPL-3.0-only; el rebase a `e2b18af` conserva TIFF (`TiffImage.java` + `TerminalBitmap.decodeByteArray`) y adapta batching (`b9b45eb`) y overlays (`e2b18af`) en `TerminalRenderer`/`TerminalBuffer`. Cada actualización futura de upstream debe revisarse commit a commit para no duplicar fixes ni perder Kitty/TIFF/IME.
- La geometría del prompt sigue asumiendo `startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`; revisar si OpenCode cambia la UI.
- El word wrap replica espacios y puntuación ASCII/español común; si OpenCode/OpenTUI cambia su segmentación Unicode de líneas, revisar `ImePromptText.wrap()` y añadir casos a `ImePromptTextTest`.
- El pegado compacto asume el comportamiento actual de OpenCode 2.x: token virtual `[Pasted ~N lines] ` con extmark atómico, Backspace que borra el token completo y expansión al pegar el mismo texto junto al token. Si OpenCode cambia `prompt.paste` o el renderizado del token, actualizar `ImePromptText`/`TerminalInputConnection`.
- La reconstrucción multilínea heurística en filas de ancho completo mantiene riesgo en prompts muy largos/ambiguos; se rechaza si el prompt toca el borde superior.
- Prefijos de placeholder en inglés de OpenCode; actualizar `ImePromptText.isPromptPlaceholderLine` si cambian.
- `versionCode 1002` y firma testkey deben respetarse; una instalación previa con `versionCode` mayor exige subir el nuestro antes de instalar encima.
