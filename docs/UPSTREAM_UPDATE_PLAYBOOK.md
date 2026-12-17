# Playbook: actualizar Termux y reaplicar el parche IME

Objetivo: cuando `termux/termux-app` publique cambios (nuevo `master` o release), actualizar la base manteniendo Sixel, el IME/Gboard, la firma y la posibilidad de instalar encima sin desinstalar.

## 0. Reglas antes de empezar

- **No desinstalar ni `pm clear`**. El APK nuevo debe tener la misma firma (`testkey_untrusted.jks`) y `versionCode` igual o mayor que el instalado.
- Trabaja siempre en una rama (`ime-opencode-suggestions` o una nueva por versión); no toques `master` de upstream.
- Haz backup de la rama/parches actuales antes de tocar nada:
  ```bash
  git branch backup-ime-$(date +%Y%m%d)
  ```
- No instales el APK por ADB en el dispositivo donde corre la sesión de OpenCode; pásalo a `/sdcard/Download/` e instálalo manualmente.
- No modifiques la configuración ni los datos de OpenCode. Todo el parche es de Termux.

## 1. Traer la base nueva de Termux

```bash
git remote add upstream https://github.com/termux/termux-app.git  # solo la primera vez
git fetch upstream --tags
git log -1 --oneline upstream/master
```

Comprueba que la base sigue teniendo Sixel:

```bash
git ls-tree -r --name-only upstream/master | grep -E 'TerminalSixel|ITermImage'
git show upstream/master:terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java | grep -n -i sixel | head
```

- Si `upstream/master` trae Sixel (como el `29e2f153` de referencia), úsalo como base.
- Si quieres una release estable que aún no trae Sixel, hay dos opciones:
  1. usar `upstream/master` (recomendado para el fork personal), o
  2. usar el tag estable y aplicar antes los commits Sixel oficiales de `upstream/master` (o mantener la base Sixel del fork anterior).

## 2. Crear la rama nueva desde la base

Opción A — reaplicar el parche sobre la base nueva (recomendado para cambios grandes):

```bash
git checkout -b ime-opencode-suggestions-<fecha> upstream/master
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-ime-opencode.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0001-ime-opencode.patch
```

Si `git apply` falla en algún archivo, `--3way` deja los conflictos en el índice para resolverlos a mano. Alternativa: usar `git apply --reject` y revisar los `.rej`.

Opción B — fusionar/rebase de tu rama existente:

```bash
git checkout ime-opencode-suggestions
git fetch upstream
git rebase --onto upstream/master <base-vieja> ime-opencode-suggestions
```

Si el rebase se vuelve caótico, usa `git rerere` y conserva como referencia la rama `backup-ime-*`.

## 3. Resolver conflictos: mapa de puntos calientes

### `terminal-view/src/main/java/com/termux/view/TerminalView.java`

Es el archivo más grande (≈1650 líneas añadidas). Al resolver conflictos, conserva íntegras estas piezas:

- Campos y helpers de estado IME al inicio de la clase: `mUseTextInputType`, `mTextInputConnection`, `mPersistedText/Cursor`, `mHistoryIndex/Draft`, `mImeRestartPosted`, `requestImeRestart()`, `resetImeMirrorState()`, `setUseTextInputType()`, `pasteText()`.
- En `onCreateInputConnection()`: rama `if (mUseTextInputType)` con `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial y creación de `TerminalInputConnection`.
- La clase interna `TerminalInputConnection` completa (espejo, sync, historial, resync, caret, toque, placeholder).
- En `onScreenUpdated()`: llamada `mTextInputConnection.scheduleMirrorCheck(120)` al final.
- En `sendMouseEventCode()`: interceptación del clic izquierdo con `handlePromptClickSynchronously()` y llamadas a `scheduleCursorSyncFromScreen()`/`scheduleMirrorResyncFromScreen()`.
- En `onKeyDown()`: bloque `if (mUseTextInputType && mTextInputConnection != null)` para `DEL`, flechas planas, Enter, Escape; y el `scheduleMirrorCheck(60)` tras `inputCodePoint()`.
- En `inputCodePoint()`: limpieza del espejo con `Ctrl+C`.
- Si upstream tocó los métodos de teclado, pegado, selección o cursor, mantén nuestras llamadas dentro de las ramas existentes y vuelve a ejecutar los tests.

### `terminal-view/src/main/java/com/termux/view/ImePromptText.java`

Archivo nuevo completo. Si upstream no lo toca, no debería dar conflicto; si se añaden utilidades de texto/Unicode en `terminal-emulator`, revisa que `WcWidth` siga disponible.

### `terminal-view/src/test/java/com/termux/view/ImePromptTextTest.java`

Archivo nuevo completo. Al cambiar anchos/grafemas/placeholder, actualiza los tests.

### `terminal-emulator/src/main/java/com/termux/terminal/TerminalBuffer.java`

Solo debe conservarse el método `getScreenRowText(int externalRow)` (lectura de fila visible, recortando espacios finales). Si upstream añade algo parecido, prefiere su método si devuelve el texto renderizado equivalente y adapta `renderedPromptRow()`.

### `app/src/main/java/com/termux/app/TermuxActivity.java`

Conserva:

- imports nuevos (`Handler`, `Looper`, `InputMethodManager`, `FileInputStream`, `StandardCharsets`, `ExecutorService`, `Executors`);
- campos `mOpencodeInputTypeHandler`, `mOpencodeInputTypeExecutor`, `mIsOpencodeForeground`, `mOpencodeInputTypeCheckInFlight`, `mOpencodeCheckerActive` y `mOpencodeInputTypeChecker`;
- en `onResume()` / `onStart()`: arranque del checker;
- en `onStop()`: parada y `removeCallbacks`;
- en `onDestroy()`: `shutdownNow()`;
- métodos `readProcFile`, `isOpencodeForeground`, `startOpencodeInputTypeCheck`, `applyOpencodeInputType`.

Si upstream cambia el ciclo de vida o la detección de sesión actual, mantén el chequeo en hilo trabajador y aplica el resultado solo en el hilo principal si la sesión activa no cambió.

### `app/src/main/java/com/termux/app/terminal/TermuxTerminalViewClient.java` y `TermuxTerminalSessionActivityClient.java`

Solo debe conservarse el cambio de pegado:

```java
mActivity.getTerminalView().pasteText(text);
```

en lugar de llamar directamente a `mEmulator.paste(text)` / `session.getEmulator().paste(text)`. Si upstream añade más sitios de pegado, pásalos también por `pasteText()`.

### Workflows (`.github/workflows/`)

`patches/0002-ci-ime-build.patch` añade:

- la rama `ime-opencode-suggestions` en `on.push.branches` de `debug_build.yml` y `run_tests.yml`;
- permiso `contents: write`;
- un paso que sube el APK `arm64-v8a` a un draft release `ime-opencode-1003-test`;
- `if: false` en los `upload-artifact` originales para no duplicar artefactos (opcional; puedes quitarlo si prefieres artifacts normales).

Al cambiar el `versionCode`/tag, actualiza el nombre del draft release en el workflow (por ejemplo `ime-opencode-1004-test`) o usa un tag por versión.

## 4. Ajustar `versionCode`, `versionName` y firma

En `app/build.gradle`:

- `versionCode`: debe ser **igual o mayor** que el `versionCode` instalado y, si quieres seguir pudiendo instalar builds oficiales futuras encima, no lo infles más de lo necesario. Referencia: `v0.118.3` oficial es `1002`; la build IME usa `1003`.
  - Si instalas una build oficial con `versionCode` `N > fork actual`, sube el fork a `N` o `N+1` (Android rechaza `INSTALL_FAILED_VERSION_DOWNGRADE` si bajas).
  - Si cambias el número del draft release en el workflow, actualiza también `TAG` en `debug_build.yml`.
- `versionName`: el workflow lo sobrescribe con `TERMUX_APP_VERSION_NAME="<version>+<sha>"`; para builds manuales exporta `TERMUX_APP_VERSION_NAME` igual que el workflow.
- Firma: **no cambies** `signingConfigs.debug` (`testkey_untrusted.jks`). Verifica que el APK resultante tenga certificado SHA-256:
  `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1`.

## 5. Compilar y ejecutar tests

Local en Termux:

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

- En Termux, `:app:testDebugUnitTest` falla por el `aapt2` Linux x86_64 (no ejecutable en arm64); es normal.
- En CI Linux debe correr `:app:testDebugUnitTest` además de `:terminal-view` y `:terminal-emulator`.
- Si añades tests o tocas `ImePromptText`/placeholder, ejecuta el test concreto:
  ```bash
  ./gradlew :terminal-view:testDebugUnitTest --tests com.termux.view.ImePromptTextTest --offline
  ```

Build:

```bash
./gradlew assembleDebug
# o el workflow de GitHub Actions de la rama
```

## 6. Verificar el APK antes de pasarlo al teléfono

```bash
scripts/verify-apk.sh app/build/outputs/apk/debug/termux-app_*_arm64-v8a.apk
```

Debe comprobar:

- `package: name='com.termux'` y `versionCode` esperado;
- `native-code: 'arm64-v8a'` y que no haya otras ABIs en `lib/`;
- firma v1+v2 verificada con el certificado `b6da0148…48ee5e1`;
- `classes2.dex` contiene `isPromptPlaceholderLine` (si falta, el parche no se aplicó);
- SHA-256 impreso para apuntarlo.

Copia solo el APK final a `/sdcard/Download/` (no dejes temporales en `/sdcard`), borra el draft release de prueba si lo usaste y limpia temporales propios.

## 7. Instalación y prueba real

1. Instala el APK manualmente desde Android encima de la build actual (no desinstales).
2. Verifica por ADB que la build instalada coincide con el APK:
   ```bash
   adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode='
   P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
   adb exec-out cat "$P" | sha256sum
   sha256sum /sdcard/Download/termux-ime-opencode-1003-arm64.apk
   ```
3. Ejecuta la matriz de pruebas de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), especialmente:
   - sesión nueva con placeholder (no debe contaminar Gboard ni el espejo);
   - toque en placeholder no debe sugerir sus palabras;
   - escribir/borrar con Gboard deja el prompt y las sugerencias limpias;
   - abrir/cerrar sesión nueva con `<leader>w` (`Ctrl+X`, `w`) vuelve a la sesión original;
   - escribir texto real, flechas, historial, `/models` y cancelar con Escape;
   - comprobar que el keyboard sigue siendo `TYPE_CLASS_TEXT` con OpenCode y que al salir a shell normal se restaura `TYPE_NULL`.

## 8. Si el parche nuevo necesita cambios

- Actualiza la guía/parche en este repo con el diff limpio contra la nueva base:
  ```bash
  git diff upstream/master..ime-opencode-suggestions > patches/0001-ime-opencode.patch
  ```
  (o regenera solo los 7 archivos IME para no arrastrar cambios de upstream).
- Mantén el snapshot de referencia actualizado en `docs/REFERENCE_SNAPSHOT.md` (commit, `versionName`, hash APK, tests).
- Nunca subas APKs ni keystores privados al repo público de documentación; usa el repositorio privado del fork para builds.

## 9. Cuando Termux cambie de versión: checklist rápida

- [ ] `upstream/master` descargado y con Sixel verificado.
- [ ] Rama nueva creada; backup de la anterior.
- [ ] `patches/0001-ime-opencode.patch` aplicado con `--3way` y conflictos resueltos.
- [ ] `TerminalBuffer.getScreenRowText` presente.
- [ ] Tests locales `:terminal-view` y `:terminal-emulator` en verde.
- [ ] CI `:app:testDebugUnitTest` y Build en verde.
- [ ] `versionCode` >= instalado; testkey intacta; APK verificado.
- [ ] Prueba real en POCO/Termux: placeholder, Gboard, toque, historial, `/models`, portapapeles, salida a shell.
- [ ] Draft release borrado y temporales limpios.
