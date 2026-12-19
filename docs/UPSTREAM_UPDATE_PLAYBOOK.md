# Playbook: actualizar Termux y reaplicar el parche IME + Kitty + dashboard

Objetivo: cuando `termux/termux-app` o `PickleHik3/termux-launcher` publiquen cambios, actualizar la base manteniendo el renderizado Kitty/Sixel + cache de filas, el IME/Gboard (incluido pegado compacto), el dashboard Termux Home, la firma y la posibilidad de instalar encima sin desinstalar. La estrategia es híbrida: el renderer de Termux Launcher sigue vendorizado en nuestro fork (sin dependencia de compilación/ejecución) y solo se portan piezas o fixes concretos, revisando antes si upstream ya los cubre.

## 0. Reglas antes de empezar

- **No desinstalar ni `pm clear`**. El APK nuevo debe tener la misma firma (`testkey_untrusted.jks`) y un `versionCode` igual o mayor que el instalado.
- El fork mantiene `versionCode 1002` como referencia de esta línea de pruebas. Si tu dispositivo tiene instalado un `versionCode` mayor (por ejemplo `1020` de builds previas de Termux Launcher o builds privadas antiguas), Android rechazará instalar encima: sube `versionCode` en `app/build.gradle` (y el `TAG` del workflow) antes de compilar. La firma testkey no se toca.
- Trabaja siempre en una rama (`ime-opencode-suggestions` o una nueva por versión); no toques `master` de upstream.
- Haz backup de la rama/parches actuales antes de tocar nada:
  ```bash
  git branch backup-ime-$(date +%Y%m%d)
  ```
- No instales el APK por ADB en el dispositivo donde corre la sesión de OpenCode; pásalo a `/sdcard/Download/` e instálalo manualmente.
- No modifiques la configuración ni los datos de OpenCode.

## 1. Traer las bases nuevas

### Termux upstream

```bash
git remote add upstream https://github.com/termux/termux-app.git  # solo la primera vez
git fetch upstream --tags
git log -1 --oneline upstream/master
```

Verifica que la base siga teniendo Sixel:

```bash
git ls-tree -r --name-only upstream/master | grep -E 'TerminalSixel|ITermImage'
```

Base de referencia actual: `e2b18af452cd4a67e349e85a2de74b226613717b`.

### Termux Launcher (renderer Kitty/cache)

```bash
git remote add launcher https://github.com/PickleHik3/termux-launcher.git  # solo la primera vez
git fetch launcher --tags
git tag --sort=-creatordate | head -10
```

Anota el tag/commit nuevo de `PickleHik3/termux-launcher`. La referencia actual es `v1.3.0` = `67794593008a8b4e6cac1274085aaeb9347d1976`; las clases Java de Kitty graphics nacieron en ese fork a partir del commit `2242b8c` (`2026-07-28`). Los módulos cuyo código se portó originalmente son:

- `terminal-emulator/src/main`
- `terminal-view/src/main`

En el flujo híbrido **no se reemplazan estos módulos completos en cada actualización**: se revisan los commits nuevos y se porta solo la pieza necesaria, conservando nuestros cambios locales (IME, dashboard, TIFF, batching/overlays).

## 2. Crear la rama desde la base de Termux

Opción A — reaplicar el parche completo sobre `termux/termux-app` nuevo:

```bash
git checkout -b ime-opencode-suggestions-<fecha> upstream/master
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0002-ci-ime-build.patch
```

`patches/0001-termux-kitty-ime.patch` está generado contra `e2b18af` y sustituye los módulos de terminal por los de Termux Launcher v1.3.0 + IME + dashboard. Si `git apply` falla, `--3way` deja los conflictos en el índice. `patches/0002-ci-ime-build.patch` añade la rama al CI y el draft release `ime-opencode-1002-test`.

Opción B — actualizar la rama existente:

```bash
git checkout ime-opencode-suggestions
git fetch upstream launcher --tags
git rebase --onto upstream/master <base-vieja> ime-opencode-suggestions
```

Si el rebase se vuelve caótico, usa `git rerere` y conserva una rama `backup-ime-*`.

## 3. Revisar cambios nuevos de Termux o Termux Launcher (flujo híbrido)

El renderer vive vendorizado en nuestro fork como código derivado de Termux Launcher v1.3.0,
con los ajustes propios (IME/dashboard), el soporte TIFF restaurado y los fixes upstream de
bitmaps adaptados. Para actualizar:

1. Actualiza la base de `termux/termux-app` y examina los commits nuevos de
   `terminal-emulator/src/main`, `terminal-view/src/main` y de la app. Clasifica cada uno:
   - **ya cubierto** por el renderer de Launcher (no duplicar);
   - **necesita adaptación** al renderer cacheado (portar solo la pieza);
   - **exclusivo del renderer antiguo** (descartar o estudiar si aporta algo).
2. No sustituyas los módulos completos por los de un tag nuevo de Termux Launcher a ciegas. Si
   un commit nuevo de Launcher/kitty aporta una capacidad necesaria, haz checkout del commit
   exacto, porta solo esa pieza y anota el commit/atribución en `THIRD_PARTY_NOTICES.md`.
3. Mantén siempre el bloque IME, el dashboard, `TiffImage.java` y
   `TerminalBitmap.decodeByteArray(...)` (detección TIFF), además del batching de celdas bitmap
   contiguas (`drawBitmapRun()`/`TerminalBuffer.setSixelRect(...)`) y los overlays de
   selección/cursor (`drawBitmapOverlayRange()`) si sigues usando el renderer cacheado.
4. Ejecuta tests locales/CI y la matriz de pruebas (sección 5 y [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md)),
   incluyendo la visualización de thumbnails con muchas fotos y, si tocas `TerminalBitmap`, una
   prueba TIFF.

Ejemplo del rebase a `e2b18af` (2026-12-19):

- `8f175af` (texto a la izquierda de un bitmap): ya cubierto por el renderer de Termux Launcher;
  no se duplicó.
- `b9b45eb` (batching de celdas bitmap contiguas): adaptado con `TerminalRenderer.drawBitmapRun()`
  y `TerminalBuffer.setSixelRect(int, long, Rect)`.
- `e2b18af` (overlays de selección/cursor sobre celdas bitmap): adaptado con
  `drawBitmapOverlayRange()` en los caminos directo y cacheado de `TerminalRenderer`.

## 4. Resolver conflictos: mapa de puntos calientes

### `terminal-view/src/main/java/com/termux/view/TerminalView.java`

Es el archivo más grande (~6500 líneas con el renderer Launcher + IME). Al reemplazar por una versión nueva de Launcher, conserva íntegras estas piezas nuestras:

- Campos y helpers IME al inicio: `mUseTextInputType`, `mTextInputConnection`, `mPersistedText/Cursor`, `mPersistedPastedTokenPayloads`, `mHistoryIndex/Draft`, `mImeRestartPosted`, `requestImeRestart()`, `resetImeMirrorState()`, `setUseTextInputType()`, `pasteText()`.
- `onCreateInputConnection()`: rama `if (mUseTextInputType)` con `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial y creación de `TerminalInputConnection`.
- La clase interna `TerminalInputConnection` completa:
  - espejo, sync por grafemas, historial, resync, `mHiddenPromptUi`, caret, toque, placeholder;
  - helpers de tokens compactos (`reconcilePastedTokenPayloads`, `findAdjacentPastedTokenToExpand`, `expandPastedTokenInMirror`, `setPastedTokenPayload`);
  - `moveTerminalCursor()` con transiciones de cursor atómicas, `syncEditorToTerminal()` con `deletionUnitCount()`, `handleCursorKeyFromView()` con `previousCursorOffset`/`nextCursorOffset`;
  - `pasteIntoMirror()/pasteIntoMirrorRange()` (bracketed paste, compactación, expansión de token repetido) y enrutado de `commitText()`/`replaceText()` por `shouldRouteAsOpenCodePaste()`;
  - `deleteSurroundingTextInternal()` y borrado atómico de tokens;
  - `findPromptCaretCell()` leyendo el cursor real del emulador (no por contraste de color);
  - `handlePromptClickSynchronously()` con expansión de token y clic nativo reenviado a OpenCode.
- `attachSession()`: reset del espejo si `mUseTextInputType`.
- `onScreenUpdated()`: llamada `mTextInputConnection.scheduleMirrorCheck(120)`.
- `sendMouseEventCode()`: interceptación del clic izquierdo con `handlePromptClickSynchronously()`; el clic se reenvía igualmente a OpenCode.
- `onKeyDown()`: bloque `if (mUseTextInputType && mTextInputConnection != null)` para `DEL`, flechas planas, Enter y Escape; y `scheduleMirrorCheck(60)` tras `inputCodePoint()`.
- `inputCodePoint()`: `originalCodePoint` y limpieza del espejo con `Ctrl+C`.
- `onDetachedFromWindow()`: `removeCallbacks(mImeRestartRunnable)` y `mTextInputConnection.deactivate()` junto al cleanup de Launcher.
- Wrappers de compatibilidad con la app Termux estándar:
  - `setTypeface(Typeface newTypeface)` → `setTypeface(newTypeface, null)`;
  - `requestAutoFillUsername()` y `requestAutoFillPassword()` → `requestAutoFill(View.AUTOFILL_HINT_*)`.

### `terminal-view/src/main/java/com/termux/view/ImePromptText.java` y su test

Archivos nuevos completos (14 tests). Si upstream añade utilidades de texto/Unicode, revisa `WcWidth` y grafemas. Piezas clave que actualizar si cambia OpenCode:

- `wrap()` con oportunidades de corte tras espacios y puntuación (`[ ] ( ) { } - . , : ; ! ? / \` y variantes Unicode comunes), sin romper símbolos como `_ = @ ~ + * & % $ # ^ | < > ' "`.
- `isCompactPasteText()`/`mirrorPasteText()`, `findPastedTokens()`, `pastedTokenContainingOffset()`, `pastedTokenEndingAt()`, `pastedTokenBeforeCursor()`, `expandDeletionOverPastedTokens()`, `deletionUnitCount()`, `previousCursorOffset()`, `nextCursorOffset()`.
- `reconstructRenderedLines()` con soporte de wrap suave tras puntuación sin insertar espacio fantasma.

### `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java`

Debe conservarse `getScreenRowText(int externalRow)` (lectura de fila visible, recortando espacios finales) y `setSixelRect(int, long, Rect)` reutilizable para el batching de celdas bitmap contiguas. Si la versión nueva de Launcher trae métodos equivalentes, adapta `TerminalView.renderedPromptRow()` y `TerminalRenderer.drawBitmapRun()`.

### `terminal-emulator/src/main/java/com/termux/terminal/TerminalBitmap.java` y `TiffImage.java`

- Conserva `TiffImage.java` del upstream y la detección TIFF en `TerminalBitmap.decodeByteArray(...)`; las llamadas de decodificación deben pasar por `decodeByteArray` para no perder TIFF.
- Los `catch` de decodificación usan `Throwable` porque los decodificadores nativos/Android pueden lanzar errores además de excepciones.
- Al tocar `TerminalRenderer`, mantén `drawBitmapRun()` y `drawBitmapOverlayRange()` (caminos directo y cacheado) y la invalidación del nodo de imágenes cuando cambia cursor o selección.

### `app/src/main/java/com/termux/app/TermuxActivity.java` y recursos de la app

Conserva:

- **Detección de OpenCode en primer plano**: campos `mOpencodeInputTypeHandler`, `mOpencodeInputTypeExecutor`, `mIsOpencodeForeground`, `mOpencodeInputTypeCheckInFlight`, `mOpencodeCheckerActive`, `mOpencodeInputTypeChecker`; arranque/parada en `onResume()`/`onStop()`/`onDestroy()`; métodos `readProcFile`, `isOpencodeForeground`, `findOpencodeChildInPgrp`, `isOpencodeCommand`, `startOpencodeInputTypeCheck`, `applyOpencodeInputType`; `refreshContextualExtraKeys()`.
- **Dashboard/inicio**: `PREFS_HOME_OPTIONS`/`KEY_SHOW_NATIVE_HOME`, `isNativeHomeEnabled()`, `setNativeHomeEnabled()`, `toggleNativeHome()`, `maybeShowNativeHome()`, `showNativeHomeOverlay()`, `hideNativeHomeOverlay()`, `setQuickActionsView()`, `openDashboardSession()`, `openUpdateSession()`, `requestPackageUpdate()`, `showCommandPalette()`.
- **Arranque directo**: en `onServiceConnected()`, si no hay sesiones y `!isNativeHomeEnabled()`, llamar `openDashboardSession()` (con fallback a `addNewSession()` si no se creó ninguna sesión); si hay failsafe o inicio nativo activo, `addNewSession()`.
- **Recursos**: `activity_termux.xml` (drawer/overlay `native_home_overlay`/botones), `item_terminal_sessions_list.xml`, iconos `ic_dashboard/ic_update/ic_commands`, `values/colors.xml`, `values-night/colors.xml`, `styles.xml`, `themes.xml`, `strings.xml`, y los mismos ajustes en `values-night/themes.xml`.

### `TermuxTerminalViewClient.java` y `TermuxTerminalSessionActivityClient.java`

- El pegado debe llamar `mActivity.getTerminalView().pasteText(text)`.
- `TermuxTerminalViewClient` debe sobrescribir:
  ```java
  @Override
  public void onPasteRequest(TerminalView view) { doPaste(); }
  ```
  para que el `doPaste()` del `TerminalView` de Launcher pase por el espejo.
- `TermuxTerminalSessionActivityClient` conserva `addToolSession()` para abrir dashboard/update en una sesión nueva con nombre y comando.
- Importa `com.termux.view.TerminalView`.

### `TermuxSessionsListViewController.java`, `TermuxTerminalExtraKeys.java` y `termux-shared`

- `TermuxSessionsListViewController` y `item_terminal_sessions_list.xml`: estado/acción de sesión en la lista.
- `TermuxTerminalExtraKeys`: layouts contextuales (`extra-keys` vs `extra-keys-shell`), claves especiales `DASHBOARD`, `UPDATE`, `COMMANDS`, `PASTE`, `DRAWER`, `SCROLL`, y `mLastExtraKeysSpec` para no recargar si no cambia la matriz.
- `termux-shared`: `ExtraKeysConstants` (alias especiales), `TermuxPropertyConstants`/`TermuxSharedProperties` (`extra-keys-shell` y su valor por defecto).

### `TermuxTerminalSessionClientBase.java`

El módulo Launcher de `TerminalSessionClient` ya no declara `hasLogLevelDebug()/hasLogLevelVerbose()`; si vienen de upstream, elimina esos `@Override` (o adapta según la interfaz nueva) para que compile.

### `terminal-emulator/src/test` y `terminal-view/src/test`

- `ImePromptTextTest` se conserva (14 tests en la referencia actual).
- Adaptaciones necesarias con el módulo Launcher:
  - `TerminalTestCase`: constructor `new TerminalEmulator(mOutput, false, ...)` (`boldWithBright=false`);
  - `OperatingSystemControlTest`: payload OSC52 de 35000 bytes fijo (sin `TERMINAL_CONTROL_ARGS__DEFAULT_MAX_LENGTH`);
  - `KeyHandlerTest`: `KEYCODE_SYSRQ` devuelve `\033[32~` (comportamiento Launcher).

### `app/build.gradle` y `.github/workflows/`

- `versionCode`: referencia actual `1002`; si el dispositivo tiene un `versionCode` instalado mayor, súbelo a `>= N`.
- `versionName`: `0.118.3` en `app/build.gradle`; el workflow lo sobrescribe con `TERMUX_APP_VERSION_NAME="<version>+<sha>"`.
- Workflow: el tag del draft release es `ime-opencode-1002-test`; si cambia el `versionCode`, actualiza `TAG` y el título en `debug_build.yml`.
- Firma: **no cambies** `signingConfigs.debug` (`testkey_untrusted.jks`); certificado SHA-256 `b6da0148…48ee5e1`.

### `extras/termux-home/` (fuera del APK)

Los scripts del dashboard de shell (`termux-home.sh`, `termux-dashboard`, `termux-update`, `config.sh`, `bashrc.snippet`) no están en el parche de la app. Si actualizas el dashboard en tu dispositivo, copia la versión actualizada al repo público en `extras/termux-home/` y documenta cambios en `extras/termux-home/README.md`.

## 5. Compilar y ejecutar tests

Local en Termux:

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

- `:app:testDebugUnitTest` en Termux/arm64 falla por el `aapt2` Linux x86_64; se valida en CI Linux.
- Para comprobar la compilación Java de la app localmente:
  ```bash
  ./gradlew :app:compileDebugJavaWithJavac \
    -Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2 --offline
  ```
- En CI Linux deben pasar `Build push` y `Unit tests push` (con `:app:testDebugUnitTest`, `:terminal-view` y `:terminal-emulator`).

Build de APK: ver [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md).

## 6. Verificar el APK

```bash
bash scripts/verify-apk.sh app/build/outputs/apk/debug/termux-app_*_arm64-v8a.apk 1002
```

Debe comprobar `com.termux`, `versionCode` esperado, `arm64-v8a`, firma v1+v2 con el certificado testkey, presencia en DEX de `isPromptPlaceholderLine`, `mHiddenPromptUi`, `findPastedTokens`, `openDashboardSession`, `KittyGraphicsProtocol` y `KittyLayerPainter`, y mostrar SHA-256.

Copia solo el APK final a `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk`, borra el draft release de prueba y limpia temporales.

## 7. Instalación y prueba real

1. Instala manualmente el APK encima de la build actual (no desinstales).
2. Verifica por ADB que la build instalada coincide con el APK:
   ```bash
   adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode=|lastUpdateTime=|firstInstallTime='
   P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
   adb exec-out cat "$P" | sha256sum
   sha256sum /sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk
   ```
3. Ejecuta la matriz de pruebas de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), en especial:
   - arranque con dashboard directo e inicio nativo desactivado, y overlay nativo con el ajuste activado;
   - sesión nueva con placeholder y toque sobre él;
   - `/models` + Enter + escribir en `Search` (Gboard debe ver solo lo tecleado en `Search`, no `/models`);
   - escribir/borrar con Gboard y flechas/historial;
   - pegado compacto `[Pasted ~N lines]`: escribir al lado, Backspace del token completo, pegar en varias posiciones/wrap, pegar el mismo texto junto al token y tocar el token;
   - thumbnails/imágenes inline y scroll con muchas fotos (Kitty);
   - `/models` con Escape, cambio de pestaña/sesión, portapapeles y salida a shell normal.

## 8. Si el parche nuevo necesita cambios

- Regenera el parche completo contra la base upstream elegida, limitado a las rutas de la implementación (módulos de terminal, app completa con recursos, shared y gradle; excluye `BACKUP.md` y `.github/workflows`, que van en el parche CI):
  ```bash
  git diff <base-upstream>..ime-opencode-suggestions -- \
    app/build.gradle app/src/main \
    terminal-emulator/src/main terminal-emulator/src/test \
    terminal-view/src \
    termux-shared/src \
    > patches/0001-termux-kitty-ime.patch

  git diff <base-upstream>..ime-opencode-suggestions -- \
    .github/workflows/debug_build.yml .github/workflows/run_tests.yml \
    > patches/0002-ci-ime-build.patch
  ```
- Verifica que ambos aplican limpios sobre un checkout limpio de la base:
  ```bash
  git apply --check patches/0001-termux-kitty-ime.patch
  git apply --check patches/0002-ci-ime-build.patch
  ```
- Mantén actualizado `docs/REFERENCE_SNAPSHOT.md` (commit, `versionName`, `versionCode`, hash APK, tests) y `THIRD_PARTY_NOTICES.md` si cambia la procedencia del código.
- Nunca subas APKs ni keystores privados al repo público de documentación; usa el repositorio privado del fork para builds.
