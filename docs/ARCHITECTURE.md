# Arquitectura de la implementación IME/Gboard para OpenCode en Termux

La idea central es engañar de forma controlada al IME: mientras OpenCode está en primer plano, `TerminalView` se presenta como un editor de texto normal (`TYPE_CLASS_TEXT`) con un `Editable` espejo, pero cada cambio del espejo se traduce a bytes/teclas del PTY y cada frame de OpenCode se usa para corregir el espejo y el cursor.

## Archivos que toca el parche

`patches/0001-termux-kitty-ime.patch` (contra `termux-app 29e2f153`) es la implementación completa. Se compone de dos capas:

1. **Renderer y protocolos de imagen** (port de Termux Launcher v1.3.0, commit `6779459`): reemplaza `terminal-emulator/src/main` y `terminal-view/src/main` completos (Kitty graphics, Sixel/iTerm, `KittyGraphicsProtocol`, `KittyImageStore`, `KittyPlacement`, `KittyUnicodePlaceholder`, `KittyLayerPainter`, `TerminalRenderer` cacheado, `RowRenderCache`, `TerminalRowNodes`, recursos de `terminal-view`, tests adaptados). Ver [RENDERING_KITTY.md](RENDERING_KITTY.md).
2. **IME/Gboard sobre esa base**:
   - `TerminalView.java`: bloque IME re-aplicado sobre el `TerminalView` de Termux Launcher (`TerminalInputConnection`, espejo, resync, prompt/caret/placeholder, `mHiddenPromptUi`, toque, teclado, historial y portapapeles), más wrappers de compatibilidad (`setTypeface(Typeface)`, `requestAutoFillUsername/Password`).
   - `ImePromptText.java` y `ImePromptTextTest.java`: utilidades puras y 10 tests JVM.
   - `TerminalBuffer.java`: `getScreenRowText(int)` añadido al buffer del renderer nuevo.
   - `TermuxActivity.java`: detección de OpenCode en primer plano vía `/proc` en hilo trabajador y activación de `TerminalView.setUseTextInputType()`.
   - `TermuxTerminalViewClient.java` / `TermuxTerminalSessionActivityClient.java`: pegado a través de `TerminalView.pasteText()`; `onPasteRequest()` redirige al `doPaste()` del renderer nuevo.
   - `TermuxTerminalSessionClientBase.java`: se eliminan `@Override hasLogLevelDebug()/hasLogLevelVerbose()` porque la interfaz del módulo Launcher ya no los declara.
   - `app/build.gradle`: `versionCode 1020`.
   - `terminal-emulator/src/test`: adaptaciones mínimas para el módulo Launcher (`boldWithBright=false`, payload OSC52 de 35000, expectativa `\033[32~` para SYSRQ).

`patches/0002-ci-ime-build.patch` solo añade la rama al CI y el draft release `ime-opencode-1020-test`.

## Flujo general

```text
OpenCode dibuja su prompt en la pantalla del terminal
        │
        ├── TerminalBuffer.getScreenRowText() lee filas renderizadas
        │
        ▼
TerminalView (resync cada ~120/240 ms y tras acciones locales + settle 350 ms)
        │ compara pantalla con espejo IME
        ├── prompt vacío / placeholder atenuado ──► espejo = "" + restartInput
        ├── prompt visible real ──► adopta texto, espacios finales y caret
        └── multilínea visible ──► reconstruye si es seguro; si no, resync
        │
        ▼
TerminalInputConnection (Editable espejo + selección/composición)
        │ Gboard: teclas, sugerencias, autocorrección, voz, portapapeles
        ├── commitText / setComposing / replace / delete / paste
        │   normaliza CRLF/CR → LF y aplica diff por grafemas (syncRange)
        ▼
mTermSession.write(...) / handleKeyCode(...) ──► PTY de OpenCode
```

Y en sentido inverso, cuando el usuario toca la pantalla o mueve el cursor:

- `TerminalView` intercepta el toque si cae dentro de la caja del prompt, calcula la fila visual y la columna con `ImePromptText.wrap()` y mueve el caret real de OpenCode con `Ctrl+A`/`Ctrl+E` + flechas (o flechas relativas en multilínea), actualizando el espejo y verificando el caret después.
- Las flechas `↑/↓` y el historial se manejan solo cuando el prompt es dueño del foco y no hay autocompletado/menú abierto.

## 1. Detección de OpenCode en primer plano

En `TermuxActivity`:

- `isOpencodeForeground(shellPid)` lee `/proc/<shell>/stat` para obtener `tpgid` (grupo de proceso en primer plano) y `/proc/<tpgid>/cmdline`; devuelve verdadero si contiene `/lib/opencode/` o `/bin/opencode`.
- El chequeo corre cada 500 ms en un `ExecutorService` de un hilo; el resultado se aplica en el hilo principal solo si la sesión activa no cambió.
- `applyOpencodeInputType(boolean)` solo actúa en transiciones: guarda `mIsOpencodeForeground`, llama `mTerminalView.setUseTextInputType(opencodeForeground)` y luego `InputMethodManager.restartInput(mTerminalView)`.
- `onStart()` activa el chequeo; `onStop()` lo desactiva y quita callbacks; `onDestroy()` apaga el executor.
- Cuando `mUseTextInputType` cambia, `TerminalView.setUseTextInputType()` limpia el espejo persistido (`mPersistedText`, `mPersistedCursor`, historial) para no arrastrar texto de una sesión o modo anterior.
- El cambio de tipo de entrada está en `TerminalView.onCreateInputConnection()`:
  - con `mUseTextInputType`: `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial persistida;
  - sin él: se conserva el comportamiento normal de Termux (`TYPE_NULL` o variante de password según preferencias).

## 2. `TerminalInputConnection`: el espejo IME

`TerminalInputConnection extends BaseInputConnection` mantiene un `Editable` propio (el que lee Gboard vía `getTextBeforeCursor`, `getTextAfterCursor`, `getEditable`, etc.).

Estado importante:

- `mActive`: la conexión solo actúa si sigue siendo la actual (`isCurrentConnection()` comprueba `mActive && mTextInputConnection == this`). Al crear una conexión nueva se desactiva la anterior y se cancelan sus runnables.
- `mSyncedText` / `mCursorPos`: último texto y cursor que ya se enviaron al PTY.
- `mPersistedText` / `mPersistedCursor` (en `TerminalView`): sobreviven a la recreación de la conexión (por ejemplo al volver de Home), para que el espejo reaparezca sin perder texto.
- `mLastPromptSignature`: firma barata de la caja del prompt para no repetir trabajo en cada redraw.
- `mCachedLayoutText` / `mCachedLayoutColumns` / `mCachedLayout`: caché de `wrap()`.
- `mExpectedCaret` / `mExpectedCaretText`: verificación pendiente tras movimientos optimizados con `Ctrl+A`/`Ctrl+E`.

### Edición normal

`commitText`, `setComposingText`, `finishComposingText`, `replaceText`, `deleteSurroundingText`, `deleteSurroundingTextInCodePoints`:

1. Normalizan `\r\n` y `\r` a `\n` (`normalizeImeText`).
2. Dejan que `BaseInputConnection` modifique el `Editable`/spans de composición.
3. Llaman `syncEditorToTerminal()`.

`syncEditorToTerminal()`:

- Marca acción local (`markLocalImeAction()`), reinicia el estado de historial y compara `mSyncedText` con el texto actual.
- Calcula el rango cambiado con `ImePromptText.syncRange()`, que expande ambos extremos a clústeres de grafema completos (no parte emojis ZWJ, tonos de piel, banderas, combinantes, etc.).
- Mueve el cursor del terminal al final del rango viejo con flechas (`\x1b[C` / `\x1b[D`, una por clúster), envía un DEL (`0x7F`) por cada clúster eliminado, escribe el texto añadido (`sendTextChunkToTerminal`, conserva `\n`/`\t` y descarta controles C0/C1 no seguros) y coloca el cursor en la nueva posición.
- Actualiza `mSyncedText`, `mCursorPos`, `mPersistedText`, `mPersistedCursor`, notifica la selección al IME (`notifyImeSelection`) y programa un mirror check.

`pasteIntoMirror()` se usa desde `TerminalView.pasteText()` (portapapeles de Termux y pegado del IME):

- Si hay selección en el espejo, la reemplaza y sincroniza;
- llama `mEmulator.paste(rawText)` para respetar bracketed-paste de Termux;
- inserta el texto normalizado en el espejo y actualiza estado.

`deleteBackwardInEditor()` borra un clúster de grafema (o la selección) del espejo y sincroniza.

### Composición y selección

- `notifyImeSelection()` llama `InputMethodManager.updateSelection(view, selStart, selEnd, compStart, compEnd)`; se programa en un runnable aparte (`notifyImeSelectionPosted`) para no reentrar en callbacks del IME.
- `finishComposingText()` mantiene el texto en el espejo (no lo vacía como el camino `TYPE_NULL`); simplemente cierra la composición y sincroniza.
- `requestImeRestart()` está *posted* fuera del callback del IME y usa `imm.restartInput(view)` para que Gboard descarte contexto/composición vieja cuando OpenCode limpia el prompt por su cuenta.
- `resetImeMirrorState()` / `resetEditorState()` limpian espejo, cursor, spans, historial, callbacks pendientes y `mLastPromptSignature`; `resetEditorState(false)` no reinicia el IME (para usos internos).

## 3. `ImePromptText`: geometría y Unicode

Clase pura (sin dependencias de Android) para poder testearla en JVM:

- `codePointWidth()` / `clusterWidth()` / `displayWidth()`: ancho en columnas por clúster de grafema; los clústeres con presentación emoji (VS16, modificadores de tono, ZWJ, banderas, keycaps) miden 2 columnas, los combinantes no suman ancho extra.
- `nextBoundary` / `previousBoundary` / `snapBefore` / `snapAfter` / `graphemeCount`: límites de grafema compatibles con Android/OpenTUI.
- `wrap(text, width)`: envuelve como OpenCode en filas visuales (`Layout` con `count`, `rowStarts`, `rowEnds`), cortando por el último espacio que cabe o por límite de columnas sin partir clústeres.
- `visualColumnToOffset` / `offsetToVisualColumn`: convierten columnas de terminal a offsets UTF-16 (y viceversa).
- `findVisibleBase(layout, current, visibleLines)`: encuentra qué fila visual está arriba cuando OpenCode limita la altura del prompt y hace scroll interno.
- `reconstructRenderedLines(lines, width)`: reconstruye texto desde filas renderizadas; si una fila corta y la siguiente palabra habría cabido, asume `\n` explícito; si no, asume wrap por espacio.
- `syncRange(old, new)`: rango mínimo de reemplazo alineado a grafemas.
- `isPromptPlaceholderLine(line)`: reconoce los textos placeholder de OpenCode (`Ask anything… "…"`, `Run a command… "…"`, y la variante antigua `Ask anything, / for commands, @ for context…`). El chequeo de estilo/color se hace en `TerminalView`.

## 4. Geometría y detección del prompt en pantalla

OpenCode dibuja una caja con borde izquierdo y footer. El código asume la geometría observada y la recalcula si deja de validar:

- `startCol = 5`, ancho útil = `columns - 9`.
- `renderedPromptRow(row)` = `getScreenRowText(row).substring(5)` sin espacios finales.
- `promptBorderPrefix(rows, lastTextRow)`: busca el prefijo de borde en el footer (`lastTextRow + 2`) y comprueba que la fila de texto lo comparte.
- `footerLooksLikePrompt`: el footer contiene `Build` o `esc `.
- `promptShapeAt(rows, lastTextRow)`: valida con footer o con el borde inferior (`lastTextRow + 3`, buscando `▀`/`▄`).
- `findPromptLastTextRow(rows)`: prueba primero `rows.length - 1 - mPromptRowFromBottom` (por defecto 6) y, si falla, escanea de abajo hacia arriba y reaprende el offset.
- `promptNormalBackgroundRgb(rows, lastTextRow)`: color de fondo dominante de la fila footer (moda de los `columns` píxeles de fondo), para no depender de un color fijo del tema.
- `findPromptCaretCell(rows, lastTextRow)`: busca una celda con fondo que contraste `>= 180` contra el fondo normal; si no hay, usa el fallback de fondo brillante (`>=180` en RGB). Es el bloque de cursor de OpenCode.
- `findPromptVisibleMapping(rows, layout, current)`: alinea las filas visibles del prompt con el `Layout` del espejo; devuelve `{filaVisualSuperior, primeraFilaEnPantalla}` o `null`.

### Placeholder gris

OpenCode dibuja el placeholder como texto real del textarea (`Ask anything… "…"` / `Run a command… "…"`) con el color atenuado del tema, y el cursor en la columna 5. Si se tratara como texto real, Gboard sugeriría palabras del placeholder y el espejo se contaminaría.

La detección tiene dos capas:

1. `ImePromptText.isPromptPlaceholderLine(rowText)` valida el texto.
2. `promptRowIsPlaceholder(rows, row, lastTextRow)` valida además que:
   - sea la última fila de texto del prompt;
   - los glifos (columnas 6 en adelante, saltando la columna 5 que ocupa el bloque de cursor) tengan contraste bajo contra el fondo del prompt: `<= max(420, footerMaxContrast * 3/4)`. El texto normal del usuario tiene contraste alto y no se confunde.

Efecto en todo el flujo:

- `findEmptyPromptRow()` devuelve la fila también cuando solo hay placeholder.
- `resyncMirrorFromScreen()` entra por la rama “prompt vacío”: si el espejo no está vacío, lo limpia, cancela verificación de caret y llama `requestImeRestart()`.
- `findPromptVisibleMapping()` devuelve `null` si la fila es placeholder (nunca se adopta ni se mapea).
- `adoptRenderedPromptText()` y `adoptRenderedMultiLinePrompt()` rechazan el placeholder.
- `handlePromptClickSynchronously()` devuelve `false` si el prompt solo muestra placeholder, para que OpenCode reciba el toque y lo trate como offset 0.

## 5. Resincronización y adopción desde pantalla

`TerminalInputConnection`:

- `scheduleMirrorCheck(delay)`: **no cancelable**; si ya hay un chequeo pendiente no lo pospone. Evita la inanición que causaba que la TUI redibujando cada ~37 ms impidiera ejecutar el resync.
- `scheduleMirrorResyncFromScreen()`: 180 ms tras teclas que pueden cerrar menús/diálogos.
- `onScreenUpdated()` (en `TerminalView`) programa un chequeo a 120 ms tras cada actualización de pantalla.
- `LOCAL_IME_SETTLE_MS = 350`: si hubo una acción local reciente, el resync se reprograma para no leer un frame viejo antes de que OpenCode dibuje el cambio.
- `mHiddenPromptUi`: estado del foco cuando un menú/diálogo tapa la caja del prompt (por ejemplo `/models` → diálogo `Select model` con campo `Search`). Mientras el prompt está oculto, el espejo pertenece al input de ese diálogo, que empieza vacío.

`resyncMirrorFromScreen()`:

1. Calcula la firma de la pantalla (`buildPromptSignature`): fila final del prompt, texto de filas no vacías y celda de caret.
2. **Prompt oculto** (`signature == "hidden"`): si es la primera vez (`!mHiddenPromptUi`), marca el flag, reinicia historial, cancela verificación de caret y, si el espejo tenía texto (p. ej. `/models`), lo limpia y llama `requestImeRestart()`. Mientras siga oculto, el resync no adopta nada: el usuario teclea en el campo `Search` y el espejo sigue esos edits localmente (Gboard ve `de`, no `modelsde`). Al volver el prompt visible se limpia el flag y, si se acaba de salir de un diálogo, se pone `mLastLocalImeActionMs = 0` para saltarse el settle y limpiar/adoptar el prompt inmediatamente.
3. Si la firma no cambió y el espejo está estable, retorna temprano.
4. Si `findEmptyPromptRow(rows) >= 0` (vacío real o placeholder): si el espejo no está vacío, lo limpia y reinicia el IME. Retorna.
5. Si el prompt visible coincide con el layout del espejo (`isPromptVisibleOnScreen`): adopta/restaura espacios finales y sincroniza el caret desde la celda renderizada.
6. Si no coincide: intenta `adoptRenderedPromptText()` (una línea) y luego `adoptRenderedMultiLinePrompt()` (varias filas visibles, rechazando si el prompt toca el borde superior porque puede haber filas ocultas); si adopta, reinicia historial y IME.
7. Al final sincroniza caret y guarda la nueva firma.

Invariantes importantes:

- **Nunca recortar espacios finales del espejo** al adoptar texto visible: la pantalla recorta espacios, pero el espejo debe conservarlos; solo se añaden espacios invisibles cuando la columna del caret renderizado demuestra que existen.
- Tras un submit/Enter, el reset del espejo no depende de que el layout multilínea coincida: basta que el prompt sea visible y no haya autocompletado.
- Si el texto tiene un placeholder, nunca se adopta.

## 6. Toque en el prompt

`sendMouseEventCode()` intercepta el clic izquierdo cuando `mUseTextInputType` está activo y llama `handlePromptClickSynchronously(col, fila)`:

1. Si el espejo está vacío o la pantalla muestra placeholder, devuelve `false` (el clic se reenvía normal a OpenCode).
2. Comprueba que el clic esté dentro de la columna 5..`5 + ancho` y busca el mapeo de fila visible.
3. Convierte la columna visual en offset UTF-16 con `visualColumnToOffset`.
4. Actualiza el cursor del espejo, avisa a Gboard (`finishComposingText`/selección programada) para que recargue la palabra bajo el toque.
5. Mueve el caret real de OpenCode:
   - Prompt de una línea: elige el extremo más cercano (`Ctrl+A` o `Ctrl+E`) y avanza/retrocede con flechas por grafema.
   - Multilínea corto (`<=150` grafemas): `←` × total + `→` × objetivo.
   - Multilínea largo: delta relativo por grafema.
6. Programa `scheduleCaretVerification()` a 200 ms: lee la celda de caret renderizada, calcula el offset real y corrige con flechas si hace falta.
7. Marca `mSuppressNextRelease` para que el `ACTION_UP` del mismo clic no se reenvíe a OpenCode.

Si el clic cae fuera del prompt, se reenvía a OpenCode y se programa `scheduleCursorSyncFromScreen()` + `scheduleMirrorResyncFromScreen()`.

## 7. Teclado físico, flechas, historial y Enter

En `TerminalView.onKeyDown()` (con `mUseTextInputType`):

- `DEL` plano: `deleteBackwardInEditor()` (borra un grafema del espejo y sincroniza).
- `DPAD_UP/DOWN` planos y sin autocompletado/menú (`shouldInterceptPromptNavigation()`): `handleHistoryKeyFromView()`. Lee `~/.local/state/opencode/prompt-history.jsonl` en solo lectura, mantiene índice y borrador, y mueve el caret al final tras recargar una entrada. Si no toca historial, mueve el cursor una línea visual o al inicio/fin con `promptMoveUpTarget`/`promptMoveDownTarget`.
- `DPAD_LEFT/RIGHT/HOME/END` planos: mueve el cursor del espejo por grafemas (`handleCursorKeyFromView`).
- `ENTER`: calcula `shouldResetMirrorOnSubmit()` (prompt visible, sin autocomplete, con texto). Envía Enter, y si corresponde resetea el espejo (`resetEditorState()`) y programa resync; si es menú/diálogo solo programa resync.
- `ESCAPE`: programa resync para cuando cierre el menú/diálogo.
- `Ctrl+C`: además de escribir el byte de control, limpia el espejo (`resetEditorState`) porque en OpenCode es `prompt.clear`.
- Teclas modificadas (Alt+↑/↓ cambio de pestaña, Ctrl/Shift+flechas, etc.) no se interceptan.

`performEditorAction()` (acción IME) hace el mismo reset condicional para Enter enviado por Gboard.

## 8. Portapapeles

- `TermuxTerminalViewClient` y `TermuxTerminalSessionActivityClient` ahora llaman `mActivity.getTerminalView().pasteText(text)`.
- El `TerminalView` de Termux Launcher tiene `doPaste()` → `mClient.onPasteRequest(this)`; nuestro `TermuxTerminalViewClient.onPasteRequest()` redirige a `doPaste()`, que lee el portapapeles y llama `pasteText()`.
- `TerminalView.pasteText(text)` usa `pasteIntoMirror()` si `mUseTextInputType` está activo; si no, cae al `mEmulator.paste(text)` original.
- `pasteIntoMirror()` llama `mEmulator.paste(rawText)` para bracketed paste y refleja el texto en el espejo; normaliza CRLF/CR a LF.

## 9. Logging y diagnóstico

- `TerminalView.TERMINAL_VIEW_KEY_LOGGING_ENABLED` es `false` por defecto y se controla con la preferencia de Termux *Debugging → Terminal View Key Logging* (`TermuxTerminalViewClient.onStart()`). Los logs `IME: ...` solo se emiten si ese flag está activo.
- `TermuxActivity.applyOpencodeInputType()` emite un `Logger.logDebug("opencode foreground=...")` solo cuando el nivel de log de Termux es Debug; por defecto es Normal (`1`), así que no se escribe en logcat.
- En la build de referencia se dejaron estos logs compilados para diagnóstico futuro, pero desactivados por defecto. No afectan al rendimiento ni a la privacidad en uso normal.

## 10. Limitaciones y riesgos conocidos

- La geometría asume `startCol=5`, ancho `columns-9`, footer a `lastTextRow+2` y borde a `lastTextRow+3`. Si OpenCode cambia su layout, hay que revisar constantes y pruebas de detección.
- La reconstrucción multilínea es heurística en filas de ancho completo; se rechaza cuando el prompt toca el borde superior o el contenido es ambiguo, prefiriendo reset/restart antes que corromper texto.
- El posicionamiento optimizado del caret usa `Ctrl+A`/`Ctrl+E` (defaults de OpenCode) con verificación posterior y fallback por flechas; si el usuario remapea esos keybinds, el fallback puede requerir más pasos.
- Los prefijos de placeholder son los de OpenCode actual (`Ask anything… "…"`, `Run a command… "…"`). Si se localizan o cambian, actualizar `ImePromptText.isPromptPlaceholderLine` y el test correspondiente.
- Los logs de diagnóstico dependen del toggle de Termux y del nivel de log; si se quiere una build 100% sin código de diagnóstico, eliminarlos explícitamente antes de publicar (no recomendado si se quiere depurar).
- `versionCode` y firma deben respetarse para actualizar sin desinstalar. La build actual usa `versionCode 1020` (igual que Termux Launcher `com.termux`); una build futura con `versionCode` mayor exige subir el nuestro antes de volver a instalar.
- Si se instala Termux Launcher, su edición `com.termux` reescribe `~/.termux/termux.properties` con claves `tool:` e iconos Nerd Font; al volver a Termux estándar hay que restaurar `extra-keys = [[ESC, TAB, CTRL, ALT, LEFT, DOWN, UP, RIGHT, KEYBOARD]]` y ejecutar `termux-reload-settings`.
