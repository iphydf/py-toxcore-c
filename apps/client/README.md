# PyTox

A cross-platform Tox chat client for desktop (Linux, macOS, Windows) and Android,
built with [Kivy](https://kivy.org/) on top of `py_toxcore_c` from this repository.

- `pytox_client`: the single-threaded Tox engine (`ToxClient`), the SQLite store
  (`chats.db`, schema-compatible with `kTox`), platform adapters (`DesktopPlatform`,
  `AndroidPlatform`), Unix-socket IPC (`service_ipc.py`), QR helper (`segno`), and
  responsive Material-3-inspired UI (`ui/`). On wide windows (`>= 720dp`) it shows
  the chat list alongside the active chat or detail page; on narrow/phone screens
  it displays one page at a time.
- Group chats (NGC): create private or public groups, join public groups by chat
  ID, accept friend invites and chat with per-sender names. Founders and
  moderators can set topics, change roles and remove peers. Founders also
  configure privacy, topic lock, password and peer limits. PyTox saves founder
  keys across restarts (`experimental_groups_persistence`).
- Audio and video calls over toxav (`calls.py`) allow a single active call. A
  dedicated call page displays remote and local video and logs a chat note when
  a call ends. Threads pass raw audio and video bytes (`media.py`); the GPU
  converts YUV frames to colours (`ui/video.py`). Desktops use PortAudio
  (`sounddevice`) and V4L2 cameras (`media_desktop.py`).
- Emoji: Kivy renders text from a single font without fallback. At build time
  `assets/fonts/make_fonts.py` merges Noto Emoji outlines into Kivy Roboto via
  fontTools. Generated fonts are excluded from git; missing fonts render emoji
  as boxes.
- `main.py`: entry point used on both desktop and Android (`buildozer`).
- `android_support/`: the `python-for-android` foreground service (`service.py`),
  local NDK recipes (`libsodium`, `opus`, `libvpx`, `ctoxcore`, `pytox`), and
  `aar/`: a small support library with the `FileProvider`, its paths, the
  receivers, and the Java side of calls (sound, cameras, notifications).

## Running with Bazel

```sh
bazel run //py_toxcore_c/apps/client:client
bazel run //py_toxcore_c/apps/client:client -- --profile /tmp/pytox-dev
bazel run //py_toxcore_c/apps/client:client -- --theme dark
bazel test //py_toxcore_c/apps/client/...
```

## Running standalone (outside Bazel)

Run standalone after installing `py_toxcore_c`:

```sh
pip install -e py_toxcore_c/apps/client
pytox --profile /tmp/pytox-dev
```

On desktop, the default profile directory is:

- Linux: `$XDG_DATA_HOME/pytox` (default `~/.local/share/pytox`)
- macOS: `~/Library/Application Support/PyTox`
- Windows: `%LOCALAPPDATA%\PyTox`

Numbered subdirectories (`profiles/1`, `profiles/2`) store concurrent online
profiles; select active profiles from the menu. A profile stores `profile.tox`
(toxcore save data), `chats.db` (history, friend cache, requests, settings),
`files/`, `avatars/` and `avatar.png`. Legacy single-profile data migrates to
`profiles/1`.

## Android APK (Buildozer / python-for-android)

Needs Python Buildozer (`pip install buildozer`, not Bazel's `buildozer`), a JDK,
autotools and CMake. Buildozer downloads the Android SDK and NDK into `~/.buildozer`.
From `py_toxcore_c/apps/client`:

```sh
# Fonts with emoji (needs fontTools).
python3 assets/fonts/make_fonts.py

# The FileProvider and boot receiver, which python-for-android can't put in the
# manifest itself, come from a small AAR that Gradle merges in.
python3 android_support/aar/build_aar.py \
    --android-jar "$ANDROID_HOME/platforms/android-36/android.jar"

# A static toxcore for each ABI, from c-toxcore: nix-build other/android -A toxcore
export TOXCORE_ANDROID=/path/to/c-toxcore/result
export PYTOX_SRC=/path/to/py_toxcore_c    # optional; defaults to ../..
APP_ANDROID_ARCHS=arm64-v8a buildozer android debug   # one ABI is faster
adb install -r bin/pytox-*-arm64-v8a-debug.apk
```

Set `BUILDOZER_BUILD_DIR` and `BUILDOZER_BIN_DIR` to place build outputs and
APKs outside the tree. Bazel and Buildozer use Cython 3.2.4.

When "Stay connected" is enabled, the `p4a` foreground service `Tox`
(`android_support/service.py`) runs all profiles in a separate process. Profiles
remain online when the UI closes and use a private `AF_UNIX` socket
(`pytox.sock`) per profile directory. When disabled, the UI runs Tox directly.
`HandoverClient` (`handover.py`) transfers Tox on toggle by closing the profile
before the new process opens it. Disabling the setting stops the service; the UI
restarts the service if Android stops the process.

Calls run in the Tox process. In service mode, foreground service types permit
microphone and camera capture with the screen off when permissions are granted.
A second socket (`pytox-video.sock`) delivers only the latest video frame to the
UI. When "Stay connected" is off, calls only run while PyTox is visible.

## Bootstrap nodes

PyTox starts from the bundled nodes in `pytox_client/nodes.py` and never fetches a
node list at runtime. Run `./tools/update-nodes` before each release to refresh it.
