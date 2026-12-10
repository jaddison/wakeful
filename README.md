# Stay Awake

Menu bar app that keeps the display awake (stops the idle screen lock) while you're on a call.

## Build

Needs macOS 14.4+ and Xcode installed (Command Line Tools alone lack the SwiftUI macro plugins).

```sh
./build.sh                      # → build/Stay Awake.app
open "build/Stay Awake.app"
```

Copy the app to `/Applications` before turning on **Launch at login**.

## How it decides

- **On** when a watched app uses the mic, or the camera is in use, for longer than the start delay (default 5 s).
- **Stays on** while an app that started the call is still playing audio, and for the grace period after (default 2 min).
- Uses the same power assertion as `caffeinate -d`, or `-i` with "System only".

## Use

| Action | Result |
|---|---|
| Click | Status, auto on/off, manual keep-awake with timers, Settings, Quit |
| Option-click | Apps using the mic, camera state, apps playing audio, apps keeping the display awake |

## Limits

- macOS doesn't say which app uses the camera. In "Selected apps" mode the camera only counts while a selected app is running.
- Command-line tools are attributed to the terminal app that launched them.
- A device-management profile that forces a screen lock may override the assertion.

## Check detection from a terminal

```sh
"build/Stay Awake.app/Contents/MacOS/StayAwake" --probe
```

## Tests

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test
```
