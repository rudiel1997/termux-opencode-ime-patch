# Build, tests y verificación real

## 1. Pruebas unitarias locales (Termux o Linux)

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

Resultado esperado en la referencia `0f878ceb`:

- `:terminal-view`: **29 tests** (`ImePromptTextTest` 18 + `ImeImageAttachmentTest` 9 + `TerminalResizePolicyTest` 2), 0 fallos.
- `:terminal-emulator`: **229 tests**, 0 fallos (incluye `KittyGraphicsTest`, `KittyPlacementLayerTest` y `DecSetTest`).
- Total local: **258 tests**, 0 fallos.

`:app:testDebugUnitTest` en Termux/arm64 falla por el `aapt2` Linux x86_64 que descarga Gradle; esa tarea se valida en CI Linux. Para comprobar solo la compilación Java de la app en Termux puede usarse el `aapt2` de Termux:

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :app:compileDebugJavaWithJavac \
  -Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2 --offline
```

## 2. GitHub Actions / CI

El workflow `patches/0003-ci-official-kitty-build.patch`:

- `debug_build.yml`: builds `assembleDebug` para `apt-android-7` y `apt-android-5`; en la rama `ime-opencode-official-kitty` sube el APK `arm64-v8a` de `apt-android-7` a un draft release `ime-opencode-1002-official-kitty-test`.
- `run_tests.yml`: ejecuta tests en la rama.
- Los pasos `upload-artifact` originales se desactivan con `if: false` para evitar duplicados; puedes reactivarlos si prefieres artifacts en lugar de draft release.

Al pushear a la rama se disparan también runs `pull_request` duplicados si hay PR abierto; se pueden cancelar los `pull_request` dejando solo los `push`.

Runs de referencia históricos (`714e216f`; los commits `c3a1f18f`, `9abc29c0`, `026474dc`, `e3441792`, `036ac161`, `e30a9b82`, `12eb67dc`, `e5b79a1c`, `4d8281ab`, `85d7e78e`, `a82d981e`, `7933ff42`, `1404cafa` y `0f878ceb` aún no tienen run de CI propio):

- Build push: `50519908403` — success (`apt-android-7` y `apt-android-5`).
- Unit tests push: `50519908367` — success (incluye `:app:testDebugUnitTest`).

Comandos útiles:

```bash
gh run list --repo TU_USUARIO/TU_FORK --branch ime-opencode-official-kitty --limit 10 \
  --json databaseId,workflowName,event,status,conclusion,headSha,url

gh release download ime-opencode-1002-official-kitty-test -R TU_USUARIO/TU_FORK -p '*arm64-v8a.apk' -D /ruta/temporal
```

## 3. Build manual del APK

El workflow exporta estas variables antes de `./gradlew assembleDebug`:

```bash
SHA=$(git rev-parse --short=7 HEAD)
export TERMUX_APP_VERSION_NAME="0.118.3+$SHA"
export TERMUX_APK_VERSION_TAG="v0.118.3+$SHA-apt-android-7-github-debug"
export TERMUX_PACKAGE_VARIANT=apt-android-7
./gradlew assembleDebug
```

El APK queda en `app/build/outputs/apk/debug/termux-app_v0.118.3+<sha>-apt-android-7-github-debug_arm64-v8a.apk`.

## 4. Verificación del APK

Usa el script incluido:

```bash
bash scripts/verify-apk.sh /ruta/al/termux-app_..._arm64-v8a.apk
# opcional: pasar versionCode esperado como 2º argumento
bash scripts/verify-apk.sh /ruta/al/apk 1002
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
| versionCode | `1002` (referencia de esta línea; si el instalado es mayor, subir antes de instalar) |
| versionName | `0.118.3+<sha>` (referencia validada localmente `0.118.3+keyboard-ime-final-9`; la build `0f878ceb` usa `0.118.3+keyboard-ime-final-9`) |
| ABI | solo `arm64-v8a` (o al menos contiene `arm64-v8a` y es la que se instala) |
| Firma | v1+v2, certificado SHA-256 `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Código IME | `isPromptPlaceholderLine`, `mHiddenPromptUi`, `findPastedTokens`, `findPromptBorderPrefix`, `isPromptShapeAt`, `caretOffsetAtVisualColumn`, `onImeAnimationStart` y `mImeSnapshot` en alguna `classes*.dex` |
| Código dashboard/drawer | `openDashboardSession` y `session_detail` en alguna `classes*.dex`; recursos `drawer_title`, `ui_drawer_accent`, `drawer_background` en el APK |
| Código Kitty/rendimiento | `KittyImageCache`, `KittyPlacement`, `TerminalRowCache`, `readImageBytes` y `hasDisplayList` en alguna `classes*.dex` |
| Código adjuntos de imágenes | `ImeImageAttachment`, `ImagePasteBridge` y `Api25ImageContent` en alguna `classes*.dex` |
| Código selector de archivos | `AndroidFilePathResolver`, `enqueuePickedFiles` y `attachFilesFromPicker` en alguna `classes*.dex` |
| SHA-256 de referencia | `f8494dbf64635891bcf63db3aa3f22cb685dd4a389aa48dc559ca539d7cda64c` |

## 5. Instalación segura

1. Copia **solo** el APK final a `/sdcard/Download/termux-ime-opencode-1002-keyboard-ime-final9-arm64.apk` (o nombre equivalente). El APK histórico con Launcher `/sdcard/Download/termux-ime-opencode-1002-fix-arm64.apk` y las builds previas `termux-ime-opencode-1002-drawer-wip-arm64.apk`, `termux-ime-opencode-1002-agent-prompt-wip-arm64.apk`, `termux-ime-opencode-1002-attach-files-wip-arm64.apk`, `termux-ime-opencode-1002-image-paste-wip-arm64.apk` se conservan como respaldo, pero no son esta build.
2. Instálalo manualmente desde Android encima de la build actual. **Nunca desinstales ni borres datos.** Si el `versionCode` instalado es mayor que 1002 (por ejemplo una build previa 1020), Android rechazará la instalación: en ese caso sube `versionCode` en el fork y recompila.
3. No uses `adb install` en el mismo dispositivo donde corre la sesión OpenCode del agente; mataría la sesión.
4. Verifica que el APK instalado coincide byte a byte:

```bash
adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode=|lastUpdateTime=|firstInstallTime='
P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
adb exec-out cat "$P" | sha256sum
sha256sum /sdcard/Download/termux-ime-opencode-1002-keyboard-ime-final9-arm64.apk
```

## 6. Matriz de pruebas reales (ADB + pantalla)

Precondiciones: dispositivo arm64 con Termux/OpenCode instalados, Gboard visible, foco en Termux. Las pruebas son seguras: no envían prompts reales, no ejecutan comandos peligrosos, no salen de OpenCode y no modifican configuración de OpenCode.

> En el POCO de referencia (1280×2772, densidad 520, grid 60×30) se usaron taps ADB. En otro dispositivo, localiza las teclas por coordenadas de tu pantalla o usa el teclado real; no hace falta copiar coordenadas.

### 6.0 Arranque directo al dashboard e inicio nativo

1. Con `show_native_home=false` (preferencia `termux_home_options`), cierra Termux por completo y ábrelo: debe aparecer directamente el dashboard de shell (`TERMUX · ...`, sesiones recientes), **sin** MOTD/prompt nativo de Termux.
2. Comprueba que la sesión inicial se llama `Dashboard` y que al pulsar Enter/`q` en el dashboard queda un prompt de shell normal.
3. Activa **Inicio nativo al abrir** desde `Comandos` o desde el overlay: debe mostrarse el overlay nativo `Termux · Inicio` de inmediato; al desactivarlo debe ocultarse y guardar `show_native_home=false`.
4. Con el ajuste activado, cierra y reabre Termux: debe mostrarse el overlay nativo; con `Continuar terminal` debe verse la terminal normal.
5. Botones del drawer `Inicio`, `Actualizar` y `Comandos`: deben abrir dashboard, sesión de actualización (con confirmación si OpenCode está en primer plano) y paleta de comandos respectivamente.
6. Si instalaste `extras/termux-home/`, prueba `termux-dashboard`, `termux-update --check` y `[e] Espacio`/`[l] Logs`/`[r] Refrescar`/`[1-9]` sesiones recientes; si `sesame-root` está en el `PATH` o en `~/bin/sesame-root`, `[s] Sesame-root` debe ejecutarlo y salir del dashboard, y si falta debe avisar y volver al menú. El dashboard debe verse con paleta Tokyo Night, cartel grande `TERMUX` centrado encima de la cabecera (47 columnas a partir de 49; versión compacta de 35 entre 35 y 48; sin cartel por debajo de 35; con `NO_COLOR=1 termux-dashboard` se ve monocromo), cabecera de doble línea `TERMUX // modelo` / `Android`, barra de batería `[████…]`, sesiones `[n]` en dos líneas y acciones entre corchetes, sin desbordar el ancho de la terminal (probar al menos a 40, 48, 49 y 54 columnas). Al elegir `u` (Actualizar), al terminar debe aparecer «Pulsa Enter para volver al dashboard…»; pulsar Enter debe volver al menú actualizado y `q` salir a la terminal.
7. **Drawer nativo rediseñado (`e3441792`)**: abre el drawer desde el borde izquierdo o la tecla extra `DRAWER` y comprueba:
   - panel de 300dp con fondo `#181825` (noche) o `#EFF1F5` (día), esquinas derechas redondeadas y sombra; cabecera `◆ TERMUX` + `Panel rápido` y engranaje mauve a la derecha que abre Ajustes;
   - la sesión actual aparece como tarjeta redondeada con borde mauve, índice `1`, título `Dashboard` en una sola línea y debajo `~ · …` con elipsis (sin partirse en 3 líneas); con varias sesiones se ven tarjetas separadas y el punto `●`/`○` según estado;
   - las acciones se ven completas y con icono: `Teclado`, `Nueva sesión`, `Inicio`, `Actualizar`, `Comandos` (sin `Actuali…`/`Coman…`); probar clic y pulsación larga en `Teclado` y `Nueva sesión`, y el resto de acciones;
   - cambiar entre modo oscuro/claro y verificar la paleta Catppuccin Mocha/Latte sin texto ilegible.
8. Si actualizaste `extras/termux-home/`, comprueba que `Batería` coincide con el porcentaje real de la barra de estado (consulta en vivo; pulsa `r` para refrescar) y que las horas de prompt, sesiones y `Últ. actualización` se muestran en formato de 12 horas (`7:15 PM`).

### 6.0.1 Reposo/pantalla apagada y espacio al final del renglón (`036ac161`)

> **Validación registrada por el usuario (2026-12-24):** build `0.118.3+resume-ime-wip` con OpenCode 2.6.7; ambos casos pasaron («funcionó todo perfecto»).

1. **Volver del reposo:** con OpenCode mostrando varias filas de contenido (y repetir con Gboard visible y oculto), bloquea/apaga la pantalla con el botón de encendido, espera ~5–10 s y desbloquea volviendo a Termux. Todas las filas deben redibujarse completas; no debe quedar un bloque negro entre la barra de pestañas y la línea de estado/prompt. Repetir 3 veces y probar también cambiando de app y volviendo.
2. **Espacio al final exacto del renglón:** en el prompt de OpenCode, escribe hasta que la última palabra termine justo en la última columna útil del renglón (sin que haga salto automático) y pulsa espacio. La barra de Gboard debe pasar a sugerencias de la **palabra siguiente** (no quedarse en `queda / quedan / quedarán` ni formas de la palabra anterior). Continúa escribiendo la siguiente palabra: debe pasar al renglón siguiente y las sugerencias deben actualizarse con normalidad.
3. Repetir el paso 2 en un renglón intermedio, con palabras con acentos (`acción`, `después`) y tras pulsar Backspace para volver al límite del renglón; probar también tocar al final de la línea y seguir escribiendo. Comprobar que el espejo no pierde el espacio ni duplica texto.

### 6.0.2 Transiciones de teclado (`0f878ceb`, parche 0009)

> **Validación registrada:** el usuario confirmó en `33ceca72` el pan de OpenCode, en `4d8281ab` el cambio de sesión, en `85d7e78e` los diálogos y en `0f878ceb` la barra de pestañas, sesión nueva y toasts: «hasta ahora todo funciona bien».

1. Con OpenCode mostrando varias filas de conversación, oculta Gboard: el contenido debe subir/bajar pegado al teclado/extra keys sin reflow ni hueco negro; el prompt y la barra de estado deben quedar visibles justo encima del teclado. Vuelve a mostrarlo y repetir 3–4 ciclos rápidos, también mientras OpenCode responde.
2. Con Gboard visible, escribe, toca el prompt, mueve el cursor con flechas, selecciona texto y envía un mensaje corto: los toques deben caer en la fila correcta del layout desplazado y el espejo IME debe seguir sincronizado.
3. Haz el gesto de atrás lento sin soltar: el teclado no debe bajar ni moverse la interfaz hasta completar el gesto; al soltar debe ocultarse con el mismo pan suave.
4. Repite ocultar/mostrar en el dashboard de shell (`termux-dashboard`): al ocultar, el contenido nuevo debe alinearse con el viejo y el cartel grande `TERMUX` aparecer arriba con fundido sin banda negra prolongada; al mostrar, el layout corto debe subir con el teclado sin hueco ni duplicado.
5. Con el teclado desplegado, cambia varias veces entre una sesión normal (shell/dashboard) y la sesión de OpenCode, y también entre dos sesiones: no debe haber parpadeo, ni quedar la pantalla de OpenCode con solo las últimas líneas arriba y el resto negra. Repetir con el teclado oculto y alternando rápido.
6. Con el teclado desplegado en OpenCode, ejecuta `/models` y `/usage` (y otros diálogos con campo de búsqueda): el diálogo y su campo deben quedar visibles, poder escribir/filtrar y cerrar con `esc`, volviendo la vista al prompt inferior; ocultar/mostrar teclado debe seguir igual de fluido.
7. Con el teclado desplegado, provoca toasts de OpenCode (errores/avisos/información, p. ej. abrir editor sin `$EDITOR`): deben aparecer fijados bajo la barra de pestañas, sin depender del texto ni de la altura, y desaparecer al cerrarse/expirar; comprobar que la barra de pestañas y la línea de estado siguen visibles y que el prompt de una sesión nueva queda centrado entre ambas.
8. Comprobar que otras apps de pantalla alternativa (p. ej. `htop`/`vim`) mantienen el comportamiento normal de resize al mostrar el teclado (el modo de pan de altura completa está limitado a OpenCode en primer plano).
9. En `logcat`, con la build final no debe haber líneas `ImeAnim` ni archivo `.ime_probe`.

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

### 6.4 Pegado compacto y borrado del token

1. Copia un texto de 3+ líneas o >150 caracteres y pégalo en el prompt vacío (portapapeles de Termux o Gboard): debe aparecer `[Pasted ~N lines] ` (en OpenCode 2.x con `prompt.paste=compact`) y el cursor debe quedar **después** del espacio final, no al inicio del token.
2. Escribe inmediatamente al lado (`hola`) sin tocar la pantalla: deben aparecer sugerencias normales de Gboard y el texto debe insertarse después del token, no dentro/en medio.
3. Pulsa Backspace: debe borrar primero el espacio final y luego el token completo en un solo Backspace; el prompt debe quedar vacío/placeholder sin caracteres residuales. Prueba también mantener Backspace o borrar varias veces seguidas.
4. Repite el pegado en distintas posiciones del prompt: al inicio, en medio de una palabra/frase, antes/después de texto existente, con el prompt ocupando dos o más filas y cerca del borde derecho (donde OpenCode corta `[Pasted` / `~N lines]` por el wrap).
5. Con un token ya presente, pega el **mismo** texto justo al lado (cursor al final del token o después de su espacio): OpenCode expande el token al texto completo; verifica que el espejo/IME sigue pudiendo escribir y borrar normalmente.
6. Toca el token `[Pasted ~N lines]`: OpenCode lo expande al texto completo; comprueba que luego escribir/borrar en ese texto sigue funcionando.
7. Prueba pegar desde el menú contextual de Termux y desde el portapapeles de Gboard (si Gboard envía `commitText`/`replaceText`): ambos deben pasar por bracketed paste y comportarse igual.
8. Prueba pegar texto corto de 1-2 líneas (no compacto) y con CRLF: debe insertar saltos sin enviar el prompt ni corromper el espejo.

### 6.5 Renderizado de fotos / Kitty y primera carga

- En una sesión con varias imágenes adjuntas o tool results con imágenes, comprobar que los thumbnails inline se dibujan correctamente y que hacer scroll con muchas fotos no bloquea la UI.
- **Primera carga simultánea**: abrir una sesión con un lote de varias imágenes nuevas a la vez; el scroll debe seguir siendo fluido mientras se transmiten y decodifican (la decodificación inicial va a workers y el parseo base64 es en bloque).
- **Scroll y reaparición**: desplazarse por encima y debajo de imágenes ya vistas, cambiar entre buffers/sesiones y volver; las imágenes deben reaparecer desde caché sin parpadeo ni huecos.
- **Celdas que se limpian**: OpenTUI escribe espacios/borra celdas después de colocar la imagen; verificar que la imagen no desaparece ni se pestañea (capa de placements anclada a filas) y que el texto bajo la imagen no queda corrupto.
- **`DECSET 2026`**: con salida sincronizada activa, un frame Kitty partido en varios writes debe verse completo; si el cliente no envía reset, el timeout de 150 ms libera igualmente la pantalla.
- Abrir una imagen en el visor a pantalla completa (si la UI lo permite): debe renderizarse a resolución completa con Kitty.
- Capturar pantalla antes/después de una sesión con muchas imágenes para comparar; `dumpsys gfxinfo com.termux` y `dumpsys meminfo com.termux` opcionalmente para ver jank/CPU/memoria.
- Comprobar que el renderer Kitty y las cachés no afectan al teclado: Gboard, pegar y teclas extra deben seguir funcionando.

Mediciones de referencia de esta línea:

- Captura real con 30 PNG 1920×1080 en 10 tandas de 3 (build `a833ed3`, antes del fast path base64): 1560 frames, 31 janky (1,99 %), legacy 114 (7,31 %), p50 6 ms, p90 9 ms, p95 10 ms, p99 14 ms, GPU p50 2 ms/p99 4 ms, `High input latency` 1122, PSS ~126 MB, sin crashes.
- Benchmark JVM de decodificación base64 (`714e216f`): 2 097 152 caracteres → 51,2 ms por carácter frente a 2,5 ms en bloque (~20×).
- Confirmación del usuario tras `714e216f`: la primera carga de varias imágenes y el scroll mejoraron significativamente.

### 6.5.1 Adjuntos de imágenes desde el portapapeles (`c3a1f18f`)

1. Copia una imagen en Android (captura de pantalla, visor de fotos, navegador, etc.) y abre el prompt de OpenCode con Gboard visible.
2. Pulsa la sugerencia/panel de portapapeles de Gboard: debe aparecer un chip `[Image N]` en el prompt (sin ruta ni Base64 visibles) y el cursor debe quedar después del espacio del chip; al enviar, OpenCode debe recibir el adjunto.
3. Verifica que en `cache/opencode-paste/` se crea un archivo `.png/.jpg/.gif/.webp/.avif` privado de Termux; la ruta no debe aparecer como texto en el prompt.
4. Repite desde las acciones de Termux (`PASTE`, menú de pegado, `Ctrl+Alt+V`, botón central del ratón o `Ctrl+V` con OpenCode al frente): si el portapapeles contiene imagen compatible, debe adjuntar; si contiene texto, debe seguir el pegado normal actual.
5. Con texto ya escrito (incluida composición/acentos/emoji): pega una imagen y comprueba que no se pierde el texto, que el cursor queda tras `[Image N] ` y que Gboard sigue sincronizado al seguir escribiendo o borrar. Prueba también selección de texto y pegado de texto normal después.
6. Si Gboard permite seleccionar varias imágenes, prueba que se encolen/adjunten todas en orden (límites de OpenCode: 32 rutas / 20 MB por lote); si no aparece la opción, anota que Gboard no la ofrece en ese dispositivo/versión.
7. Comprueba que un formato no soportado (p. ej. HEIC) o una imagen >20 MB no pega una ruta como texto ni altera el comportamiento previo.
8. Validación inicial registrada: captura pegada desde Gboard → `[Image 1]` y archivo `/data/user/0/com.termux/cache/opencode-paste/pasted-1797713997839-2.jpg`; el usuario confirmó que la imagen se ve correctamente en OpenCode.

### 6.5.2 Adjuntar archivos desde More (`9abc29c0`)

1. Con OpenCode en primer plano, mantén presionado el terminal y pulsa `More…`: debe aparecer **«Adjuntar archivos…»**; en shell normal no debe aparecer.
2. Pulsa la opción y comprueba que se abre el selector nativo de Android con selección múltiple.
3. Selecciona un archivo compatible ≤20 MB (imagen, PDF, SVG o vídeo con `rich_media`): debe copiarse a `cache/opencode-paste/` con nombre saneado y aparecer el chip correspondiente (`[Image N]`, `[PDF N]`, `[Video N]` o `[SVG: nombre]`), con el cursor después del espacio.
4. Si el modelo activo no soporta esa modalidad (p. ej. PDF con DeepSeek V4.1 Flash), OpenCode mostrará `Cannot read "…" (this model does not support pdf input)`; el archivo debe seguir existiendo y siendo legible en su ruta temporal. Cambia a un modelo con soporte PDF para validar el envío completo.
5. Selecciona un archivo incompatible (p. ej. `.docx`, `.zip`) o >20 MB desde Internal storage/Downloads/DCIM/Termux home: no debe copiarse; debe insertarse su ruta real Android como texto visible, una por línea, después de los chips compatibles. Verifica que OpenCode puede leer esa ruta con sus herramientas.
6. Selecciona una mezcla de compatibles e incompatibles: primero los chips, luego las rutas visibles separadas por saltos de línea.
7. Selecciona un archivo desde un proveedor en nube sin ruta local accesible: debe mostrarse un toast de error y omitirse, sin bloquear los demás archivos.
8. Cancela el selector sin elegir nada: el prompt no debe cambiar.
9. Validación registrada: `User_guide.pdf` seleccionado → copia `/data/user/0/com.termux/cache/opencode-paste/User_guide.pdf` (2.634.853 bytes, PDF 1.4 de 10 páginas, SHA-256 `6db96e93…58c9f`) y chip `[PDF 1]`; el modelo DeepSeek mostró el error de modalidad PDF, pero el archivo fue accesible y su texto extraíble localmente con Python/pypdf.

### 6.5.3 Agente distinto de Build y prompt del shell (`026474dc` / dashboard)

1. En OpenCode, cambia a un agente diferente de Build (p. ej. Jailbreak, Plan o uno personalizado), escribe un prompt y envíalo: el espejo de Gboard debe vaciarse y mostrar el placeholder, sin conservar el texto enviado.
2. Crea una pestaña nueva de OpenCode con el **mismo agente**, escribe un borrador distinto y vuelve a la pestaña anterior: el espejo debe mostrar el prompt vacío o el borrador de esa pestaña, nunca el texto de la otra sesión.
3. Escribe `/models`, abre el diálogo y ciérralo con Escape con un agente no-Build: el prompt debe quedar vacío y detectable sin depender de `Build`/`esc`.
4. En una sesión de shell nueva con el prompt de `extras/termux-home/termux-home.sh`, escribe un comando parcial y pulsa ↑/↓ varias veces: la línea debe reemplazarse limpiamente sin restos del borrador anterior (`adb connect 192.16pkg install opencode` ya no debe aparecer).
5. En el dashboard, pulsa `r` o vuelve a abrirlo: el refresco de batería/IP debe lanzar una sola tanda de consultas Termux:API, actualizar `~/.cache/termux-home/status` y no crear un nuevo `termux-plugin_execution_command.log`.

### 6.6 Menús, picker y sesiones

- Escribir `/models`, abrir con Enter, mover con ↓/↑, cancelar con Escape sin seleccionar modelo; el prompt debe quedar vacío y sin texto fantasma.
- Escribir `@` y cancelar con Backspace/Escape; verificar que las flechas no se roban cuando hay lista abierta.
- Escribir un borrador, cambiar de pestaña/sesión con `Alt+↓`/`Alt+↑` o `Ctrl+Tab`, y volver: no debe aparecer texto viejo en la sesión nueva ni perderse el borrador donde corresponda.
- Probar `Ctrl+C` solo con un borrador desechable (OpenCode puede guardar borrador en `prompt-history.jsonl`); el espejo debe quedar vacío y la pantalla limpia.

### 6.7 Teclado, foco y ciclo de vida

- Ocultar y mostrar Gboard con la tecla de teclado extra: el foco y el prompt deben mantenerse.
- Salir a Home y volver a Termux con un borrador inocuo: el espejo no debe duplicar ni borrar texto.
- Salir de OpenCode a shell normal (solo cuando ya no necesites la sesión del agente): verificar que el teclado vuelve a `TYPE_NULL` (sin sugerencias ni barra de Gboard) y que shell normal funciona (Enter, Ctrl+C, flechas, pegado).
- Pegar texto multilínea (LF y CRLF) desde el portapapeles: debe insertar saltos sin enviar el prompt.

### 6.8 Logs/privacidad

- Con la preferencia *Debugging → Terminal View Key Logging* apagada (default) y `log_level` Normal, `adb logcat` no debe mostrar líneas `IME:`, `TerminalView` ni `ImeAnim`; la build final tampoco escribe `.ime_probe`.
- No hace falta activar logs para usar la app; solo para diagnosticar un fallo futuro.

## 7. Cómo capturar evidencia sin ensuciar el dispositivo

- Temporales propios solo en `/data/data/com.termux/files/usr/tmp/opencode/<carpeta>`.
- En `/sdcard` solo debe quedar el APK final en `/sdcard/Download/`.
- Capturas: `adb exec-out screencap -p > "$T/pantalla.png"` y recortar/escalar localmente; borrar `$T` al terminar.
- Borrar el draft release de prueba (`gh release delete <tag> -R <repo> --yes`) y no dejar APKs en la raíz del repo.
