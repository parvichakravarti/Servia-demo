# Servia Windows desktop launcher

Builds `Servia.exe`: a native Windows desktop window (WinForms + Microsoft Edge
WebView2) that hosts the compiled Flutter web app and serves its assets from a
private `127.0.0.1` HTTP server embedded in the exe.

This exists because a native `flutter build windows` requires Visual Studio's
"Desktop development with C++" workload, which is not installed on the build
machine. The launcher only needs Windows' built-in .NET Framework 4.x compiler
(`csc.exe`) and the pre-installed WebView2 Runtime (included with Windows 11).

## Build

```powershell
cd C:\Users\admin\Servia-work
powershell -NoProfile -ExecutionPolicy Bypass -File desktop\windows_webview\build.ps1
```

Options:

- `-SkipWebBuild` — reuse the existing `frontend\build\web` output instead of
  running `flutter build web --release` again.

Outputs:

- `dist\Servia-win64\` — runnable folder (`Servia.exe`, `web\`, WebView2 DLLs, icon)
- `dist\Servia-win64.zip` — distributable package

## Run / distribute

Extract the zip (or copy the `Servia-win64` folder) and double-click
`Servia.exe`. Keep `Servia.exe`, the DLLs and the `web` folder together.

- App data (local SQLite database) is stored in the WebView2 profile at
  `%LOCALAPPDATA%\Servia\WebView2`, so bookings/users persist between launches.
- Window size/position is remembered in `%LOCALAPPDATA%\Servia\window.txt`.
- Shortcuts: `F5` reload, `F11` toggle fullscreen.
- Requires 64-bit Windows 10/11 with the Microsoft Edge WebView2 Runtime
  (pre-installed on Windows 11; install from
  <https://developer.microsoft.com/microsoft-edge/webview2/> if missing).
- The exe is unsigned, so Windows SmartScreen may show a warning on other
  machines ("More info" -> "Run anyway").
- Only one instance can run at a time.

## Files

- `Program.cs` — WinForms shell, WebView2 host and local static-file server.
- `app.manifest` — DPI awareness (PerMonitorV2) and Windows 10/11 compatibility.
- `build.ps1` — fetches the WebView2 SDK from nuget.org, generates `servia.ico`
  from the brand logo, compiles with `csc.exe` and zips the result.
- `servia.ico` — generated multi-resolution icon.

## Native Flutter Windows build (optional)

If you later install Visual Studio Build Tools with the "Desktop development
with C++" workload, you can build a native runner instead:

```powershell
cd frontend
flutter build windows --release
# output: build\windows\x64\runner\Release\servia.exe
```

Note that the local database layer currently selects the web SQLite factory
only on web (`kIsWeb`); a native Windows build would also need
`sqflite_common_ffi` initialisation in `lib/main.dart` before it can use the
desktop database.
