# Playbook: actualizar Termux y el PR Kitty oficial sin perder IME, dashboard ni rendimiento

Objetivo: cuando `termux/termux-app` publique cambios en `master` o cuando el PR oficial de Kitty graphics [`#5238`](https://github.com/termux/termux-app/pull/5238) reciba commits nuevos (o se fusione), actualizar esta base manteniendo:

- el renderer oficial de Termux (Sixel, iTerm, TIFF, Kitty del PR `#5238`);
- nuestras capas de rendimiento: placements Kitty anclados a filas, caché/decodificación asíncrona, base64 en bloque, cache de filas con `RenderNode`, drenaje PTY por lotes y `DECSET 2026`;
- el bloque IME/Gboard con pegado compacto atómico;
- el dashboard Termux Home, overlay nativo y teclas extra contextuales;
- la misma firma testkey y la posibilidad de instalar encima sin desinstalar.

No se usa código de Termux Launcher en esta línea: la fuente es siempre `termux/termux-app` + PR `#5238` + nuestro parche 0002.

## 0. Reglas antes de empezar

- **No desinstalar ni `pm clear`**. El APK nuevo debe conservar la firma `testkey_untrusted.jks` y un `versionCode` igual o mayor que el instalado.
- La referencia actual es `versionCode 1002`. Si el dispositivo tiene un `versionCode` mayor (por ejemplo `1020` de builds antiguas), sube `versionCode` en `app/build.gradle` y el `TAG` del workflow antes de compilar.
- Trabaja en una rama nueva (`ime-opencode-official-kitty-<fecha>`); no toques `master` de upstream.
- Haz backup de rama, tag y parches antes de tocar:
  ```bash
  git branch backup-ime-$(date +%Y%m%d)
  git tag -f "good/ime-kitty-official-1002-$(git rev-parse --short=7 HEAD)" HEAD
  ```
- No instales por ADB en el dispositivo donde corre la sesión de OpenCode/agente: copia el APK a `/sdcard/Download/` e instálalo manualmente.
- No modifiques OpenCode ni sus datos.

## 1. Traer las bases nuevas

```bash
git remote add upstream https://github.com/termux/termux-app.git  # solo la primera vez
git fetch upstream --tags
git log -1 --oneline upstream/master
```

Base actual: `e2b18af452cd4a67e349e85a2de74b226613717b`.

Verifica que la base conserva Sixel/TIFF:

```bash
git ls-tree -r --name-only upstream/master | grep -E 'TerminalSixel|ITermImage|TiffImage'
```

### PR Kitty oficial `#5238`

El PR sigue abierto en upstream y su rama parte de una base anterior (`3df69d1`); su commit final es `27eea1b963dce732e62d4f89ae0a9b71b86a0168` (autor Kota Matsumoto, `@kotamat`), cuyo diff de 6 archivos aplicamos/adaptamos sobre `e2b18af` en `fed55ef6`. Contiene 6 archivos (`KittyImage.java`, `TerminalBitmap.java`, `TerminalBuffer.java`, `TerminalEmulator.java`, `ApcTest.java`, `KittyGraphicsTest.java`).

Para consultar/actualizar el PR:

```bash
git fetch upstream pull/5238/head:pr-5238
git log --oneline e2b18af..pr-5238
git diff --stat e2b18af..pr-5238
```

Opciones según su estado:

- **Sigue abierto con base antigua**: actualiza primero `upstream/master`; si el PR tiene commits nuevos, regenera `patches/0001-termux-kitty-graphics-pr5238.patch` como el diff del PR contra la base que le corresponda (no contra `e2b18af` si este quedó atrás) y resuelve el rebase de 0001 en la rama nueva.
- **Ya está fusionado en `master`**: `patches/0001-...` deja de ser necesario; aplica 0002, 0003, 0004 y 0005 y adapta 0002/0004/0005 a la implementación fusionada (los conflictos se concentran en los mismos archivos Kitty y en `TerminalView`).

## 2. Crear la rama nueva

```bash
git checkout -b ime-opencode-official-kitty-$(date +%Y%m%d) upstream/master
```

Si el PR `#5238` **no** está fusionado todavía, aplica primero su parche y confirma que compila:

```bash
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-graphics-pr5238.patch
git apply /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-graphics-pr5238.patch
git add -A && git commit -m "chore: apply upstream kitty graphics PR 5238"
```

Aplica nuestras capas:

```bash
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0002-termux-ime-dashboard-official.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0002-termux-ime-dashboard-official.patch
# tras resolver conflictos:
git add -A && git commit -m "feat: IME/Gboard, dashboard and Kitty layer on official renderer"

# opcional CI:
git apply /ruta/a/termux-opencode-ime-patch/patches/0003-ci-official-kitty-build.patch

# adjuntos de imágenes, selector de archivos y detección de prompt (opcional, encima de 0002):
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0004-termux-ime-image-attachments.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0004-termux-ime-image-attachments.patch
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0005-termux-ime-file-attachments.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0005-termux-ime-file-attachments.patch
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0006-termux-ime-agent-prompt-shape.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0006-termux-ime-agent-prompt-shape.patch
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0007-termux-drawer-catppuccin.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0007-termux-drawer-catppuccin.patch
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0008-termux-resume-rowcache-ime-wrap-caret.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0008-termux-resume-rowcache-ime-wrap-caret.patch
git apply --check /ruta/a/termux-opencode-ime-patch/patches/0009-termux-ime-keyboard-transitions.patch
git apply --3way /ruta/a/termux-opencode-ime-patch/patches/0009-termux-ime-keyboard-transitions.patch
git add -A && git commit -m "feat(ime): attach clipboard images and picked files + agent-agnostic prompt + drawer + resume/wrap fixes + keyboard transitions"
```

Si el PR `#5238` ya está en `master`, salta el paso del 0001 y aplica el 0002 con `--3way`; retira del parche las partes que upstream ya implemente.

Alternativa con rebase de la rama existente:

```bash
git checkout ime-opencode-official-kitty
git fetch upstream --tags
git rebase --onto upstream/master e2b18af ime-opencode-official-kitty
```

Conserva una rama `backup-*` antes; ante conflictos repetidos puedes activar `git config rerere.enabled true`.

## 3. Revisar cambios nuevos de Termux o del PR `#5238`

Clasifica cada cambio nuevo:

1. **Renderer oficial / Sixel / TIFF / `TerminalView` oficial**: si viene en `master`, se incorpora por la base; revisa interacciones con nuestras cachés y el bloque IME.
2. **PR `#5238`**: actualiza la base Kitty (`KittyImage`, `TerminalBitmap.buildForKittyImage`, `TerminalBuffer`, `TerminalEmulator`). Nuestra capa de placements y `KittyImage.readImageBytes` deben seguir siendo compatibles con el parser y los estados del PR.
3. **Nuestras capas 0002**: al resolver conflictos conserva íntegras las piezas de la siguiente sección.

## 4. Puntos calientes al resolver conflictos

### Kitty y rendimiento (`terminal-emulator`)

- `KittyImage.java`: parser/decoder del PR + `mZ`/`getZ()` + `readImageBytes(byte[], int, int)` (decodificación en bloque con cuartetos parciales y padding por `readImageChar`).
- `KittyImageCache.java`: clave FNV por contenido, LRU 12 entradas / 32 MiB, workers `TermuxKittyDecoder`, callbacks agrupados por `contentKey`, generación para descartar workers tras `clear()`.
- `KittyPlacement.java`: placement anclado a fila con bitmap, `contentKey`, `z`, rectángulo origen y dimensiones en celdas.
- `TerminalRow.java` / `TerminalBuffer.java`: `mKittyPlacements` por fila, `putKittyPlacement`, `removeKittyPlacements`, `applyDecodedKittyBitmap`, `collectVisibleKittyPlacements`, `clearKittyPlacements`; además `getScreenRowText(int)` para el espejo IME.
- `TerminalEmulator.java`:
  - `DECSET 2026` (`DECSET_BIT_SYNCHRONIZED_UPDATE`, deadline 150 ms, `isScreenUpdateHeld`, `refreshSynchronizedUpdateDeadline`, `screenUpdateHoldRemainingMillis`, `DECRQM`);
  - `append()` con fast path de payload Kitty hacia `readImageBytes`;
  - `placeKittyImage()`: camino de placement (image id + `c`/`r` explícitos) con caché, decodificación asíncrona y pending placements; el resto conserva `addTerminalBitmapForKittyImage` del PR;
  - `onKittyImageDecoded()` aplica en hilo principal y notifica; `collectKittyPlacements()` para el renderer;
  - `mKittyImages` con 32 imágenes / 32 MiB y limpieza coordinada de `KittyImageCache` en `store/remove/clear`.
- `TerminalSession.java`: drenaje PTY por lotes (64 KB, presupuesto 4 ms, `MSG_NEW_INPUT` reprogramado), `postOnMainThread`, `notifyScreenUpdate` retenido por `DECSET 2026` con release diferido.

### Renderer (`terminal-view`)

- `TerminalRenderer.java`: conserva el render directo oficial y añade:
  - `renderRowsCached` → `TerminalRowCache` en API ≥ 29 con canvas hardware; fallback directo en API < 29/software;
  - `drawRow` extraído para grabar filas;
  - `renderKittyPlacements()` tras las filas, ordenado por `z`, `drawBitmap` con `srcRect`/`destRect`, mipmap si reduce mucho.
- `TerminalRowCache.java`: `RenderNode` por fila, invalidación por fila/generación/cursor/selección/paleta/columnas/vídeo inverso y `mHasTerminalBitmap`.
- `TerminalView.java`: bloque IME completo; no debe perderse al actualizar el `TerminalView` oficial.

### IME/Gboard y pegado (`terminal-view/TerminalView.java`, `ImePromptText.java`)

Conserva íntegras las piezas del espejo IME:

- Campos/helpers: `mUseTextInputType`, `mTextInputConnection`, `mPersistedText/Cursor`, `mPersistedPastedTokenPayloads`, `mHistoryIndex/Draft`, `mImeRestartPosted`, `requestImeRestart()`, `resetImeMirrorState()`, `setUseTextInputType()`, `pasteText()`.
- `onCreateInputConnection()`: rama `mUseTextInputType` con `TYPE_CLASS_TEXT | TYPE_TEXT_VARIATION_NORMAL`, `IME_ACTION_SEND`, selección inicial persistida y creación de `TerminalInputConnection`.
- Clase interna `TerminalInputConnection` completa:
  - espejo, sync por grafemas, historial, resync, `mHiddenPromptUi`, caret real del emulador, toque, placeholder;
  - helpers de tokens compactos (`reconcilePastedTokenPayloads`, `findAdjacentPastedTokenToExpand`, `expandPastedTokenInMirror`, `setPastedTokenPayload`);
  - `moveTerminalCursor()` con saltos atómicos, `syncEditorToTerminal()` con `deletionUnitCount()`, `handleCursorKeyFromView()` con `previousCursorOffset`/`nextCursorOffset`;
  - `pasteIntoMirror()/pasteIntoMirrorRange()` (bracketed paste, compactación, expansión de token repetido) y enrutado de `commitText()`/`replaceText()` por `shouldRouteAsOpenCodePaste()`;
  - `deleteSurroundingTextInternal()` y borrado atómico de tokens;
  - `findPromptCaretCell()` leyendo `mEmulator.getCursorRow()/getCursorCol()`;
  - `handlePromptClickSynchronously()` con expansión de token y clic nativo reenviado a OpenCode.
- `attachSession()`: reset del espejo si `mUseTextInputType`.
- `onScreenUpdated()`: `mTextInputConnection.scheduleMirrorCheck(120)`.
- `sendMouseEventCode()`: interceptación del clic izquierdo con `handlePromptClickSynchronously()` y reenvío del clic a OpenCode.
- `onKeyDown()`: bloque `if (mUseTextInputType && mTextInputConnection != null)` para `DEL`, flechas planas, Enter y Escape; `scheduleMirrorCheck(60)` tras `inputCodePoint()`.
- `inputCodePoint()`: `originalCodePoint` y limpieza del espejo con `Ctrl+C`.
- `onDetachedFromWindow()`: `removeCallbacks(mImeRestartRunnable)` y `mTextInputConnection.deactivate()`.

`ImePromptText.java` y `ImePromptTextTest.java` son archivos nuevos completos (17 tests). Piezas clave si cambia OpenCode:

- `wrap()` con oportunidades de corte tras espacios y puntuación (`[ ] ( ) { } - . , : ; ! ? / \` y variantes Unicode comunes), sin romper símbolos como `_ = @ ~ + * & % $ # ^ | < > ' "`.
- `isCompactPasteText()`/`mirrorPasteText()`, `findPastedTokens()`, `pastedTokenContainingOffset()`, `pastedTokenEndingAt()`, `pastedTokenBeforeCursor()`, `expandDeletionOverPastedTokens()`, `deletionUnitCount()`, `previousCursorOffset()`, `nextCursorOffset()`.
- `reconstructRenderedLines()` con soporte de wrap suave tras puntuación sin insertar espacio fantasma.

### Transiciones de teclado (`parche 0009`)

Conserva íntegras estas piezas al actualizar `TermuxActivity`, `TermuxActivityRootView` y `TerminalView`:

- `TermuxActivity`: flags legacy edge-to-edge, `setDecorFitsSystemWindows(true)`, `enableEdgeToEdgeInsets()` + `syncImeOverlap()`; no registres `WindowInsetsAnimation.Callback`.
- `TermuxActivityRootView`: animación Choreographer del padding IME (206/310 ms), `OnApplyWindowInsetsListener` que detecta el cambio de inset y llama a `onImeAnimationStart/Progress/End`, y `notifyImeOverlap()` → `TerminalView.setImeOverlapPx()` en cada frame.
- `TermuxActivity`/`TermuxTerminalSessionActivityClient`: `mOpencodeSessionStates`, `prepareOpencodeInputTypeForSession()`, `onTerminalSessionSwitchFinished()`, llamadas antes/después de `attachSession()` y sondeo inmediato al cambiar de sesión.
- `TerminalView`: `setUseTextInputTypeForSessionAttach()`, `setUseTextInputTypeInternal()`, `mImeOverlapPx`, `isAltFullRowsMode()` (solo OpenCode en primer plano con buffer alternativo), pan de la cuadrícula (`getAltPanOffsetY`, `getAltPanShiftPx`, `getLiveOffsetY`, `drawLiveTerminal`) con seguimiento del cursor para diálogos emergentes, bandas fijadas (`shouldPinAltChrome`, `getAltHeaderBottomPx`, `getAltStatusTopPx`, `mAltTopOverlay*`, `ensureAltTopOverlayDetected`, `renderRow` en `TerminalRenderer`), cálculo de filas con altura efectiva (`viewHeight + mImeOverlapPx`), ajuste de `getColumnAndRow/getCursorY/getPointY` con pan y bandas fijadas, y el flujo de snapshot/crossfade alineado para buffer normal (`mImeSnapshot*`, `onScreenUpdated()` registrando salida, `getLastNonBlankRow()`, `analyzeImeSnapshot()`).
- `TerminalResizePolicy.java`/`TerminalResizePolicyTest.java`, `TerminalBuffer.mRenderGeneration` en `setOrClearEffect` y el `TerminalRowCache` con bounds fijos por fila.

### Adjuntos de imágenes (`parche 0004`)

- `Api25ImageContent.java`: wrapper API 25+ que declara `EditorInfo.contentMimeTypes` y atiende `commitContent`; pide/libera permiso del `InputContentInfo`. Mantener aislado de API < 25.
- `ImagePasteBridge.java`: copia del URI al archivo temporal privado con límite de 20 MB, validación de magic bytes/MIME, permiso temporal y poda de temporales.
- `ImeImageAttachment.java`: MIME aceptados/extensiones, detección por cabecera y texto de chips `[Image N]`.
- `TerminalView.java`: `pasteImageFromClipboard()`, encolado por lotes (32 rutas / 20 MB), `injectImageAttachmentPaths()` y enganche en `onCreateInputConnection()`, `onKeyDown()` (`Ctrl+V` con imagen) y acciones de pegado de los clientes. No debe romper `commitText`/`replaceText` ni el espejo IME.
- `ImeImageAttachmentTest.java`: tests JVM.

### Selector de archivos y rutas reales (`parche 0005`)

- `TermuxActivity.java`: ítem `Adjuntar archivos…` en `onCreateContextMenu()` solo si `mIsOpencodeForeground`; `launchDocumentPicker()` con `ACTION_OPEN_DOCUMENT`, `CATEGORY_OPENABLE`, `*/*`, `EXTRA_ALLOW_MULTIPLE`; recogida de URIs de `ClipData`/`data` en `onActivityResult` y llamada a `TerminalView.attachFilesFromPicker()`. Recursos de texto en `strings.xml`.
- `AndroidFilePathResolver.java`: resolución de ruta real para `com.android.externalstorage.documents`, descargas, MediaStore, `com.termux.documents`, `raw:` y `_data`/`relative_path` genéricos. No debe devolver rutas para proveedores en nube; el llamador avisa y omite.
- `ImagePasteBridge.java`: `enqueuePickedFiles()`/`preparePickedFiles()`/`copyPickedFileToTemp()`; conserva `enqueue()` para imágenes del IME. Los compatibles ≤20 MB se copian a `cache/opencode-paste/`; incompatibles o >20 MB no se copian.
- `ImeImageAttachment.java`: `compatibleExtensionForFile()`, `isCompatibleExtension()` (imágenes/PDF/SVG; vídeo solo con `rich_media`), `sanitizeTemporaryFileName()` y `mirrorAttachmentTextForPaths()` para chips `[Image N]`/`[PDF N]`/`[Video N]`/`[SVG: nombre]`.
- `TerminalView.java`: `attachFilesFromPicker()`, lectura de `experimental.rich_media` en `cli.json`, cola de lotes compatibles y cola de rutas visibles por línea con espera entre pegos; `injectCompatibleAttachmentPaths()` e `injectPlainPath()`; no romper el espejo ni el pegado normal.
- `ImeImageAttachmentTest.java`: ampliado a 9 tests (clasificación de selector, saneado y chips mixtos).

### Detección de prompt para cualquier agente (`parche 0006`)

- `ImePromptText.java`: `isBoxDrawingChar()`, `findPromptBorderPrefix()`, `isPromptFooterRow()`, `isPromptBottomBorderRow()` e `isPromptShapeAt()`; no volver a introducir comparaciones fijas con `Build`/`esc` en el footer.
- `TerminalView.java`: `promptBorderPrefix()` y `promptShapeAt()` delegan en `ImePromptText`; cualquier agente (Build, Plan, Jailbreak, Shell, personalizado) mantiene el reset tras enviar y el resync al cambiar de pestaña.
- `ImePromptTextTest.java`: tests de footer/borde para agentes distintos, fallback `╹▀▀…` y rechazo de popup/transcripción.

### `TerminalBuffer`, `TerminalBitmap` y TIFF

- Conserva `getScreenRowText(int externalRow)` (lectura de fila visible recortando espacios finales) para el espejo IME.
- Conserva la detección TIFF del upstream en `TerminalBitmap.decodeByteArray(...)` y `TiffImage.java`; no dupliques decodificación en `decodeKittyImageSource`.
- No elimines el camino de celdas `buildForKittyImage`/`addTerminalBitmapForKittyImage` del PR: es el fallback para placements sin `i`/`c`/`r`.

### App, dashboard y clientes

- `TermuxActivity.java`: detección de OpenCode en primer plano vía `/proc` en hilo trabajador (`mOpencodeInputTypeExecutor`, `mOpencodeCheckerActive`, `isOpencodeForeground`, `findOpencodeChildInPgrp`, `applyOpencodeInputType`, `refreshContextualExtraKeys`), overlay nativo (`showNativeHomeOverlay`, `hideNativeHomeOverlay`, `maybeShowNativeHome`, `toggleNativeHome`), drawer/acciones (`openDashboardSession`, `openUpdateSession`, `requestPackageUpdate`, `showCommandPalette`, `setQuickActionsView`) y arranque directo del dashboard en `onServiceConnected` si no hay sesiones y `!isNativeHomeEnabled()`.
- Recursos: `activity_termux.xml` (drawer/overlay `native_home_overlay`/botones), `item_terminal_sessions_list.xml`, iconos `ic_dashboard/ic_update/ic_commands/ic_keyboard/ic_add`, `drawer_background`, `current_session*`/`session_ripple*`, colores `ui_drawer_*` en `values/colors.xml` y `values-night/colors.xml`, `styles.xml`, `themes.xml`, `themes.xml` de noche y `strings.xml`.
- **Drawer nativo Catppuccin (capa `0007-termux-drawer-catppuccin.patch`)**:
  - `activity_termux.xml`: panel de `300dp` con fondo `@drawable/drawer_background`, cabecera `◆ TERMUX` / `Panel rápido` y `settings_button` de 44dp; etiquetas `SESIONES`/`ACCIONES`; `ListView` con padding 12dp, divisor transparente de 6dp y `listSelector` transparente; botones en filas de dos columnas (`toggle_keyboard_button`, `new_session_button`, `home_dashboard_button`, `update_packages_button`) y `command_palette_button` a ancho completo.
  - `item_terminal_sessions_list.xml`: `session_index`, `session_title`, `session_status`, `session_detail`; una línea de título y una de detalle con `ellipsize="end"`.
  - `TermuxSessionsListViewController.java`: `setBackground` según tema día/noche, `setActivated(isCurrent)`, colores `ui_drawer_*`, estado `●`/`○` y detalle con spans (`ForegroundColorSpan` teal/tenue/dim); mantiene clic y pulsación larga.
  - `styles.xml`: `TermuxActivity.Drawer.QuickActionButton` con `backgroundTint`/`textColor`/`iconTint` de `ui_drawer_*`, radio 14dp, borde 1dp `ui_drawer_stroke` y ripple `ui_drawer_ripple`.
- **Reanudación y caret IME en límite de renglón (capa `0008-termux-resume-rowcache-ime-wrap-caret.patch`)**:
  - `TerminalRowCache.java`: re-graba si `!slot.node.hasDisplayList()` (HWUI descarta display lists al liberar recursos gráficos en reposo).
  - `ImePromptText.java`: `caretOffsetAtVisualColumn()` conserva el caret dentro de espacios finales consumidos al final de la última fila del layout.
  - `TerminalView.java`: usa `caretOffsetAtVisualColumn()` en resync, verificación de caret y toque.
  - `ImePromptTextTest.java`: test de regresión de fila completa + espacio consumido.
- `TermuxTerminalViewClient.java` y `TermuxTerminalSessionActivityClient.java`: el pegado llama `mActivity.getTerminalView().pasteText(text)` (no `mEmulator.paste` directo). `addToolSession()` abre dashboard/update en sesión nueva.
- `TermuxSessionsListViewController.java`, `TermuxTerminalExtraKeys.java`: lista con estado/acción, layouts contextuales (`extra-keys`/`extra-keys-shell`), claves `DASHBOARD`, `UPDATE`, `COMMANDS`, `PASTE`, `DRAWER`, `SCROLL`, y recarga solo si cambia la matriz.
- `termux-shared`: `ExtraKeysConstants` (alias especiales), `TermuxPropertyConstants`/`TermuxSharedProperties` (`extra-keys-shell` y su valor por defecto).
- `app/build.gradle`: `versionCode 1002`, `versionName "0.118.3"` (el workflow la sobrescribe con `0.118.3+<sha>`).

### Tests y CI

- `terminal-emulator/src/test`: `KittyGraphicsTest` (protocolo + splits + bulk), `KittyPlacementLayerTest` (anclaje/scroll/borrado/clear), `DecSetTest` (2026 reset, timeout, DECRQM), más el resto de la suite oficial. Referencia actual: **229 tests** en `terminal-emulator`.
- `terminal-view/src/test`: `ImePromptTextTest` (18 tests) e `ImeImageAttachmentTest` (9 tests), **27 tests** en total. Total local junto a `terminal-emulator`: **256 tests**.
- Workflows: rama `ime-opencode-official-kitty`, draft `ime-opencode-1002-official-kitty-test`; si cambia el nombre de rama o `versionCode`, actualiza `debug_build.yml`, `run_tests.yml` y `scripts/verify-apk.sh`.
- Firma: **no cambies** `signingConfigs.debug` (`testkey_untrusted.jks`, SHA-256 `b6da0148…48ee5e1`).

### `extras/termux-home/` (fuera del APK)

Los scripts del dashboard de shell (`termux-home.sh`, `termux-dashboard`, `termux-update`, `config.sh`, `bashrc.snippet`, `instalar.sh`) no están en los parches de la app. Si actualizas el dashboard en tu dispositivo, copia la versión actualizada al repo público en `extras/termux-home/` y documenta cambios en `extras/termux-home/README.md`. El instalador `instalar.sh` descarga o copia estos archivos a `$HOME`, conserva un `config.sh` existente y añade el fragmento a `.bashrc` solo si aún no carga `termux-home.sh`.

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
- En CI Linux deben pasar `Build` y `Unit tests` de la rama (incluye `:app:testDebugUnitTest`).

Build de APK: ver [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md).

## 6. Verificar el APK

```bash
bash scripts/verify-apk.sh /ruta/al/termux-app_..._arm64-v8a.apk 1002
```

Debe comprobar `com.termux`, `versionCode 1002`, `arm64-v8a`, firma v1+v2 con el certificado testkey, y presencia en DEX de:

- IME/dashboard: `isPromptPlaceholderLine`, `mHiddenPromptUi`, `findPastedTokens`, `findPromptBorderPrefix`, `isPromptShapeAt`, `caretOffsetAtVisualColumn`, `openDashboardSession`, `session_detail`;
- Kitty/rendimiento: `KittyImageCache`, `KittyPlacement`, `TerminalRowCache`, `readImageBytes`, `hasDisplayList`;
- Adjuntos de imágenes: `ImeImageAttachment`, `ImagePasteBridge`, `Api25ImageContent`;
- Selector de archivos: `AndroidFilePathResolver`, `enqueuePickedFiles`, `attachFilesFromPicker`.

Copia solo el APK final a `/sdcard/Download/termux-ime-opencode-1002-resume-ime-wip-arm64.apk` (o nombre equivalente; SHA-256 de referencia `fa876a78d2e5daed2e1de653d78bb40005557c3ac36c2cbe6cd968cea2a9807e`), borra el draft release de prueba si se usó (`gh release delete ime-opencode-1002-official-kitty-test -R <repo> --yes`) y limpia temporales.

> En Termux/arm64 el NDK precompilado es `linux-x86_64` y no puede ejecutarse. Para builds locales que solo cambian Java/recursos, parte de las librerías `lib/arm64-v8a/*.so` de un APK anterior, colócalas en `app/src/main/jniLibs/arm64-v8a/`, ejecuta `:app:assembleDebug` excluyendo las tareas `configureNdkBuildDebug[*]`/`buildNdkBuildDebug[*]` de `:app`, `:terminal-emulator` y `:termux-shared`, y retira `jniLibs` del árbol de trabajo antes de commitear. Verifica que el APK conserve `lib/arm64-v8a/` y que el SHA de cada `.so` coincida con el APK de referencia. En CI Linux normal no hace falta este rodeo.

## 7. Instalación y prueba real

1. Instala manualmente el APK encima de la build actual (no desinstales).
2. Verifica por ADB que la build instalada coincide byte a byte:
   ```bash
   adb shell dumpsys package com.termux | grep -E 'versionName=|versionCode=|lastUpdateTime=|firstInstallTime='
   P=$(adb shell pm path com.termux | head -1 | sed 's/^package://')
   adb exec-out cat "$P" | sha256sum
   sha256sum /sdcard/Download/termux-ime-opencode-1002-resume-ime-wip-arm64.apk
   ```
3. Ejecuta la matriz de pruebas de [BUILD_TEST_VERIFY.md](BUILD_TEST_VERIFY.md), en especial:
   - reposo/pantalla apagada y vuelta a Termux (filas completas, sin bloque negro) y espacio al final exacto del renglón (predicciones de la palabra siguiente);
   - drawer nativo rediseñado: cabecera, tarjeta de sesión sin cortes raros, botones completos, modo día/noche y acciones;
   - primer arranque con `show_native_home=false`, overlay nativo, drawer, actualizar y comandos;
   - placeholder, `/models` + `Search`, escritura/borrado/sugerencias con Gboard;
   - pegado compacto `[Pasted ~N lines]` y expansión de tokens;
   - **carga inicial simultánea de varias fotos/thumbnails, scroll con muchas imágenes, reaparición de imágenes ya vistas y salida a shell normal**;
   - teclas extra contextuales (`extra-keys`/`extra-keys-shell`) en una sola fila y pegado desde ambos portapapeles;
   - adjuntos de imágenes desde Gboard/portapapeles: chip `[Image N]`, archivo temporal en `cache/opencode-paste/`, pegado de texto intacto, composición/cursor y límites;
   - selector «Adjuntar archivos…» de More: PDF/imagen/SVG/vídeo compatible copiado a temporal, archivos incompatibles o >20 MB con ruta real visible una por línea, mezcla, nube omitida y modalidad del modelo (PDF requiere modelo con soporte PDF).

## 8. Si el parche nuevo necesita cambios

Regenera los parches limitados a las rutas de la implementación, sin `BACKUP.md` ni archivos temporales:

```bash
# 0001: contenido exacto del PR #5238 sobre la base correspondiente
git diff <base-pr>..<commit-pr> -- \
  terminal-emulator/src/main terminal-emulator/src/test \
  > patches/0001-termux-kitty-graphics-pr5238.patch

# 0002: nuestras capas sobre el PR aplicado (sin workflows ni 0004)
git diff <commit-pr-aplicado>..<commit-antes-de-imagenes> -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0002-termux-ime-dashboard-official.patch

# 0003: CI sobre la base
git diff <base-upstream>..HEAD -- .github/workflows \
  > patches/0003-ci-official-kitty-build.patch

# 0004: adjuntos de imágenes (encima de 0002)
git diff <commit-antes-de-imagenes>..<commit-antes-de-selector> -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0004-termux-ime-image-attachments.patch

# 0005: selector de archivos y rutas reales (encima de 0004)
git diff <commit-antes-de-selector>..<commit-antes-de-0006> -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0005-termux-ime-file-attachments.patch

# 0006: detección de prompt independiente del agente (encima de 0005)
git diff <commit-antes-de-0006>..<commit-antes-de-0007> -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0006-termux-ime-agent-prompt-shape.patch

# 0007: rediseño del drawer nativo con paleta Catppuccin (encima de 0006)
git diff <commit-antes-de-0007>..<commit-antes-de-0008> -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0007-termux-drawer-catppuccin.patch

# 0008: filas tras reposo y caret IME tras espacio consumido en el límite del renglón (encima de 0007)
git diff <commit-antes-de-0008>..HEAD -- \
  app terminal-emulator terminal-view termux-shared \
  > patches/0008-termux-resume-rowcache-ime-wrap-caret.patch
```

Comprueba en un checkout limpio que los ocho aplican en orden (`git apply --check`) y que el árbol resultante coincide con tu rama. Si el PR ya está fusionado, puedes combinar 0001+0002 en un único parche de implementación o mantener 0002 separado y documentar que 0001 ya no aplica.
