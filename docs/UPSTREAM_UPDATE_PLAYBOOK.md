# Playbook: actualizar Termux y reaplicar el parche IME + Kitty

Objetivo: cuando `termux/termux-app` o `PickleHik3/termux-launcher` publiquen cambios, actualizar la base manteniendo el renderizado Kitty/Sixel + cache de filas, el IME/Gboard, la firma y la posibilidad de instalar encima sin desinstalar.

## 0. Reglas antes de empezar

- **No desinstalar ni `pm clear`**. El APK nuevo debe tener la misma firma (`testkey_untrusted.jks`) y un `versionCode` igual o mayor que el instalado.
- La build de referencia usa `versionCode 1020`, igual que Termux Launcher v1.3.0 (`com.termux`). Si instalaste Termux Launcher o una build con `versionCode N`, el fork debe usar `>= N`.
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

### Termux Launcher (renderer Kitty/cache)

```bash
git remote add launcher https://github.com/PickleHik3/termux-launcher.git  # solo la primera vez
git fetch launcher --tags
git tag --sort=-creatordate | head -10
```

Anota el tag/commit nuevo de `PickleHik3/termux-launcher`. La referencia actual es `v1.3.0` = `67794593008a8b4e6cac1274085aaeb9347d1976`. Los módulos que se portan son:

- `terminal-emulator/src/main`
- `terminal-view/src/main`

## 2. Crear la rama desde la base de Termux

Opción A — reaplicar el parche completo sobre `termux/termux-app` nuevo:

```bash
git checkout -b ime-opencode-suggestions-<fecha> upstream/master
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch
```

`patches/0001-termux-kitty-ime.patch` está generado contra `29e2f153` y sustituye los módulos de terminal por los de Termux Launcher v1.3.0 + IME. Si `git apply` falla, `--3way` deja los conflictos en el índice.

Opción B — actualizar la rama existente:

```bash
git checkout ime-opencode-suggestions
git fetch upstream launcher --tags
git rebase --onto upstream/master <base-vieja> ime-opencode-suggestions
```

Si el rebase se vuelve caótico, usa `git rerere` y conserva una rama `backup-ime-*`.

## 3. Actualizar el renderer desde un Termux Launcher más nuevo

Si cambias el tag de Termux Launcher (por mejoras de Kitty/renderer):

1. Extrae o haz checkout del tag nuevo en un directorio temporal.
2. Sustituye en tu rama:
   - `terminal-emulator/src/main` por el del tag nuevo;
   - `terminal-view/src/main` por el del tag nuevo (incluye `res/`).
3. Vuelve a aplicar el bloque IME y los ajustes de compatibilidad (sección 4).
4. Conserva los tests adaptados y ejecuta la matriz de pruebas.

## 4. Resolver conflictos: mapa de puntos calientes

### `terminal-view/src/main/java/com/termux/view/TerminalView.java`

Es el archivo más grande (~6500 líneas con el renderer Launcher + IME). Al reemplazar por una versión nueva de Launcher, conserva íntegras estas piezas nuestras:

- Campos y helpers IME al inicio: `mUseTextInputType`, `mTextInputConnection`, `mPersistedText/Cursor`, `mHistoryIndex/Draft`, `mImeRestartPosted`, `requestImeRestart()`, `resetImeMirrorState()`, `setUseTextInputType()`, `pasteText()`.
- `onCreateInputConnection()`: rama `if (mUseTextInputType)` con `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial y creación de `TerminalInputConnection`.
- La clase interna `TerminalInputConnection` completa (espejo, sync por grafemas, historial, resync, `mHiddenPromptUi`, caret, toque, placeholder).
- `attachSession()`: reset del espejo si `mUseTextInputType`.
- `onScreenUpdated()`: llamada `mTextInputConnection.scheduleMirrorCheck(120)`.
- `sendMouseEventCode()`: interceptación del clic izquierdo con `handlePromptClickSynchronously()` y programación de `scheduleCursorSyncFromScreen()`/`scheduleMirrorResyncFromScreen()`.
- `onKeyDown()`: bloque `if (mUseTextInputType && mTextInputConnection != null)` para `DEL`, flechas planas, Enter y Escape; y `scheduleMirrorCheck(60)` tras `inputCodePoint()`.
- `inputCodePoint()`: `originalCodePoint` y limpieza del espejo con `Ctrl+C`.
- `onDetachedFromWindow()`: `removeCallbacks(mImeRestartRunnable)` y `mTextInputConnection.deactivate()` junto al cleanup de Launcher.
- Wrappers de compatibilidad con la app Termux estándar:
  - `setTypeface(Typeface newTypeface)` → `setTypeface(newTypeface, null)`;
  - `requestAutoFillUsername()` y `requestAutoFillPassword()` → `requestAutoFill(View.AUTOFILL_HINT_*)`.

### `terminal-view/src/main/java/com/termux/view/ImePromptText.java` y su test

Archivos nuevos completos; si upstream añade utilidades de texto/Unicode, revisa `WcWidth` y grafemas.

### `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java`

Debe conservarse `getScreenRowText(int externalRow)` (lectura de fila visible, recortando espacios finales). Si la versión nueva de Launcher trae un método equivalente, adapta `TerminalView.renderedPromptRow()`.

### `app/src/main/java/com/termux/app/TermuxActivity.java`

Conserva el bloque de detección de OpenCode en primer plano:

- campos `mOpencodeInputTypeHandler`, `mOpencodeInputTypeExecutor`, `mIsOpencodeForeground`, `mOpencodeInputTypeCheckInFlight`, `mOpencodeCheckerActive`, `mOpencodeInputTypeChecker`;
- arranque/parada en `onResume()`/`onStart()`/`onStop()`/`onDestroy()`;
- métodos `readProcFile`, `isOpencodeForeground`, `startOpencodeInputTypeCheck`, `applyOpencodeInputType`.

### `TermuxTerminalViewClient.java` y `TermuxTerminalSessionActivityClient.java`

- El pegado debe llamar `mActivity.getTerminalView().pasteText(text)`.
- `TermuxTerminalViewClient` debe sobrescribir:
  ```java
  @Override
  public void onPasteRequest(TerminalView view) { doPaste(); }
  ```
  para que el `doPaste()` del `TerminalView` de Launcher pase por el espejo.
- Importa `com.termux.view.TerminalView`.

### `termux-shared/.../TermuxTerminalSessionClientBase.java`

El módulo Launcher de `TerminalSessionClient` ya no declara `hasLogLevelDebug()/hasLogLevelVerbose()`; si vienen de upstream, elimina esos `@Override` (o adapta según la interfaz nueva) para que compile.

### `terminal-emulator/src/test` y `terminal-view/src/test`

- `ImePromptTextTest` se conserva.
- Adaptaciones necesarias con el módulo Launcher:
  - `TerminalTestCase`: constructor `new TerminalEmulator(mOutput, false, ...)` (`boldWithBright=false`);
  - `OperatingSystemControlTest`: payload OSC52 de 35000 bytes fijo (sin `TERMINAL_CONTROL_ARGS__DEFAULT_MAX_LENGTH`);
  - `KeyHandlerTest`: `KEYCODE_SYSRQ` devuelve `\033[32~` (comportamiento Launcher).

### `app/build.gradle` y `.github/workflows/`

- `versionCode`: igual o mayor que el instalado y que Termux Launcher; referencia actual `1020`.
- `versionName`: el workflow lo sobrescribe con `TERMUX_APP_VERSION_NAME="<version>+<sha>"`.
- Workflow: el tag del draft release es `ime-opencode-1020-test`; si cambia el `versionCode`, actualiza `TAG` y el título en `debug_build.yml`.
- Firma: **no cambies** `signingConfigs.debug` (`testkey_untrusted.jks`); certificado SHA-256 `b6da0148…48ee5e1`.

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
scripts/verify-apk.sh app/build/outputs/apk/debug/termux-app_*_arm64-v8a.apk 1020
```

Debe comprobar `com.termux`, `versionCode` esperado, `arm64-v8a`, firma v1+v2 con el certificado testkey, presencia en DEX de `isPromptPlaceholderLine`, `mHiddenPromptUi`, `KittyGraphicsProtocol` y `KittyLayerPainter`, y mostrar SHA-256.

Copia solo el APK final a `/sdcard/Download/termux-ime-opencode-1020-arm64.apk`, borra el draft release de prueba y limpia temporales.

## 7. Instalación y prueba real

1. Instala manualmente el APK encima de la build actual (no desinstales).
2. Si vienes de Termux Launcher, comprueba/restaura `~/.termux/termux.properties`:
   ```properties
   extra-keys = [[ESC, TAB, CTRL, ALT, LEFT, DOWN, UP, RIGHT, KEYBOARD]]
   ```
   y ejecuta `termux-reload-settings`. Termux Launcher reescribe ese archivo con claves `tool:` e iconos Nerd Font que Termux estándar no puede dibujar (fila de teclas vacía).
3. Verifica por ADB que la build instalada coincide con el APK:
   ```bash
   adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode=|lastUpdateTime=|firstInstallTime='
   P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
   adb exec-out cat "$P" | sha256sum
   sha256sum /sdcard/Download/termux-ime-opencode-1020-arm64.apk
   ```
4. Ejecuta la matriz de pruebas de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), en especial:
   - sesión nueva con placeholder y toque sobre él;
   - `/models` + Enter + escribir en `Search` (Gboard debe ver solo lo tecleado en `Search`, no `/models`);
   - escribir/borrar con Gboard y flechas/historial;
   - thumbnails/imágenes inline y scroll con muchas fotos (Kitty);
   - teclas extra visibles;
   - `/models` con Escape, cambio de pestaña/sesión, portapapeles y salida a shell normal.

## 8. Si el parche nuevo necesita cambios

- Regenera el parche completo contra la base upstream elegida, limitado a las rutas de la implementación (módulos de terminal, app, shared, gradle y CI):
  ```bash
  git diff <base-upstream>..ime-opencode-suggestions -- \
    terminal-emulator/src terminal-view/src \
    app/src/main/java/com/termux/app/TermuxActivity.java \
    app/src/main/java/com/termux/app/terminal/TermuxTerminalViewClient.java \
    app/src/main/java/com/termux/app/terminal/TermuxTerminalSessionActivityClient.java \
    app/build.gradle \
    termux-shared/src/main/java/com/termux/shared/termux/terminal/TermuxTerminalSessionClientBase.java \
    > patches/0001-termux-kitty-ime.patch
  ```
- Mantén actualizado `docs/REFERENCE_SNAPSHOT.md` (commit, `versionName`, `versionCode`, hash APK, tests).
- Nunca subas APKs ni keystores privados al repo público de documentación; usa el repositorio privado del fork para builds.
