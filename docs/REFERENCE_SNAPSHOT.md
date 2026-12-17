# Snapshot de referencia validado

## Repositorio y commits

- Repo de trabajo privado: `rudiel1997/termux-sixel-arm64`
- Rama: `ime-opencode-suggestions`
- Commit de referencia: `808559b04dcdb73cfa717b982ef561055f23c56a`
  (`fix(ime): ignore OpenCode empty-prompt placeholder in mirror and touch`)
- Base upstream: `termux/termux-app` `master`
  `29e2f153cbc2434c7a448b16125cd800889ccf15` (2026-12-10, incluye Sixel y decode TIFF)
- `master` local de trabajo: `e1b131c7ecba47a0e154781c046b25fc533c5a9` (no se tocó)
- Parche limpio contra `29e2f153`: `patches/0001-ime-opencode.patch`
  (7 archivos, +2515/−7 líneas; aplica con `git apply --check`).

Commits funcionales de la rama (de antiguo a nuevo; `ec8346a` es el sync oficial de Termux):

```text
3f958cd feat(ime): use text input type while opencode is foreground
...
f3b7dc9 fix(ime): reset mirror when OpenCode clears the prompt and resync caret after edits
ec8346a chore(upstream): sync Termux master through 29e2f153 (post-v0.118.3)
6d1709a ci: build and unit-test ime-opencode-suggestions branch on push
3d01b8a fix(ime): Unicode/grapheme-aware prompt sync, adaptive geometry and cleanup
a44308e fix(ime): keep LF newlines in IME-inserted text and sync selection before paste
e5f0f18 fix(ime): normalize CRLF/CR from IME text and reuse BreakIterator on long prompts
4ef106f fix(ime): eliminate stale prompt ghost, harden resync/caret and Unicode emoji width
8950151 fix(ime): never strip trailing spaces during visible-prompt adoption; settle local edits
381e7c3 fix(ime): use dominant footer background for contrast caret detection
808559b fix(ime): ignore OpenCode empty-prompt placeholder in mirror and touch
```

## APK de referencia

| Campo | Valor |
|---|---|
| Archivo final | `/sdcard/Download/termux-ime-opencode-1003-arm64.apk` |
| SHA-256 | `639174fde84cde47b15813875821b251d6c628cd00daf797069e426448bbca06` |
| Tamaño | `38,502,408` bytes |
| package | `com.termux` |
| versionCode | `1003` |
| versionName | `0.118.0+808559b` |
| ABI | `arm64-v8a` (única en `lib/`) |
| Firma | v1+v2 (JAR + APK Signature Scheme v2) |
| Certificado SHA-256 | `b6da01480eefd5fbf2cd3771b8d1021ec791304bdd6c4bf41d3faabad48ee5e1` |
| Firma | testkey pública de Termux (`testkey_untrusted.jks`) |
| Código IME en DEX | `isPromptPlaceholderLine` presente en `classes2.dex` |
| Draft release de prueba | borrado tras copiar el APK |

Se verificó que el `base.apk` instalado en el dispositivo tiene exactamente el mismo SHA-256 que el archivo final.

## Tests y CI

- Local:
  - `:terminal-view:testDebugUnitTest`: 10 tests (`ImePromptTextTest`), 0 fallos.
  - `:terminal-emulator:testDebugUnitTest`: 147 tests, 0 fallos.
  - `:app:testDebugUnitTest` local: bloqueado en Termux/arm64 por `aapt2` Linux x86_64.
- CI Linux (commit `808559b`):
  - Build push: run `50021159923` — success.
  - Unit tests push: run `50021159836` — success (incluye `:app:testDebugUnitTest`).

## Dispositivo de prueba

| Campo | Valor |
|---|---|
| Modelo | POCO `2602BPC18G` (`dash_global`) |
| Android | 17 / API 37 |
| Pantalla | 1280×2772, densidad 520 |
| Grid PTY | 60 columnas × 30 filas con teclado visible |
| Gboard | `com.google.android.inputmethod.latin` `18.6.11.1002251336-release-arm64-v8a` |
| OpenCode | `2.5.1-3` |
| Termux | `versionCode 1003`, `versionName 0.118.0+808559b` |

## Pruebas reales pasadas con `808559b`

- Sesión nueva: placeholder `Ask anything… "Fix a TODO in the codebase"` visible en gris; la barra de Gboard muestra iconos de herramientas, sin sugerencias contaminadas.
- Toque sobre el placeholder (`TODO`): no aparecen sugerencias `TODO / codebase`; el espejo no se mueve al offset del placeholder.
- Escritura Gboard `hola`: prompt `hola` y sugerencias `hola / Hola / holaaa`.
- Borrado con Backspace ×4: vuelve el placeholder y la barra de Gboard recupera iconos limpios.
- Backspace con prompt vacío/placeholder: no corrompe ni cambia la pantalla.
- Cierre de la pestaña nueva con leader `w` (`Ctrl+X`, `w`): vuelve la sesión original con el prompt vacío y Gboard normal.
- En la build anterior `381e7c3` se reprodujo el fallo: tocar `"broken"` en el placeholder hacía que Gboard sugiriera `broken / broke / 🔗 / ❤️`; en `808559b` ya no ocurre.

## Logs de diagnóstico

- `terminal_view_key_logging_enabled` ausente en `shared_prefs/com.termux_preferences.xml` → valor por defecto `false` (`TermuxPreferenceConstants.TERMUX_APP.DEFAULT_VALUE_TERMINAL_VIEW_KEY_LOGGING_ENABLED`).
- `log_level = 1` (Normal), por debajo de Debug (`2`) → el `Logger.logDebug("opencode foreground=...")` no se emite.
- En `logcat` no había entradas `IME:` ni `TerminalView`.
- Decisión: dejar los logs compilados y desactivados para diagnóstico futuro; no afectan al uso normal.

## Riesgos residuales

- Geometría del prompt asumida (`startCol=5`, ancho `columns-9`, footer `last+2`, borde `last+3`): revisar si OpenCode cambia la UI.
- Reconstrucción multilínea heurística en filas de ancho completo; se rechaza si el prompt toca el borde superior.
- Dependencia de keybinds `Ctrl+A`/`Ctrl+E` para movimientos optimizados, con verificación de caret y fallback por flechas.
- Prefijos de placeholder en inglés de OpenCode 2.5.1; actualizar `ImePromptText.isPromptPlaceholderLine` si cambian.
- El `aapt2` de Gradle no corre en Termux/arm64 para `:app`; usar CI Linux para esa tarea.
- `versionCode 1003` y firma testkey son obligatorios para actualizar la instalación actual sin desinstalar.
