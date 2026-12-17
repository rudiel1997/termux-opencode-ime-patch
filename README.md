# Termux + OpenCode IME/Gboard + Kitty renderer patch (arm64)

Guía reproducible y parches autocontenidos para reconstruir la implementación que permite usar **Gboard con sugerencias, autocorrección, dictado por voz, toque, portapapeles e historial** con la TUI de **OpenCode** dentro de **Termux**, y que además incorpora el **renderizador Kitty graphics + cache de filas** de Termux Launcher para que las fotos se rendericen con el mismo rendimiento y calidad.

La implementación se aplica sobre `termux/termux-app` `master` (`29e2f153`, que ya incluye Sixel) y sustituye los módulos `terminal-emulator`/`terminal-view` por los de **Termux Launcher v1.3.0** (`PickleHik3/termux-launcher`, commit `6779459`, GPLv3), re-aplicando encima nuestro espejo IME/Gboard y la compatibilidad con la app Termux estándar. No requiere modificar OpenCode ni sus datos.

> **Estado de referencia probado (2026-12-17):** rama privada `ime-opencode-suggestions`, commit `5e33767`, build `0.118.0+5e33767`, `versionCode 1020` (mismo que Termux Launcher para poder actualizar encima sin desinstalar), APK arm64-v8a firmada con la testkey pública de Termux. Ver [docs/REFERENCE_SNAPSHOT.md](docs/REFERENCE_SNAPSHOT.md).

## Contenido

| Ruta | Para qué sirve |
|---|---|
| [`patches/0001-termux-kitty-ime.patch`](patches/0001-termux-kitty-ime.patch) | Implementación completa: módulos `terminal-emulator`/`terminal-view` con Kitty graphics + renderer optimizado, espejo IME/Gboard, integración en la app, `versionCode 1020` y tests (112 archivos contra `termux-app 29e2f153`). |
| [`patches/0002-ci-ime-build.patch`](patches/0002-ci-ime-build.patch) | CI opcional: tests/build en la rama IME y subida del APK arm64 a un draft release `ime-opencode-1020-test`. |
| [`patches/optional-opencode-media-blocks.patch`](patches/optional-opencode-media-blocks.patch) | Parche opcional de una línea para OpenCode cuando se usa una build de Termux solo con Sixel: thumbnails inline en `blocks` y visor en `auto`. No es necesario en esta build con Kitty. |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Espejo IME, detección de prompt/placeholder, toque, historial, diálogos de búsqueda, logging y arquitectura general. |
| [`docs/RENDERING_KITTY.md`](docs/RENDERING_KITTY.md) | Qué se portó de Termux Launcher, por qué acelera fotos, clases nuevas, compatibilidad con la app estándar y cómo actualizarlo. |
| [`docs/UPSTREAM_UPDATE_PLAYBOOK.md`](docs/UPSTREAM_UPDATE_PLAYBOOK.md) | Procedimiento paso a paso para actualizar el parche cuando Termux o Termux Launcher saquen versiones nuevas. |
| [`docs/BUILD_TEST_VERIFY.md`](docs/BUILD_TEST_VERIFY.md) | Build local/CI, firma/versionCode, verificación de APK y matriz de pruebas reales por ADB. |
| [`docs/SIXEL_OPENCODE.md`](docs/SIXEL_OPENCODE.md) | Base Sixel, Kitty, y estado del reporte/PR enviado al paquete `opencode` de Termux por el lag de thumbnails. |
| [`docs/REFERENCE_SNAPSHOT.md`](docs/REFERENCE_SNAPSHOT.md) | Datos exactos de la build validada, tests, dispositivo, pruebas reales y riesgos conocidos. |
| [`scripts/verify-apk.sh`](scripts/verify-apk.sh) | Verificación automática de badging, ABI, firma, SHA-256 y presencia de código IME/Kitty en DEX. |

## Base de Termux y Kitty

- `termux/termux-app` `master` `29e2f153cbc2434c7a448b16125cd800889ccf15` ya contiene Sixel (`TerminalSixel`, `TerminalBitmap`, `TerminalRenderer`).
- Para Kitty graphics y el renderer optimizado, el parche usa como base el código de `terminal-emulator`/`terminal-view` de `PickleHik3/termux-launcher` **v1.3.0** (`67794593008a8b4e6cac1274085aaeb9347d1976`), que implementa Kitty graphics Tier 2 + animaciones/placeholders y el cache de filas.
- OpenCode/OpenTUI en modo `protocol="auto"` elige **Kitty** antes que Sixel; por eso las fotos y thumbnails dejan de redibujarse como mapas de bits Sixel al hacer scroll y pasan por `KittyImageStore`/`KittyPlacement`/`KittyLayerPainter` con caches de filas.

## Inicio rápido

Requisitos: `git`, JDK 17, Android SDK/Gradle wrapper del repo (Termux o Linux). Para pruebas reales: dispositivo arm64 con Termux instalado y ADB.

```bash
git clone https://github.com/termux/termux-app.git
cd termux-app
git fetch --tags origin
git checkout -b ime-opencode-suggestions 29e2f153cbc2434c7a448b16125cd800889ccf15

git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch
git apply /ruta/a/termux-opencode-ime-patch/patches/0001-termux-kitty-ime.patch

# Opcional: CI de la rama + draft release (revisa antes el tag/versionCode del workflow)
git apply /ruta/a/termux-opencode-ime-patch/patches/0002-ci-ime-build.patch

git add -A
git commit -m "feat: port Kitty renderer and IME/Gboard support for OpenCode"
```

Tests locales (en Termux o Linux):

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

En Termux `:app:testDebugUnitTest` está bloqueado por el `aapt2` Linux x86_64; esa tarea se valida en CI Linux con `:app:testDebugUnitTest`. Para comprobar `:app:compileDebugJavaWithJavac` localmente en Termux puede pasarse el `aapt2` de Termux:

```bash
./gradlew :app:compileDebugJavaWithJavac \
  -Pandroid.aapt2FromMavenOverride=/data/data/com.termux/files/usr/bin/aapt2 --offline
```

Build de APK (igual que el workflow):

```bash
export TERMUX_APP_VERSION_NAME="0.118.0+$(git rev-parse --short=7 HEAD)"
export TERMUX_APK_VERSION_TAG="v0.118.0+$(git rev-parse --short=7 HEAD)-apt-android-7-github-debug"
export TERMUX_PACKAGE_VARIANT=apt-android-7
./gradlew assembleDebug
```

El APK queda en `app/build/outputs/apk/debug/`; verifícalo con `scripts/verify-apk.sh`.

## Reglas de oro para actualizar Termux sin romper la instalación

1. **Nunca desinstales ni borres datos** (`pm uninstall`, `pm clear`): se pierde Termux/OpenCode.
2. **Mantén la misma firma** (`testkey_untrusted.jks`, certificado SHA-256 `b6da0148…48ee5e1`) para instalar encima de la build actual.
3. **No bajes el `versionCode`** por debajo del instalado. La build de referencia usa `1020` (igual que Termux Launcher `com.termux` v1.3.0). Si instalaste Termux Launcher u otra build con `versionCode N`, el fork debe usar `>= N`.
4. **Si vienes de Termux Launcher**, ojo: su edición `com.termux` reescribe `~/.termux/termux.properties` (claves `tool:` e iconos Nerd Font) y deja `extra-keys` en blanco en Termux estándar. Restaura:
   `extra-keys = [[ESC, TAB, CTRL, ALT, LEFT, DOWN, UP, RIGHT, KEYBOARD]]`
   y ejecuta `termux-reload-settings` (o reabre la app).
5. **No instales por ADB mientras OpenCode/el agente corre en ese mismo dispositivo**: instalar el APK mata la sesión en curso. Copia el APK a `/sdcard/Download/` e instálalo manualmente desde Android.
6. **No toques OpenCode** para esta implementación. El parche de IME/render es solo de Termux.
7. Los logs de diagnóstico del IME están detrás de *Termux → Debugging → Terminal View Key Logging* (desactivado por defecto). Puedes dejarlos compilados para depurar fallos futuros.

## Actualización futura en 3 pasos

1. Actualizar la base a `termux/termux-app` `master`/release nuevo (verifica que incluya Sixel) y, si hay mejoras de renderizado, al tag nuevo de `PickleHik3/termux-launcher`.
2. Aplicar `patches/0001-termux-kitty-ime.patch` con `git apply --3way` (o reemplazar los módulos del renderer y re-aplicar el bloque IME) y resolver conflictos con [docs/UPSTREAM_UPDATE_PLAYBOOK.md](docs/UPSTREAM_UPDATE_PLAYBOOK.md).
3. Pasar tests locales + CI, verificar APK y probar en dispositivo con la matriz de [docs/BUILD_TEST_VERIFY.md](docs/BUILD_TEST_VERIFY.md).

## Origen y licencia

Los parches derivan de `termux/termux-app` (GPLv3), de `PickleHik3/termux-launcher` v1.3.0 (`6779459`, GPLv3, del que procede el renderer Kitty/Sixel y el cache de filas) y de la implementación de espejo IME desarrollada para uso personal en `rudiel1997/termux-sixel-arm64`. Consulta [`LICENSE.md`](LICENSE.md) y [docs/RENDERING_KITTY.md](docs/RENDERING_KITTY.md) para atribución y detalles.
