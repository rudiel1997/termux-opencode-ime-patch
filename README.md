# Termux + OpenCode IME/Gboard patch (arm64)

Guía reproducible y parches autocontenidos para reconstruir la implementación que permite usar **Gboard con sugerencias, autocorrección, dictado por voz, toque, portapapeles e historial** con la TUI de **OpenCode** dentro de **Termux** en Android/arm64.

La implementación se aplica sobre `termux/termux-app` `master`, que ya incluye el soporte **Sixel** de Termux. No requiere modificar OpenCode ni sus datos: el parche vive entero en la app Termux.

> **Estado de referencia probado (2026-12-17):** rama privada `ime-opencode-suggestions`, commit `808559b`, build `0.118.0+808559b`, `versionCode 1003`, APK arm64-v8a firmada con la testkey pública de Termux. Ver [docs/REFERENCE_SNAPSHOT.md](docs/REFERENCE_SNAPSHOT.md).

## Contenido

| Ruta | Para qué sirve |
|---|---|
| [`patches/0001-ime-opencode.patch`](patches/0001-ime-opencode.patch) | Implementación completa de IME/Gboard sobre `termux/termux-app` (7 archivos). |
| [`patches/0002-ci-ime-build.patch`](patches/0002-ci-ime-build.patch) | CI opcional: tests/build en la rama IME y subida del APK arm64 a un draft release. |
| [`patches/optional-opencode-media-blocks.patch`](patches/optional-opencode-media-blocks.patch) | Parche de una línea para OpenCode: thumbnails inline en `blocks` y visor a pantalla completa en `auto` (Sixel/Kitty). Ver [docs/SIXEL_OPENCODE.md](docs/SIXEL_OPENCODE.md). |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Cómo funciona el espejo IME, detección del prompt, toque, historial, placeholder y logging. |
| [`docs/UPSTREAM_UPDATE_PLAYBOOK.md`](docs/UPSTREAM_UPDATE_PLAYBOOK.md) | Procedimiento paso a paso para actualizar el parche cuando Termux saque una versión nueva. |
| [`docs/BUILD_TEST_VERIFY.md`](docs/BUILD_TEST_VERIFY.md) | Build local, CI, firma/versionCode, verificación de APK y matriz de pruebas reales por ADB. |
| [`docs/SIXEL_OPENCODE.md`](docs/SIXEL_OPENCODE.md) | Base Sixel de Termux y reporte/PR enviado a OpenCode oficial por el lag de thumbnails con muchas fotos. |
| [`docs/REFERENCE_SNAPSHOT.md`](docs/REFERENCE_SNAPSHOT.md) | Datos exactos de la build validada, tests, dispositivo y riesgos conocidos. |
| [`scripts/verify-apk.sh`](scripts/verify-apk.sh) | Verificación automática de badging, ABI, firma, SHA-256 y presencia del código IME. |

## Base de Termux y Sixel

- `termux/termux-app` `master` en `29e2f153cbc2434c7a448b16125cd800889ccf15` (2026-12-10) ya contiene `TerminalSixel`, `TerminalBitmap`/TIFF y el render Sixel en `TerminalRenderer`.
- `patches/0001-ime-opencode.patch` fue generado contra exactamente ese commit y aplica limpio con `git apply`.
- Si en el futuro partes de una release estable que aún no trae Sixel, usa `upstream/master` como base (o incorpora primero los commits Sixel oficiales). No necesitas parches Sixel propios para la base.

## Inicio rápido

Requisitos: `git`, JDK 17, Android SDK/Gradle wrapper del repo (Termux o Linux). Para pruebas reales: dispositivo arm64 con Termux instalado y ADB.

```bash
git clone https://github.com/termux/termux-app.git
cd termux-app
git checkout -b ime-opencode-suggestions 29e2f153cbc2434c7a448b16125cd800889ccf15

git apply --check /ruta/a/termux-opencode-ime-patch/patches/0001-ime-opencode.patch
git apply /ruta/a/termux-opencode-ime-patch/patches/0001-ime-opencode.patch

# Opcional: CI de la rama + draft release (revisa antes el tag/versionCode del workflow)
git apply /ruta/a/termux-opencode-ime-patch/patches/0002-ci-ime-build.patch

git add -A
git commit -m "feat(ime): Gboard text input support for OpenCode prompt"
```

Tests locales (en Termux o Linux):

```bash
JAVA_HOME=/data/data/com.termux/files/usr/lib/jvm/java-17-openjdk \
  ./gradlew :terminal-view:testDebugUnitTest :terminal-emulator:testDebugUnitTest \
  --offline --console=plain
```

En Termux `:app:testDebugUnitTest` está bloqueado por el `aapt2` Linux x86_64; esa tarea se valida en CI Linux con `:app:testDebugUnitTest`.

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
3. **No bajes el `versionCode`** por debajo del instalado. La build de referencia usa `1003`; cuando Termux suba su `versionCode`, ajusta el fork a un valor igual o mayor.
4. **No instales por ADB mientras OpenCode/el agente corre en ese mismo dispositivo**: instalar el APK mata la sesión en curso. Copia el APK a `/sdcard/Download/` e instálalo manualmente desde Android.
5. **No toques OpenCode** para esta implementación. El parche de IME es solo de Termux.
6. Los logs de diagnóstico del IME están detrás de *Termux → Debugging → Terminal View Key Logging* (desactivado por defecto). Puedes dejarlos compilados para depurar fallos futuros.

## Actualización futura en 3 pasos

1. Actualizar la base a `termux/termux-app` `master`/release nuevo (primero verifica que incluya Sixel).
2. Aplicar `patches/0001-ime-opencode.patch` con `git apply --3way` y resolver conflictos con la lista de [docs/UPSTREAM_UPDATE_PLAYBOOK.md](docs/UPSTREAM_UPDATE_PLAYBOOK.md).
3. Pasar tests locales + CI, verificar APK y probar en dispositivo con la matriz de [docs/BUILD_TEST_VERIFY.md](docs/BUILD_TEST_VERIFY.md).

## Origen y licencia

Los parches derivan de `termux/termux-app` (GPLv3) y de la implementación de espejo IME desarrollada para uso personal en `rudiel1997/termux-sixel-arm64`. Consulta [`LICENSE.md`](LICENSE.md) para la licencia y excepciones de Termux.
