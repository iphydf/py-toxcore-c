#!/usr/bin/env bash
# Build PyTox's arm64 debug APK with buildozer inside shell.nix, into OUT
# (by default ~/.cache/pytox-android/out).
#   nix-shell android_support/nix/shell.nix --run android_support/nix/build.sh
set -euo pipefail
venv=~/.cache/pytox-android/venv
out=${OUT:-$HOME/.cache/pytox-android/out}
client=$(cd "$(dirname "$0")/../.." && pwd)
if [ ! -x "$venv/bin/buildozer" ]; then
  python3 -m venv "$venv"
  # Buildozer 1.6.0 requires cython<3.0. Python 3.14 cannot build older Cython.
  "$venv/bin/pip" install -q Cython==3.2.4 setuptools pexpect packaging
  "$venv/bin/pip" install -q --no-deps buildozer==1.6.0
fi
# Make the fonts with the python from shell.nix, which has fontTools.
shell_python=$(command -v python3)
# As if activated: buildozer pip-installs with --user otherwise.
export VIRTUAL_ENV="$venv" PATH="$venv/bin:$PATH"
# Store the global buildozer cache (p4a downloads) under ~/.cache.
mkdir -p ~/.cache/buildozer "$out"
[ -e ~/.buildozer ] || ln -s ~/.cache/buildozer ~/.buildozer
# Place the nixpkgs SDK and NDK in the buildozer platform directory. The
# downloaded binaries fail on NixOS. Buildozer 1.6 only accepts APP_* overrides
# for spec keys. An SDK update fails on the read-only store. Buildozer ignores
# the error.
platform=~/.buildozer/android/platform
mkdir -p "$platform"
# Make an SDK of links to the nixpkgs one, but with our own sdkmanager:
# buildozer runs the old tools/bin/sdkmanager to list and install packages,
# and that doesn't run on Java 17.
sdk=~/.cache/pytox-android/android-sdk
rm -rf "$sdk"
mkdir -p "$sdk/tools/bin"
for f in "$ANDROID_HOME"/*; do
  case "$(basename "$f")" in
    tools|cmdline-tools) ;;
    *) ln -s "$f" "$sdk/" ;;
  esac
done
# python-for-android runs cmdline-tools/latest's avdmanager.
mkdir -p "$sdk/cmdline-tools"
for f in "$ANDROID_HOME"/cmdline-tools/*; do ln -s "$f" "$sdk/cmdline-tools/"; done
ln -s "$(ls -d "$ANDROID_HOME"/cmdline-tools/* | sort -V | tail -1)" \
  "$sdk/cmdline-tools/latest"
for f in "$ANDROID_HOME"/tools/*; do
  [ "$(basename "$f")" = bin ] || ln -s "$f" "$sdk/tools/"
done
for f in "$ANDROID_HOME"/tools/bin/*; do
  [ "$(basename "$f")" = sdkmanager ] || ln -s "$f" "$sdk/tools/bin/"
done
cp "$(dirname "$(readlink -f "$0")")/sdkmanager-stub" "$sdk/tools/bin/sdkmanager"
ln -sfn "$sdk" "$platform/android-sdk"
ndk=$(basename "$ANDROID_NDK_HOME")
ln -sfn "$ANDROID_NDK_HOME" "$platform/android-ndk-r${ndk%%.*}"
export APP_ANDROID_NDK=${ndk%%.*}

# python-for-android builds recipes in a clean environment without the
# ACLOCAL_PATH from nix-shell, so aclocal can't find the libtool macros that
# libffi's autogen needs.
wrappers=~/.cache/pytox-android/bin
mkdir -p "$wrappers"
cat >"$wrappers/aclocal" <<SH
#!/bin/sh
ACLOCAL_PATH="$ACLOCAL_PATH" exec $(command -v aclocal) "\$@"
SH
chmod +x "$wrappers/aclocal"
export PATH="$wrappers:$PATH"

# python-for-android stamps the app with the build time, and the phone unpacks
# it again only when the stamp changes. Drop the fixed time nix-shell sets for
# reproducible builds, else the phone keeps running the first install.
unset SOURCE_DATE_EPOCH

cd "$client"
# Roboto with emoji, made at build time like Go Tox's emoji font.
[ -f assets/fonts/PyToxSans-Regular.ttf ] || "$shell_python" assets/fonts/make_fonts.py
python3 android_support/aar/build_aar.py \
  --android-jar "$ANDROID_HOME/platforms/android-36/android.jar"

export BUILDOZER_BUILD_DIR="$out/build" BUILDOZER_BIN_DIR="$out/bin"
export APP_ANDROID_ARCHS=arm64-v8a
buildozer android debug

ls -t "$out"/bin/pytox-*-arm64-v8a-debug.apk | head -1
