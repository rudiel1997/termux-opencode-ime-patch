# Arquitectura de la implementación IME/Gboard + dashboard para OpenCode en Termux

La idea central es engañar de forma controlada al IME: mientras OpenCode está en primer plano, `TerminalView` se presenta como un editor de texto normal (`TYPE_CLASS_TEXT`) con un `Editable` espejo, pero cada cambio del espejo se traduce a bytes/teclas del PTY y cada frame de OpenCode se usa para corregir el espejo y el cursor. Encima de esa base, la app incorpora el dashboard Termux Home (overlay nativo opcional, acciones rápidas y apertura directa al iniciar).

## Archivos que toca el parche

Los parches de esta línea se aplican sobre `termux/termux-app` `e2b18af` (renderer oficial con Sixel/TIFF) y se componen de ocho capas:

1. **Base Kitty oficial (parche `0001-termux-kitty-graphics-pr5238.patch`)**: contenido del PR [`termux/termux-app#5238`](https://github.com/termux/termux-app/pull/5238) de Kota Matsumoto (`@kotamat`), commit de la PR `27eea1b9` (aplicado como `fed55ef6`). Añade `KittyImage`, `TerminalEmulator.doApcKittyGraphics`, `TerminalBitmap.buildForKittyImage`, soporte en `TerminalBuffer` y tests `KittyGraphicsTest`; conserva Sixel, iTerm y TIFF del upstream.
2. **Capas propias de renderizado/rendimiento e IME/dashboard (parche `0002-termux-ime-dashboard-official.patch`)**:
   - **Kitty como capa de placements anclada a filas**: `KittyPlacement`, anclas en `TerminalRow`, `TerminalBuffer.putKittyPlacement/collectVisibleKittyPlacements/applyDecodedKittyBitmap`, `TerminalEmulator.placeKittyImage` (para `i` + `c`/`r` explícitos), `TerminalRenderer.renderKittyPlacements` ordenado por `z` y dibujado directo desde bitmap fuente. Las celdas debajo quedan intactas, así los espacios/borrados de OpenTUI no borran la imagen.
   - **Caché y asincronía**: `KittyImageCache` (huella FNV muestreada por contenido, LRU 12/32 MiB, pool `TermuxKittyDecoder` de 1–2 hilos, callbacks agrupados, aplicación en hilo principal vía `TerminalSession.postOnMainThread`), límites de `mKittyImages` 32 imágenes/32 MiB.
   - **Base64 en bloque**: `TerminalEmulator.append` detecta payloads `APC _G` y llama a `KittyImage.readImageBytes`, que decodifica cuartetos completos (con arrastre de bits/cuotas parciales entre reads y fallback `readImageChar` para padding/invalid).
   - **Renderizado cacheado**: `TerminalRowCache` graba filas en `RenderNode` (API ≥ 29, hardware) y las reproduce sin cambios; `TerminalRenderer` dibuja después la capa Kitty. Si `RenderNode.hasDisplayList()` es falso (HWUI descartó el display list al liberar recursos gráficos en reposo), la fila se vuelve a grabar antes de dibujarla.
   - **Flujo de salida**: `TerminalSession` drena el PTY en lotes de hasta 64 KB con presupuesto de 4 ms por turno y respeta `DECSET 2026` (hold con timeout 150 ms renovable).
   - **IME/Gboard sobre el `TerminalView` oficial**:
     - `TerminalView.java`: bloque IME completo (`TerminalInputConnection`, espejo, resync, prompt/caret/placeholder, `mHiddenPromptUi`, toque, teclado, historial, pegado compacto y portapapeles), `pasteText()` y `requestImeRestart()`.
     - `ImePromptText.java` y `ImePromptTextTest.java`: utilidades puras, 18 tests JVM y helpers de tokens compactos, cursor atómico, word wrap compatible con OpenCode y detección estructural de prompt/footer/borde independiente del agente.
     - Correcciones de modificadores Ctrl/Alt del IME y feedback visual de teclas extra (`ExtraKeysView.java`, `ExtraKeysConstants.java`, `TermuxPropertyConstants.java`/`TermuxSharedProperties.java`).
     - `TerminalBuffer.java`: `getScreenRowText(int)` añadido para leer filas renderizadas; el resto de cambios de buffer son la capa de placements Kitty.
     - `TerminalBitmap.java`: `decodeKittyImageSource(...)` para el bitmap fuente de Kitty; se conserva `decodeByteArray(...)` con detección TIFF del upstream.
     - `TermuxActivity.java`: detección de OpenCode en primer plano vía `/proc` en hilo trabajador, overlay nativo de inicio, dashboard/acciones rápidas, paleta de comandos, toggle `show_native_home` y apertura directa del dashboard en el arranque en frío.
     - `TermuxTerminalViewClient.java` / `TermuxTerminalSessionActivityClient.java`: pegado a través de `TerminalView.pasteText()`, `addToolSession()` para abrir dashboard/update en una sesión nueva.
     - `TermuxSessionsListViewController.java`, `TermuxTerminalExtraKeys.java`, `ExtraKeysConstants.java`, `TermuxPropertyConstants.java`, `TermuxSharedProperties.java`: lista de sesiones con estado/acción, teclas extra contextuales (`DASHBOARD`, `UPDATE`, `COMMANDS`, `PASTE`, `DRAWER`, `SCROLL`) y soporte de `extra-keys-shell`.
     - Recursos de la app: `activity_termux.xml` (drawer, overlay `native_home_overlay`, botones), iconos `ic_dashboard/ic_update/ic_commands`, colores/estilos/temas y cadenas del dashboard.
     - `app/build.gradle`: `versionCode 1002`, `versionName "0.118.3"`.
     - `terminal-emulator/src/test`: `KittyGraphicsTest` ampliado (splits/bulk), `KittyPlacementLayerTest`, `DecSetTest`; la suite suma 229 tests en `terminal-emulator` y 26 en `terminal-view`.
3. **CI opcional (parche `0003-ci-official-kitty-build.patch`)**: añade la rama `ime-opencode-official-kitty` al CI y el draft release `ime-opencode-1002-official-kitty-test`. Los scripts opcionales del dashboard de shell viven fuera del APK, en `extras/termux-home/`.
4. **Adjuntos de imágenes desde el portapapeles (parche `0004-termux-ime-image-attachments.patch`)**:
   - `Api25ImageContent.java`: wrapper API 25+ de `InputConnection` que declara `EditorInfo.contentMimeTypes` y atiende `commitContent(InputContentInfo, flags, opts)`; pide/libera el permiso temporal de lectura.
   - `ImagePasteBridge.java`: copia el URI de contenido a un archivo `.png/.jpg/.gif/.webp/.avif` en `cache/opencode-paste/` con límite de 20 MB, validando magic bytes/MIME y limpiando temporales antiguos.
   - `ImeImageAttachment.java`: mapeo MIME/extensión, detección por cabecera y predicción de etiquetas `[Image N]` para el espejo.
   - `TerminalView.java`: encola lotes (máx. 32 rutas / 20 MB), pega las rutas temporales con bracketed paste para que OpenCode ejecute su `resolvePastedAttachments` existente y actualiza el espejo/cursor; también cubre pegado de Termux (`PASTE`, `Ctrl+Alt+V`, `Ctrl+V`, botón central) solo cuando hay imagen compatible. `ImeImageAttachmentTest.java` añade tests JVM.
5. **Selector de archivos desde More (parche `0005-termux-ime-file-attachments.patch`)**:
   - `TermuxActivity.java`: añade `Adjuntar archivos…` a `onCreateContextMenu()` solo si `mIsOpencodeForeground`, lanza `ACTION_OPEN_DOCUMENT` con `EXTRA_ALLOW_MULTIPLE` y `*/*`, y recoge URIs de `ClipData`/`data` en `onActivityResult`.
   - `AndroidFilePathResolver.java`: resuelve ruta real Android para incompatibles o >20 MB (ExternalStorage, Downloads, MediaStore, TermuxDocuments, `_data` genérico); devuelve null en proveedores sin ruta local.
   - `ImagePasteBridge.java`: `enqueuePickedFiles()` clasifica por extensión/MIME y tamaño, copia compatibles ≤20 MB a temporal con nombre saneado o resuelve ruta real para el resto; entrega listas y errores al hilo principal.
   - `ImeImageAttachment.java`: reglas de compatibilidad (imágenes, PDF, SVG y vídeo solo con `rich_media`), saneado de nombres temporales y predicción combinada de chips `[Image N]`/`[PDF N]`/`[Video N]`/`[SVG: nombre]`.
   - `TerminalView.java`: adjunta primero los compatibles en lotes y después inserta las rutas reales como texto visible una por línea (con espera entre inserciones para que OpenCode procese cada pegado); muestra toast y omite los archivos sin ruta real. `ImeImageAttachmentTest.java` añade tests de clasificación, saneado y chips mixtos.
   - `strings.xml`: textos `action_attach_files`, `msg_attach_files_unavailable`, `msg_attach_files_no_picker`.
6. **Detección de prompt independiente del agente (parche `0006-termux-ime-agent-prompt-shape.patch`)**:
   - `ImePromptText.java`: `isBoxDrawingChar()`, `findPromptBorderPrefix()`, `isPromptFooterRow()`, `isPromptBottomBorderRow()` e `isPromptShapeAt()`. La forma del prompt se valida por indentación, glifo de borde y contenido en columna 5, o por el borde inferior (`╹▀▀…`/`┃▀▀…`), sin exigir las cadenas `Build`/`esc`.
   - `TerminalView.java`: `promptBorderPrefix()` y `promptShapeAt()` delegan en esos helpers; se elimina `footerLooksLikePrompt`, por lo que `findPromptLastTextRow`, el reset tras enviar y el resync al cambiar de pestaña funcionan con Build, Plan, Jailbreak, Shell y agentes personalizados.
   - `ImePromptTextTest.java`: pruebas de footer/borde para agentes distintos y rechazo de filas de transcripción o popup.
7. **Drawer nativo con paleta Catppuccin (parche `0007-termux-drawer-catppuccin.patch`)**:
   - `activity_termux.xml`: drawer de `300dp` con fondo `drawer_background` (esquinas derechas redondeadas de 24dp y elevación), cabecera `◆ TERMUX` / `Panel rápido` + engranaje de ajustes de 44dp, etiquetas `SESIONES`/`ACCIONES`, `ListView` con padding/divisores transparentes, y acciones en rejilla de dos columnas (`Teclado`, `Nueva sesión`, `Inicio`, `Actualizar`) más `Comandos` a ancho completo.
   - `item_terminal_sessions_list.xml`: fila con `session_index`, `session_title` (una línea, elipsis), `session_status` (`●`/`○`) y `session_detail` (ruta en teal + título en tono tenue, una línea con elipsis).
   - `TermuxSessionsListViewController.java`: enlaza los nuevos campos, marca la sesión actual con `setActivated`, muestra estado/color de ejecución y construye el detalle con spans; mantiene clic para cambiar de sesión y pulsación larga para renombrar.
   - Recursos: colores `ui_drawer_*` (Mocha en `values-night`, Latte en `values`), shapes `current_session*`/`session_ripple*`/`drawer_background`, iconos `ic_keyboard`/`ic_add`, estilo `QuickActionButton` con botones redondeados y borde sutil, textos del drawer.
8. **Reanudación tras reposo y caret IME en el límite del renglón (parche `0008-termux-resume-rowcache-ime-wrap-caret.patch`)**:
   - `TerminalRowCache.java`: añade `!slot.node.hasDisplayList()` a la condición `changed`; si HWUI descartó el display list del `RenderNode` durante la pantalla apagada/activity detenida, la fila se vuelve a grabar y se dibuja en vez de quedar negra.
   - `ImePromptText.java`: `caretOffsetAtVisualColumn(text, layout, visualRow, column, preferredOffset)` conserva el caret del espejo si cae en espacios finales consumidos por el wrap en la última fila (el terminal muestra la misma celda al final del renglón antes y después del último espacio).
   - `TerminalView.java`: usa el helper en `syncCursorFromPromptCaret()`, `verifyExpectedCaret()` y el mapeo del toque.
   - `ImePromptTextTest.java`: test de regresión con fila completa de 43 columnas + espacio consumido (también fila exacta sin espacio, fila corta con espacio y wrap con fila siguiente).

9. **Transiciones de teclado IME (parche `0009-termux-ime-keyboard-transitions.patch`)**:
   - `TermuxActivity`: mantiene `decorFitsSystemWindows=true` y flags legacy `SYSTEM_UI_FLAG_LAYOUT_STABLE | LAYOUT_FULLSCREEN | LAYOUT_HIDE_NAVIGATION`, y llama a `TermuxActivityRootView.enableEdgeToEdgeInsets()` + `syncImeOverlap()`. No se registra ningún `WindowInsetsAnimation.Callback` para no reactivar el peek predictivo del gesto de atrás en Android 17.
   - `TermuxActivityRootView`: su `OnApplyWindowInsetsListener` detecta el cambio del inset IME y anima `paddingBottom` con el `Choreographer` propio: mostrar 206 ms ease-out cuadrático (`1-(1-t)^2`), ocultar 310 ms ease-out cúbico (`1-(1-t)^3`), avisando a `TerminalView` con `onImeAnimationStart/Progress/End`. `applyEdgeToEdgeBottom()` notifica en cada frame el overlap IME sobre la barra de navegación (`TerminalView.setImeOverlapPx`). Los insets repetidos se ignoran; la barra de teclas extra y el teclado se mueven sincronizados.
      - **Cambio de sesión:** `TermuxTerminalSessionActivityClient.setCurrentSession()` llama a `prepareOpencodeInputTypeForSession(session)` antes de `attachSession()`: usa el caché `mOpencodeSessionStates` y la señal síncrona `isAlternateBufferActive()`, aplica el modo con `setUseTextInputTypeForSessionAttach()` sin redimensionar la sesión saliente y tras adjuntar (`onTerminalSessionSwitchFinished()`) hace foco/restart del IME, refresca extra keys y lanza el sondeo inmediato si no estaba en vuelo. Dentro de `attachSession()`, `mEmulator` es null hasta `updateSize()`, por lo que `isAltFullRowsMode()` resuelve el emulador de `mTermSession`; así la primera medida ya usa 51 filas y no hay SIGWINCH/reflow ni parpadeo.
   - **OpenCode (buffer alternativo en primer plano, `mUseTextInputType`):** `TerminalView` no redimensiona el PTY ni captura snapshot al mostrar/ocultar. `updateSizeForViewport()` calcula las filas con `alturaVista + mImeOverlapPx` (51 filas constantes), de modo que el proceso no recibe SIGWINCH ni reflow. `drawLiveTerminal()` traduce la cuadrícula por `getAltPanOffsetY()`: anclaje inferior normal (`-mImeOverlapPx`), seguimiento del cursor para diálogos emergentes (`min(cursorRow - 3, filasOcultas)`) y, en prompts centrados verticalmente (sesión nueva), conserva la fracción relativa del cursor en la banda intermedia.
   - **Barras fijadas y overlays:** `shouldPinAltChrome()` fija la fila 0 (pestañas) arriba y la última fila (estado) abajo mediante `TerminalRenderer.renderRow()` sobre bandas recortadas; la banda intermedia muestra el grid desplazado. `ensureAltTopOverlayDetected()` (cacheado por actualización de pantalla, no por frame) deduce el color elevado de la fila del prompt y detecta de forma genérica los toasts flotantes anclados a fila 1/margen derecho (cualquier texto, variante o altura), fijándolos bajo la pestaña superior. `getColumnAndRow()`, `getCursorY()` y `getPointY()` mapean las bandas fijadas (pestaña, toast, estado) a sus filas reales y el resto al grid desplazado. El modo está limitado a OpenCode en primer plano para no alterar otras apps de pantalla alternativa (vim/htop/less).
   - **Buffer normal (dashboard/shell):** snapshot `mImeSnapshot` del frame visible antes de cambiar la geometría. Al mostrar se redimensiona el PTY al inicio y el snapshot se desplaza alineado con la última línea de contenido; el crossfade (~110 ms) empieza al terminar la animación. Al ocultar el PTY se redimensiona al 15 % de la animación, la salida se cuenta solo tras ese resize, el grid nuevo se dibuja alineado con el snapshot (`-(1-progreso)*offset`) y el crossfade empieza en cuanto hay resize (sin salida del programa) o cuando la salida se asienta; los huecos se rellenan con el color de fondo dominante (`analyzeImeSnapshot`). El ticker usa `postOnAnimation`.
   - `TerminalResizePolicy` + `TerminalResizePolicyTest`: decisiones puras de resize/pan (`shouldPanBottomOnShrink`, `bottomPanOffsetPx`).
   - `TerminalRowCache`: `RenderNode` con bounds fijos por fila (`nodeWidth`/`nodeHeight`) para que los cambios de altura del viewport durante la animación no invaliden la caché.

## Flujo general

```text
Arranque de Termux
        │
        ├── show_native_home=false ──► sesión inicial: dashboard shell directo (sin MOTD)
        └── show_native_home=true  ──► overlay nativo "Termux · Inicio"
        │
OpenCode dibuja su prompt en la pantalla del terminal
        │
        ├── TerminalBuffer.getScreenRowText() lee filas renderizadas
        ▼
TerminalView (resync cada ~120/240 ms y tras acciones locales + settle 350 ms)
        │ compara pantalla con espejo IME usando el cursor real del emulador
        ├── prompt vacío / placeholder atenuado ──► espejo = "" + restartInput
        ├── prompt visible real ──► adopta texto, espacios finales y caret
        └── multilínea visible ──► reconstruye si es seguro; si no, resync
        │
        ▼
TerminalInputConnection (Editable espejo + selección/composición)
        │ Gboard: teclas, sugerencias, autocorrección, voz, portapapeles
        ├── commitText / setComposing / replace / delete / paste
        │   normaliza CRLF/CR → LF, detecta pegado masivo, aplica diff por
        │   grafemas (syncRange) y trata tokens [Pasted ~N lines] como átomos
        ▼
mTermSession.write(...) / handleKeyCode(...) ──► PTY de OpenCode
```

Y en sentido inverso, cuando el usuario toca la pantalla o mueve el cursor:

- `TerminalView` intercepta el toque dentro de la caja del prompt, mapea la fila visual y la columna con `ImePromptText.wrap()`, actualiza la selección del espejo para que Gboard recargue la palabra bajo el toque y **reenvía el clic nativo a OpenCode** (que posiciona su propio caret; no se emiten ráfagas sintéticas de flechas).
- Si el toque cae sobre un token compacto `[Pasted ~N lines]`, OpenCode lo expande al texto completo; el espejo refleja la expansión y reinicia el IME.
- Las flechas `↑/↓` y el historial se manejan solo cuando el prompt es dueño del foco y no hay autocompletado/menú abierto.

## 1. Detección de OpenCode en primer plano

En `TermuxActivity`:

- `isOpencodeForeground(shellPid)` lee `/proc/<shell>/stat` para obtener `tpgid` (grupo de proceso en primer plano) y `/proc/<tpgid>/cmdline`; devuelve verdadero si contiene `/lib/opencode/` o `/bin/opencode`.
- Si `tpgid == shellPid` (por ejemplo un comando lanzado desde el dashboard durante un arranque en frío sin job control), `findOpencodeChildInPgrp()` escanea `/proc` buscando un hijo directo del shell en ese grupo de proceso cuyo `cmdline` sea OpenCode.
- El chequeo corre cada 500 ms en un `ExecutorService` de un hilo; el resultado se aplica en el hilo principal solo si la sesión activa no cambió.
- `applyOpencodeInputType(boolean)` solo actúa en transiciones: guarda `mIsOpencodeForeground`, llama `mTerminalView.setUseTextInputType(opencodeForeground)`, pide foco (`requestFocus()`), reinicia el IME y refresca las teclas extra contextuales.
- `onResume()` activa el chequeo (`mOpencodeCheckerActive = true`) y lo ejecuta; `onStop()` lo desactiva y quita callbacks; `onDestroy()` apaga el executor.
- `refreshContextualExtraKeys()` solo recarga la vista de teclas extra si la matriz/estilo realmente cambió (`setOpencodeMode()` devuelve `true`), evitando parpadeos y recargas innecesarias.
- Cuando `mUseTextInputType` cambia, `TerminalView.setUseTextInputType()` limpia el espejo persistido (`mPersistedText`, `mPersistedCursor`, payloads de tokens e historial) para no arrastrar texto de una sesión o modo anterior.
- El cambio de tipo de entrada está en `TerminalView.onCreateInputConnection()`:
  - con `mUseTextInputType`: `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial persistida;
  - sin él: se conserva el comportamiento normal de Termux (`TYPE_NULL` o variante de password según preferencias).

## 2. `TerminalInputConnection`: el espejo IME

`TerminalInputConnection extends BaseInputConnection` mantiene un `Editable` propio (el que lee Gboard vía `getTextBeforeCursor`, `getTextAfterCursor`, `getEditable`, etc.).

Estado importante:

- `mActive`: la conexión solo actúa si sigue siendo la actual (`isCurrentConnection()` comprueba `mActive && mTextInputConnection == this`). Al crear una conexión nueva se desactiva la anterior y se cancelan sus runnables.
- `mSyncedText` / `mCursorPos`: último texto y cursor que ya se enviaron al PTY.
- `mPersistedText` / `mPersistedCursor` (en `TerminalView`): sobreviven a la recreación de la conexión (por ejemplo al volver de Home o tras `requestImeRestart()`), para que el espejo reaparezca sin perder texto.
- `mPersistedPastedTokenPayloads`: lista alineada con los tokens compactos del texto, con el contenido original (trimmeado) de cada token. Permite replicar la expansión de OpenCode cuando se pega el mismo texto junto a su token y al tocar un token; sobrevive a los reinicios de conexión.
- `mLastPromptSignature`: firma barata de la caja del prompt para no repetir trabajo en cada redraw.
- `mCachedLayoutText` / `mCachedLayoutColumns` / `mCachedLayout`: caché de `wrap()`.
- `mExpectedCaret` / `mExpectedCaretText`: verificación pendiente tras movimientos optimizados con `Ctrl+A`/`Ctrl+E`.

### Edición normal

`commitText`, `setComposingText`, `finishComposingText`, `replaceText`, `deleteSurroundingText`, `deleteSurroundingTextInCodePoints`:

1. Normalizan `\r\n` y `\r` a `\n` (`normalizeImeText`).
2. `commitText()` y `replaceText()` detectan pegados masivos de Gboard (texto con 3+ líneas, >150 caracteres o multilínea) y los enrutan a `pasteIntoMirrorRange()` en lugar de insertarlos como edición normal, para que OpenCode reciba un bracketed paste real y aplique su modo compacto.
3. Para ediciones normales dejan que `BaseInputConnection` modifique el `Editable`/spans de composición y llaman `syncEditorToTerminal()`.
4. `deleteSurroundingTextInternal()` (usado por ambos métodos de borrado) expande el rango si intersecta un token compacto para borrarlo entero, soporta borrado por code points o unidades UTF-16 y conserva la lógica de región de composición.

`syncEditorToTerminal()`:

- Marca acción local (`markLocalImeAction()`), reinicia el estado de historial y reconcilia los payloads de tokens con el nuevo texto.
- Calcula el rango cambiado con `ImePromptText.syncRange()`, que expande ambos extremos a clústeres de grafema completos (no parte emojis ZWJ, tonos de piel, banderas, combinantes, etc.).
- Calcula las operaciones de borrado con `ImePromptText.deletionUnitCount()`: cada token compacto `[Pasted ~N lines]` cuenta como **una sola** operación de borrado (extmark atómico de OpenCode), aunque su etiqueta tenga 17+ caracteres.
- Mueve el cursor del terminal con `moveTerminalCursor()` simulando las transiciones reales de flechas de OpenCode (grafemas y saltos atómicos de tokens), envía un DEL (`0x7F`) por operación de borrado, escribe el texto añadido (`sendTextChunkToTerminal`, conserva `\n`/`\t` y descarta controles C0/C1 no seguros) y coloca el cursor en la nueva posición.
- Actualiza `mSyncedText`, `mCursorPos`, `mPersistedText`, `mPersistedCursor`, notifica la selección al IME (`notifyImeSelection`) y programa un mirror check.

`pasteIntoMirrorRange()` se usa tanto desde `TerminalView.pasteText()` (portapapeles de Termux) como desde `commitText()`/`replaceText()` (portapapeles de Gboard):

- Si hay selección o rango forzado, la reemplaza y sincroniza;
- llama `mEmulator.paste(rawText)` para respetar bracketed-paste y la conversión de saltos de Termux;
- si OpenCode está en modo compacto (`prompt.paste != "full"` en `cli.json`), refleja en el espejo el token `[Pasted ~N lines] ` en vez del texto completo y registra su payload en `mPersistedPastedTokenPayloads`;
- si se pega el mismo texto junto a un token existente (cursor en `token.end` o `token.end + 1`), OpenCode expande ese token en lugar de crear otro; el espejo reemplaza la etiqueta por el texto trimmeado y coloca el cursor antes del espacio final, replicando `kr()`;
- si el pegado es multilínea pero no compacto, el espejo refleja el texto completo; tras el pegado se llama `requestImeRestart()` para que Gboard recargue contexto y sugerencias con el estado real.

`deleteBackwardInEditor()` borra un clúster de grafema (o la selección) del espejo y sincroniza; si el cursor está al final (o dentro) de un token compacto, borra la etiqueta completa y `syncEditorToTerminal()` envía un único DEL.

### Composición y selección

- `notifyImeSelection()` llama `InputMethodManager.updateSelection(view, selStart, selEnd, compStart, compEnd)`; se programa en un runnable aparte (`notifyImeSelectionPosted`) para no reentrar en callbacks del IME.
- `finishComposingText()` mantiene el texto en el espejo (no lo vacía como el camino `TYPE_NULL`); simplemente cierra la composición y sincroniza.
- `requestImeRestart()` está *posted* fuera del callback del IME y usa `imm.restartInput(view)` para que Gboard descarte contexto/composición vieja cuando OpenCode limpia el prompt, cuando se pega un token o cuando se adopta texto externo.
- `resetImeMirrorState()` / `resetEditorState()` limpian espejo, cursor, spans, historial, payloads de tokens, callbacks pendientes y `mLastPromptSignature`; `resetEditorState(false)` no reinicia el IME (para usos internos).

## 3. `ImePromptText`: geometría, tokens y Unicode

Clase pura (sin dependencias de Android) para poder testearla en JVM:

- `codePointWidth()` / `clusterWidth()` / `displayWidth()`: ancho en columnas por clúster de grafema; los clústeres con presentación emoji (VS16, modificadores de tono, ZWJ, banderas, keycaps) miden 2 columnas, los combinantes no suman ancho extra.
- `nextBoundary` / `previousBoundary` / `snapBefore` / `snapAfter` / `graphemeCount`: límites de grafema compatibles con Android/OpenTUI.
- `wrap(text, width)`: envuelve como OpenCode en filas visuales (`Layout` con `count`, `rowStarts`, `rowEnds`). Consume espacios en el corte y reconoce oportunidades de salto tras puntuación de apertura/cierre, separadores y guiones (`[ ] ( ) { } - . , : ; ! ? / \` y variantes españolas/Unicode comunes), mientras símbolos como `_ = @ ~ + * & % $ # ^ | < > ' "` quedan pegados a la palabra; si no hay oportunidad, corta por columnas sin partir clústeres.
- `visualColumnToOffset` / `offsetToVisualColumn`: convierten columnas de terminal a offsets UTF-16 (y viceversa).
- `findVisibleBase(layout, current, visibleLines)`: encuentra qué fila visual está arriba cuando OpenCode limita la altura del prompt y hace scroll interno.
- `reconstructRenderedLines(lines, width)`: reconstruye texto desde filas renderizadas; si la fila anterior termina en puntuación de corte, concatena sin insertar un espacio fantasma cuando fue wrap suave, o conserva `\n` si fue newline explícito; si una fila corta y la siguiente palabra habría cabido, asume `\n` explícito.
- `syncRange(old, new)`: rango mínimo de reemplazo alineado a grafemas.
- `isCompactPasteText()` / `mirrorPasteText()`: replican el criterio de OpenCode para compactar pegado (trim con 3+ líneas o >150 caracteres) y generan `[Pasted ~N lines] `.
- `findPastedTokens()` y helpers asociados: localizan etiquetas `[Pasted ~N lines]` y modelan su semántica atómica:
  - `pastedTokenContainingOffset`, `pastedTokenEndingAt`, `pastedTokenBeforeCursor`;
  - `expandDeletionOverPastedTokens`: expande un rango de borrado que toca un token para eliminarlo entero;
  - `deletionUnitCount`: cuenta cada token como una sola operación de DEL;
  - `previousCursorOffset` / `nextCursorOffset`: replican el salto atómico de OpenCode (izquierda desde el final de un token salta antes del token y del grafema previo; derecha desde ahí salta tras el token).
- `findPromptBorderPrefix`, `isPromptFooterRow`, `isPromptBottomBorderRow`, `isPromptShapeAt`: detectan el cuadro de prompt por geometría (prefijo con carácter box-drawing, footer con contenido desde columna 5 y borde inferior con `▀`/`▄` aunque la esquina sea `╹`), sin depender del nombre del agente.
- `isPromptPlaceholderLine(line)`: reconoce los textos placeholder de OpenCode (`Ask anything… "…"`, `Run a command… "…"`, y la variante antigua `Ask anything, / for commands, @ for context…`). El chequeo de estilo/color se hace en `TerminalView`.

## 4. Geometría y detección del prompt en pantalla

OpenCode dibuja una caja con borde izquierdo y footer. El código asume la geometría observada y la recalcula si deja de validar:

- `startCol = 5`, ancho útil = `columns - 9`.
- `renderedPromptRow(row)` = `getScreenRowText(row).substring(5)` sin espacios finales.
- `promptBorderPrefix(rows, lastTextRow)`: busca el prefijo de borde en el footer (`lastTextRow + 2`), exige que el primer carácter no espacio sea de dibujo de caja y comprueba que la fila de texto lo comparte.
- `promptShapeAt(rows, lastTextRow)`: validación estructural y agnóstica del agente; acepta cualquier footer de prompt con contenido desde la columna 5 (Build, Plan, Jailbreak, Shell, agentes personalizados) o el borde inferior (`lastTextRow + 3`, con esquina `╹`/`┃` y `▀`/`▄`). Se eliminó el requisito `Build`/`esc` que rompía los demás agentes.
- `findPromptLastTextRow(rows)`: prueba primero `rows.length - 1 - mPromptRowFromBottom` (por defecto 6) y, si falla, escanea de abajo hacia arriba y reaprende el offset.
- `promptNormalBackgroundRgb(rows, lastTextRow)`: color de fondo dominante de la fila footer (moda de los `columns` píxeles de fondo), usado por la detección de placeholder.
- `findPromptCaretCell(rows, lastTextRow)`: devuelve directamente la celda del **cursor real del emulador** (`mEmulator.getCursorRow()`/`getCursorCol()`), validando que esté dentro de la caja del prompt. Antes se buscaba por contraste de fondo, pero el token compacto de OpenCode se pinta con fondo naranja de advertencia y se confundía con el bloque de cursor, arrastrando el espejo al inicio del token; leer el cursor del emulador es exacto para cualquier estilo.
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

1. Calcula la firma de la pantalla (`buildPromptSignature`): fila final del prompt, texto de filas no vacías y celda de caret real.
2. **Prompt oculto** (`signature == "hidden"`): si es la primera vez (`!mHiddenPromptUi`), marca el flag, reinicia historial, cancela verificación de caret y, si el espejo tenía texto (p. ej. `/models`), lo limpia y llama `requestImeRestart()`. Mientras siga oculto, el resync no adopta nada: el usuario teclea en el campo `Search` y el espejo sigue esos edits localmente (Gboard ve `de`, no `modelsde`). Al volver el prompt visible se limpia el flag y, si se acaba de salir de un diálogo, se pone `mLastLocalImeActionMs = 0` para saltarse el settle y limpiar/adoptar el prompt inmediatamente.
3. Si la firma no cambió y el espejo está estable, retorna temprano.
4. Si `findEmptyPromptRow(rows) >= 0` (vacío real o placeholder): si el espejo no está vacío, lo limpia y reinicia el IME. Retorna.
5. Si el prompt visible coincide con el layout del espejo (`isPromptVisibleOnScreen`): adopta/restaura espacios finales y sincroniza el caret desde el cursor real renderizado con `ImePromptText.caretOffsetAtVisualColumn()`; si el espacio final fue consumido por el wrap en el límite del renglón, conserva el offset después del espacio para que Gboard muestre predicciones de la palabra siguiente.
6. Si no coincide: intenta `adoptRenderedPromptText()` (una línea) y luego `adoptRenderedMultiLinePrompt()` (varias filas visibles, rechazando si el prompt toca el borde superior porque puede haber filas ocultas); si adopta, reinicia historial y IME.
7. Al final sincroniza caret y guarda la nueva firma.

Invariantes importantes:

- **Nunca recortar espacios finales del espejo** al adoptar texto visible: la pantalla recorta espacios, pero el espejo debe conservarlos; solo se añaden espacios invisibles cuando la columna del caret renderizado demuestra que existen. En el límite del renglón, `caretOffsetAtVisualColumn()` evita que el caret retroceda antes del espacio consumido por el wrap.
- Tras un submit/Enter, el reset del espejo no depende de que el layout multilínea coincida: basta que el prompt sea visible y no haya autocompletado.
- Si el texto tiene un placeholder, nunca se adopta.
- Tras un pegado compacto, el espejo refleja el token y `requestImeRestart()` recarga Gboard con el texto/cursor reales; el payload del token se conserva en `mPersistedPastedTokenPayloads`.

## 6. Toque en el prompt

`sendMouseEventCode()` intercepta el clic izquierdo cuando `mUseTextInputType` está activo y llama `handlePromptClickSynchronously(col, fila)`:

1. Si el prompt no tiene foco o el espejo está vacío/placeholder, devuelve `false` (el clic se reenvía normal a OpenCode).
2. Sana un espejo desviado intentando adoptar el texto renderizado y comprueba que el clic esté dentro de la columna 5..`5 + ancho`.
3. Convierte la columna visual en offset UTF-16 con `visualColumnToOffset` sobre el mapeo de fila visible.
4. Si el toque cae sobre un token compacto `[Pasted ~N lines]`, OpenCode lo expandirá a texto completo en su `onMouseDown`; si el payload del token es conocido, `expandPastedTokenInMirror()` reemplaza la etiqueta en el espejo por el texto trimmeado, coloca el cursor al final del texto insertado y reinicia el IME. Si el payload no se conoce, programa un resync para adoptar la pantalla tras la expansión.
5. En un toque normal: cierra la composición de Gboard, actualiza la selección del espejo al offset mapeado y avisa a Gboard (`notifyImeSelectionPosted`) para que recargue la palabra bajo el toque.
6. **El clic se reenvía a OpenCode**, que posiciona su propio caret nativamente; no se sintetizan `Ctrl+A`/`Ctrl+E` ni flechas para mover el caret. Así funciona también en prompts largos, con wrap o scroll.
7. Si el clic cae fuera del prompt, se reenvía a OpenCode y se programa `scheduleCursorSyncFromScreen()` + `scheduleMirrorResyncFromScreen()`.

## 7. Teclado físico, flechas, historial y Enter

En `TerminalView.onKeyDown()` (con `mUseTextInputType`):

- `DEL` plano: `deleteBackwardInEditor()` (borra un grafema o el token compacto completo del espejo y sincroniza).
- `DPAD_UP/DOWN` planos y sin autocompletado/menú (`shouldInterceptPromptNavigation()`): `handleHistoryKeyFromView()`. Lee `~/.local/state/opencode/prompt-history.jsonl` en solo lectura, mantiene índice y borrador, y mueve el caret al final tras recargar una entrada. Si no toca historial, mueve el cursor una línea visual o al inicio/fin con `promptMoveUpTarget`/`promptMoveDownTarget`.
- `DPAD_LEFT/RIGHT/HOME/END` planos: mueve el cursor del espejo por grafemas usando `previousCursorOffset`/`nextCursorOffset`, que respetan los tokens compactos atómicos de OpenCode.
- `ENTER`: calcula `shouldResetMirrorOnSubmit()` (prompt visible, sin autocomplete, con texto). Envía Enter, y si corresponde resetea el espejo (`resetEditorState()`) y programa resync; si es menú/diálogo solo programa resync.
- `ESCAPE`: programa resync para cuando cierre el menú/diálogo.
- `Ctrl+C`: además de escribir el byte de control, limpia el espejo (`resetEditorState`) porque en OpenCode es `prompt.clear`.
- Teclas modificadas (Alt+↑/↓ cambio de pestaña, Ctrl/Shift+flechas, etc.) no se interceptan.

`performEditorAction()` (acción IME) hace el mismo reset condicional para Enter enviado por Gboard.

## 8. Portapapeles y pegado compacto

- `TermuxTerminalViewClient` y `TermuxTerminalSessionActivityClient` ahora llaman `mActivity.getTerminalView().pasteText(text)` en vez de `mEmulator.paste(text)` directo.
- `TerminalView.pasteText(text)` usa `pasteIntoMirrorRange()` si `mUseTextInputType` está activo; si no, cae al `mEmulator.paste(text)` original.
- `pasteIntoMirrorRange()` llama `mEmulator.paste(rawText)` para bracketed paste; normaliza CRLF/CR a LF y decide el texto visible del espejo:
  - si OpenCode está en modo compacto y el texto trimmeado tiene 3+ líneas o >150 caracteres, inserta `[Pasted ~N lines] ` y guarda el payload en `mPersistedPastedTokenPayloads`;
  - si se pega el mismo texto junto a un token existente, expande el token como hace OpenCode;
  - si es multilínea no compacto, inserta el texto completo normalizado.
- Gboard suele pegar por `commitText`/`replaceText` en vez de usar `doPaste()`: `shouldRouteAsOpenCodePaste()` detecta textos multilínea o compactos y los envía por `pasteIntoMirrorRange()` con el rango de selección/composición real, de modo que también reciben bracketed paste y compactación de OpenCode.
- Tras el pegado se reinicia el IME para que Gboard recargue sugerencias/dictado con el token y el caret correctos.

### Adjuntos de imágenes desde el portapapeles

- Cuando OpenCode está en primer plano, `onCreateInputConnection()` declara los MIME de imagen aceptados (`image/png`, `image/jpeg`, `image/gif`, `image/webp`, `image/avif`) y devuelve el wrapper `Api25ImageContent` en API ≥ 25.
- Gboard entrega una imagen pegada mediante `InputConnection.commitContent`; el wrapper pide permiso temporal y `ImagePasteBridge` copia el contenido a un archivo temporal privado en `cache/opencode-paste/`, aceptando solo imágenes que OpenCode puede adjuntar por extensión y hasta 20 MB.
- `TerminalView` agrupa hasta 32 rutas / 20 MB y pega la lista de rutas con bracketed paste (`mEmulator.paste(...)`). OpenCode la procesa en su `onPaste` → `resolvePastedAttachments` existente: lee el archivo, crea su estado de adjunto y muestra el chip `[Image N] `; nunca se pega Base64 en el prompt.
- El espejo IME predice los chips y el cursor, conserva el texto de una composición activa y se sincroniza con el frame real de OpenCode; si el formato no es compatible o falla la lectura, se descarta sin inyectar texto. El pegado de texto (`commitText`/`replaceText`) y las acciones sin imagen quedan intactos.
- En Gboard, la imagen se ofrece solo si el IME respeta Commit Content; la selección múltiple de Gboard y los formatos no soportados (p. ej. HEIC) quedan fuera del camino automático.

### Selector de archivos desde el menú More

- Al pulsar `More…` en la selección de texto, `TermuxActivity.onCreateContextMenu()` añade `Adjuntar archivos…` cuando OpenCode está en primer plano. La opción abre el selector nativo (`ACTION_OPEN_DOCUMENT`, `CATEGORY_OPENABLE`, `*/*`, `EXTRA_ALLOW_MULTIPLE=true`).
- En segundo plano se consulta nombre/tamaño/MIME de cada URI:
  - **Compatible y ≤20 MB:** se copia a `cache/opencode-paste/<nombre-saneado>.<ext>` y se encola para pastar como lote bracketed (máx. 32 rutas/20 MB) que OpenCode convierte en chips `[Image N]`, `[PDF N]`, `[Video N]` (si `experimental.rich_media`) o `[SVG: nombre]`.
  - **Incompatible o >20 MB:** no se copia; `AndroidFilePathResolver` obtiene la ruta real (ExternalStorage, Downloads, MediaStore, TermuxDocuments, `_data`/`relative_path`) y se encola como línea de texto visible independiente, después de los chips compatibles.
  - **Sin ruta real (nube) o fallo:** se avisa con un toast y se omite, continuando con el resto.
- El espejo IME predice los chips compatibles con contadores independientes por tipo y luego inserta cada ruta con su salto de línea; se mantienen los resets/resync existentes y el pegado normal de texto no cambia.

## 9. Dashboard Termux Home e inicio rápido

La app Termux añade UI y lógica para el dashboard, separada del espejo IME:

- **Arranque directo (`TermuxActivity.onServiceConnected`)**: si no hay sesiones y `show_native_home=false`, crea la sesión inicial con `openDashboardSession()` (`termux_dashboard_menu; exec bash -i` en una sesión `Dashboard`, vía `addToolSession()`) en lugar de `addNewSession()`. Si falla la creación, cae a una sesión normal. Con `show_native_home=true` crea la sesión normal y `maybeShowNativeHome()` muestra el overlay tras el primer `onResume`.
- **Overlay nativo `native_home_overlay`**: tarjeta "Termux · Inicio" con botones Continuar terminal, Abrir dashboard, Actualizar, Comandos y No mostrar al iniciar. El toggle se guarda con `commit()` en `termux_home_options` y tiene efecto inmediato (`toggleNativeHome()`).
- **Drawer y acciones rápidas**: panel lateral de 300dp con paleta Catppuccin (Mocha de noche, Latte de día), cabecera `◆ TERMUX` + `Panel rápido` y acceso a ajustes; botones `toggle_keyboard_button`, `new_session_button`, `home_dashboard_button`, `update_packages_button` y `command_palette_button` en rejilla con iconos y etiquetas completas (`Teclado`, `Nueva sesión`, `Inicio`, `Actualizar`, `Comandos`). `openDashboardSession()` y `openUpdateSession()` usan `addToolSession()` para abrir una sesión nueva con nombre y comando; `requestPackageUpdate()` pide confirmación si OpenCode está en primer plano. La paleta de comandos incluye nueva sesión, dashboard, actualizar, pegar portapapeles, compartir transcripción, recargar propiedades, alternar inicio nativo y ajustes.
- **Lista de sesiones**: `TermuxSessionsListViewController` enlaza `session_index`, `session_title`, `session_status` y `session_detail` en `item_terminal_sessions_list.xml`: tarjeta redondeada por sesión, borde mauve y `setActivated` para la actual, título en una línea con elipsis, punto de estado (`●` verde en ejecución, `○` tenue/rojo si terminó) y detalle `~ · título` con spans teal/tenue; clic cambia de sesión, pulsación larga renombra.
- **Teclas extra contextuales**: `TermuxTerminalExtraKeys` alterna entre `extra-keys` (OpenCode) y `extra-keys-shell` (shell) y reconoce claves especiales `DASHBOARD`, `UPDATE`, `COMMANDS`, `PASTE`, `DRAWER` y `SCROLL`; `refreshContextualExtraKeys()` solo recarga si cambió la matriz/estilo. La configuración por defecto del usuario mantiene una sola fila de teclas extra.
- **Scripts del dashboard**: viven en `extras/termux-home/` (`termux-home.sh`, `termux-dashboard`, `termux-update`, `config.sh`, `bashrc.snippet`) y no se compilan dentro del APK. `termux-home.sh` define el prompt de dos líneas, el menú del dashboard (sesiones recientes de OpenCode desde `opencode.db`, batería/IP, espacio, actualizar con pausa y Enter para volver al dashboard, logs, abrir sesión y, si existe en el `PATH` o en `~/bin/sesame-root`, lanzar `sesame-root` con la tecla `s`) y las funciones `termux-dashboard`/`termux-update`; el dashboard tiene render responsive con paleta Tokyo Night (256 colores) y layout retro de barras: cartel grande `TERMUX` centrado sobre la cabecera (5 filas de bloques Unicode con un color por letra, 47 columnas si la caja mide al menos 47, versión compacta de 35 en anchos menores y omisión segura si no cabe; monocromo con `NO_COLOR`), cabecera de doble línea `TERMUX // modelo` / `Android`, barra de batería con bloques, sesiones `[n]` en dos líneas y acciones entre corchetes, detectando el ancho con `COLUMNS`/`stty` y centrándose en terminales anchas; la batería se consulta en vivo (`termux-battery-status`, timeout configurable `TERMUX_HOME_BATTERY_TIMEOUT`), la IP se cachea 120 s con lock/timeout y las horas de prompt/sesiones/paquetes usan formato de 12 horas (`7:15 PM`); `termux-update` usa `apt-get` directamente (`update` + `full-upgrade -y`, sin el rastreo de mirrors de `pkg` ni el warning de CLI de `apt`), registra log/fecha, prueba el mirror oficial si falla el configurado y repara un `chosen_mirrors` roto.

## 10. Logging y diagnóstico

- `TerminalView.TERMINAL_VIEW_KEY_LOGGING_ENABLED` es `false` por defecto y se controla con la preferencia de Termux *Debugging → Terminal View Key Logging* (`TermuxTerminalViewClient.onStart()`). Los logs `IME: ...` solo se emiten si ese flag está activo.
- `TermuxActivity.applyOpencodeInputType()` emite un `Logger.logDebug("opencode foreground=...")` solo cuando el nivel de log de Termux es Debug; por defecto es Normal (`1`), así que no se escribe en logcat.
- En la build de referencia se dejaron estos logs compilados para diagnóstico futuro, pero desactivados por defecto. No afectan al rendimiento ni a la privacidad en uso normal.

## 11. Limitaciones y riesgos conocidos

- La geometría asume `startCol=5`, ancho `columns-9`, footer a `lastTextRow+2` y borde a `lastTextRow+3`. Si OpenCode cambia su layout, hay que revisar constantes y pruebas de detección.
- El word wrap replica espacios y puntuación ASCII/española común; si OpenCode/OpenTUI cambia la segmentación Unicode de líneas, revisar `ImePromptText.wrap()`.
- El pegado compacto depende de la semántica actual de OpenCode 2.x (token virtual `[Pasted ~N lines] `, `prompt.paste=compact`, extmark atómico, expansión al repetir pegado y al tocar el token). Si OpenCode cambia el formato del token o el comportamiento de borrado/expansión, actualizar `ImePromptText.findPastedTokens`/`mirrorPasteText` y `TerminalInputConnection`.
- La reconstrucción multilínea es heurística en filas de ancho completo; se rechaza cuando el prompt toca el borde superior o el contenido es ambiguo, prefiriendo reset/restart antes que corromper texto.
- El posicionamiento del caret en toques delega el movimiento real en el clic nativo de OpenCode y sincroniza el espejo con el cursor del emulador; si OpenCode deja de mover el cursor de terminal o lo oculta de forma anómala, revisar `findPromptCaretCell()`.
- Los prefijos de placeholder son los de OpenCode actual (`Ask anything… "…"`, `Run a command… "…"`). Si se localizan o cambian, actualizar `ImePromptText.isPromptPlaceholderLine` y el test correspondiente.
- Los logs de diagnóstico dependen del toggle de Termux y del nivel de log; si se quiere una build 100% sin código de diagnóstico, eliminarlos explícitamente antes de publicar (no recomendado si se quiere depurar).
- `versionCode` y firma deben respetarse para actualizar sin desinstalar. La build actual usa `versionCode 1002` (referencia de esta línea de pruebas); si el dispositivo tiene instalado un `versionCode` mayor, hay que subir el nuestro antes de instalar encima.
- Los adjuntos de imágenes dependen de `EditorInfo.contentMimeTypes`/`commitContent` (API ≥ 25, Gboard con Commit Content), de los formatos de extensión que OpenCode reconoce en `resolvePastedAttachments` y de sus límites (20 MB / 32 rutas por paste). Gboard puede ofrecer también GIF/stickers al declarar tipos de imagen; si molesta, hay que acotar los MIME o validar el origen. La composición activa y la multiselección real de Gboard deben validarse en dispositivo tras cambios de Gboard/OpenCode.
- El selector de archivos resuelve rutas reales solo cuando el proveedor las expone (almacenamiento local/MediaStore/Termux); proveedores en nube sin ruta se omiten con aviso. Los archivos compatibles ≤20 MB se duplican temporalmente en `cache/opencode-paste/` (poda a 7 días); los incompatibles/mayores usan la ruta original sin copia. Los PDF/imágenes/audio/vídeo requieren que el modelo declare la modalidad correspondiente (p. ej. DeepSeek V4.1 Flash no acepta PDF y OpenCode muestra `this model does not support pdf input`). En rutas reales extremadamente largas (>150 caracteres) OpenCode puede compactar el pegado normal en `[Pasted ~N lines]`.
