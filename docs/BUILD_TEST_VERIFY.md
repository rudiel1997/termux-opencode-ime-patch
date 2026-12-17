# Build, tests y verificación real

## 1. Pruebas unitarias locales (Termux o Linux)

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

Resultado esperado en la referencia `5e33767`:

- `:terminal-view`: **10 tests** (`ImePromptTextTest`), 0 fallos.
- `:terminal-emulator`: **147 tests**, 0 fallos.

`:app:testDebugUnitTest` en Termux/arm64 falla por el `aapt2` Linux x86_64 que descarga Gradle; esa tarea se valida en CI Linux. Para comprobar solo la compilación Java de la app en Termux puede usarse el `aapt2` de Termux:

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :app:compileDebugJavaWithJavac \
  -Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2 --offline
```

## 2. GitHub Actions / CI

El workflow `patches/0002-ci-ime-build.patch`:

- `debug_build.yml`: builds `assembleDebug` para `apt-android-7` y `apt-android-5`; en la rama `ime-opencode-suggestions` sube el APK `arm64-v8a` de `apt-android-7` a un draft release `ime-opencode-1020-test`.
- `run_tests.yml`: ejecuta tests en la rama.
- Los pasos `upload-artifact` originales se desactivan con `if: false` para evitar duplicados; puedes reactivarlos si prefieres artifacts en lugar de draft release.

Al pushear a la rama se disparan también runs `pull_request` duplicados si hay PR abierto; se pueden cancelar los `pull_request` dejando solo los `push`.

Runs de referencia (`5e33767`):

- Build push: `50132888757` — success.
- Unit tests push: `50132888578` — success.

Comandos útiles:

```bash
gh run list --repo TU_USUARIO/TU_FORK --branch ime-opencode-suggestions --limit 10 \
  --json databaseId,workflowName,event,status,conclusion,headSha,url

gh release download ime-opencode-1020-test -R TU_USUARIO/TU_FORK -p '*arm64-v8a.apk' -D /ruta/temporal
```

## 3. Build manual del APK

El workflow exporta estas variables antes de `./gradlew assembleDebug`:

```bash
SHA=$(git rev-parse --short=7 HEAD)
export TERMUX_APP_VERSION_NAME="0.118.0+$SHA"
export TERMUX_APK_VERSION_TAG="v0.118.0+$SHA-apt-android-7-github-debug"
export TERMUX_PACKAGE_VARIANT=apt-android-7
./gradlew assembleDebug
```

El APK queda en `app/build/outputs/apk/debug/termux-app_v0.118.0+<sha>-apt-android-7-github-debug_arm64-v8a.apk`.

## 4. Verificación del APK

Usa el script incluido:

```bash
scripts/verify-apk.sh /ruta/al/termux-app_..._arm64-v8a.apk
# opcional: pasar versionCode esperado como 2º argumento
scripts/verify-apk.sh /ruta/al/apk 1020
```

Equivalente manual (en Termux funciona el paquete `aapt`/`apksigner` de Termux; los binarios Android SDK x86_64 no corren en arm64):

```bash
aapt dump badging apk.apk | grep -E "^package:|^sdkVersion:|^targetSdkVersion:|^native-code:"
unzip -l apk.apk | awk '/ lib\// {print $4}' | cut -d/ -f2 | sort -u
apksigner verify --verbose --print-certs apk.apk
sha256sum apk.apk
```

Comprobaciones mínimas:

| Campo | Valor de referencia |
|---|---|
| package | `com.termux` |
| versionCode | `1020` (o igual/mayor que el instalado; Termux Launcher usa 1020) |
| versionName | `0.118.0+<sha>` (referencia `0.118.0+5e33767`) |
| ABI | solo `arm64-v8a` (o al menos contiene `arm64-v8a` y es la que se instala) |
| Firma | v1+v2, certificado SHA-256 `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Código IME | `isPromptPlaceholderLine` y `mHiddenPromptUi` en alguna `classes*.dex` |
| Código Kitty | `KittyGraphicsProtocol` y `KittyLayerPainter` en alguna `classes*.dex` |
| SHA-256 de referencia | `e24634f062823436935895849bc8a89259b7116bbd61b0d2901ca1c49fb1cc7f` |

## 5. Instalación segura

1. Copia **solo** el APK final a `/sdcard/Download/termux-ime-opencode-1020-arm64.apk` (o nombre equivalente).
2. Instálalo manualmente desde Android encima de la build actual. **Nunca desinstales ni borres datos.**
3. No uses `adb install` en el mismo dispositivo donde corre la sesión OpenCode del agente; mataría la sesión.
4. Si vienes de Termux Launcher, recuerda que pudo reescribir `~/.termux/termux.properties`. Restaura:
   ```properties
   extra-keys = [[ESC, TAB, CTRL, ALT, LEFT, DOWN, UP, RIGHT, KEYBOARD]]
   ```
   y ejecuta `termux-reload-settings` (o reabre la app). Sin esto, la fila de teclas extra puede salir vacía porque las claves `tool:` e iconos Nerd Font de Termux Launcher no existen en Termux estándar.
5. Verifica que el APK instalado coincide byte a byte:

```bash
adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode=|lastUpdateTime=|firstInstallTime='
P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
adb exec-out cat "$P" | sha256sum
sha256sum /sdcard/Download/termux-ime-opencode-1020-arm64.apk
```

## 6. Matriz de pruebas reales (ADB + pantalla)

Precondiciones: dispositivo arm64 con Termux/OpenCode instalados, Gboard visible, foco en Termux. Las pruebas son seguras: no envían prompts reales, no ejecutan comandos peligrosos, no salen de OpenCode y no modifican configuración de OpenCode.

> En el POCO de referencia (1280×2772, densidad 520, grid 60×30) se usaron taps ADB. En otro dispositivo, localiza las teclas por coordenadas de tu pantalla o usa el teclado real; no hace falta copiar coordenadas.

### 6.1 Placeholder de sesión nueva

1. Crear una sesión nueva de OpenCode sin afectar la actual:
   - atajo leader por defecto: `Ctrl+X` y luego `n` (`session.new`), o desde la UI;
   - en el POCO se usó `adb shell input keycombination KEYCODE_CTRL_LEFT KEYCODE_X` seguido de `KEYCODE_N`.
2. Captura pantalla: debe verse `Ask anything… "<ejemplo>"` en gris y el cursor bloque al inicio.
3. La barra de Gboard debe mostrar iconos de herramientas (portapapeles, lápiz/traducción, micrófono…), **no** sugerencias extrañas tipo `me / y / a` ni palabras del placeholder.
4. Tocar sobre una palabra del placeholder (p. ej. `"TODO"`): la barra de Gboard debe seguir limpia; no debe aparecer `TODO / codebase` ni moverse el caret del espejo.
5. Escribir `hola` con taps de Gboard: el prompt debe mostrar `hola` y sugerencias normales (`hola / Hola / holaaa` o las de tu idioma).
6. Borrar las 4 letras con Backspace de Gboard: debe volver el placeholder gris y la barra de Gboard debe recuperar los iconos, sin restos.
7. Pulsar Backspace una vez más con el placeholder visible: no debe corromper nada ni desaparecer el placeholder.
8. Cerrar la pestaña nueva con `Ctrl+X` y `w` (`session.tab.close`) y verificar que vuelves a la sesión original sin cambios.

### 6.2 Diálogo de comando con barra de búsqueda (`/models`)

1. En una pestaña nueva, escribir `/models` con Gboard y pulsar Enter (botón azul de Gboard o tecla Enter).
2. Debe abrirse `Select model` con el campo `Search` vacío (`[Search]`).
3. Escribir `de` con Gboard: el campo debe mostrar `de` y las sugerencias de Gboard deben ser `de / dè / se` (o las de tu idioma), **no** `modelsde` ni palabras provenientes de `/models`.
4. Pulsar Escape: el diálogo se cierra y el prompt vuelve vacío; la barra de Gboard no debe conservar texto del diálogo.
5. Cerrar la pestaña nueva con `Ctrl+X`, `w` y volver a la sesión original.

### 6.3 Escritura, sugerencias y edición

- Escribir texto ASCII (`hola`, `mundo`), acentos (`ñ`, `á`, `ü`) y un emoji complejo (`❤️`, `👍🏽`, `👨‍👩‍👧‍👦`).
- Aceptar una sugerencia de Gboard tocándola: debe reemplazar la palabra completa sin duplicar ni dejar restos.
- Tocar dentro de una palabra del prompt real: el caret visible y el de Gboard deben quedar alineados; escribe una letra y verifica que se inserta en esa posición.
- Backspace dentro de una palabra y borrado con selección; flechas ←/→, Home/End; verifica que no se parten grafemas.
- Prompt largo (>51 y >150 caracteres) con espacios y varias líneas (`Shift+Enter`): wrap, scroll interno, toque en filas visibles y borrado.
- Historial: con borrador inocuo, ↑ debe cargar la última entrada y ↓ recuperar el borrador; borrar todo y ↑ de nuevo debe recargar la última (no saltar a la anterior).
- No confirmes nada con Enter si no quieres enviar prompts reales; si pruebas Enter, usa un texto inocuo y ten en cuenta que puede guardarse en el historial.

### 6.4 Renderizado de fotos / Kitty

- En una sesión con varias imágenes adjuntas o tool results con imágenes, comprobar que los thumbnails inline se dibujan correctamente y que hacer scroll con muchas fotos no bloquea la UI como ocurría con Sixel.
- Abrir una imagen en el visor a pantalla completa (si la UI lo permite): debe renderizarse a resolución completa con Kitty (o Sixel/Kitty según el terminal).
- Capturar pantalla antes/después de una sesión con muchas imágenes para comparar; `dumpsys gfxinfo com.termux` opcionalmente para ver jank/CPU.
- Comprobar que los módulos del renderer nuevo no afectan al teclado: Gboard, pegar y teclas extra deben seguir funcionando.

### 6.5 Menús, picker y sesiones

- Escribir `/models`, abrir con Enter, mover con ↓/↑, cancelar con Escape sin seleccionar modelo; el prompt debe quedar vacío y sin texto fantasma.
- Escribir `@` y cancelar con Backspace/Escape; verificar que las flechas no se roban cuando hay lista abierta.
- Escribir un borrador, cambiar de pestaña/sesión con `Alt+↓`/`Alt+↑` o `Ctrl+Tab`, y volver: no debe aparecer texto viejo en la sesión nueva ni perderse el borrador donde corresponda.
- Probar `Ctrl+C` solo con un borrador desechable (OpenCode puede guardar borrador en `prompt-history.jsonl`); el espejo debe quedar vacío y la pantalla limpia.

### 6.6 Teclado, foco y ciclo de vida

- Ocultar y mostrar Gboard con la tecla de teclado extra: el foco y el prompt deben mantenerse.
- Salir a Home y volver a Termux con un borrador inocuo: el espejo no debe duplicar ni borrar texto.
- Salir de OpenCode a shell normal (solo cuando ya no necesites la sesión del agente): verificar que el teclado vuelve a `TYPE_NULL` (sin sugerencias ni barra de Gboard) y que shell normal funciona (Enter, Ctrl+C, flechas, pegado).
- Pegar texto multilínea (LF y CRLF) desde el portapapeles: debe insertar saltos sin enviar el prompt.
- Verificar que la fila de teclas extra muestra `ESC`, `TAB`, `CTRL`, `ALT`, flechas y teclado; si aparece vacía, revisar `~/.termux/termux.properties` (ver sección 5).

### 6.7 Logs/privacidad

- Con la preferencia *Debugging → Terminal View Key Logging* apagada (default) y `log_level` Normal, `adb logcat` no debe mostrar líneas `IME:` ni `TerminalView`.
- No hace falta activar logs para usar la app; solo para diagnosticar un fallo futuro.

## 7. Cómo capturar evidencia sin ensuciar el dispositivo

- Temporales propios solo en `/data/data/com.termux/files/usr/tmp/opencode/<carpeta>`.
- En `/sdcard` solo debe quedar el APK final en `/sdcard/Download/`.
- Capturas: `adb exec-out screencap -p > "$T/pantalla.png"` y recortar/escalar localmente; borrar `$T` al terminar.
- Borrar el draft release de prueba (`gh release delete <tag> -R <repo> --yes`) y no dejar APKs en la raíz del repo.
