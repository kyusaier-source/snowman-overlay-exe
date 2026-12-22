# snowman-overlay-exe

Builds the unmodified `snowman.py` from `snowman-overlay-v2` into a standalone Windows executable (`snowman.exe`) using **GitHub Actions** (`windows-latest`), **PyInstaller** (`--onefile --noconsole`), and **pywebview** (native desktop control panel window).

## Download

1. Open the **Actions** tab and select the latest **Build Windows EXE** workflow run.
2. Download the **`snowman-windows-exe`** artifact zip.
3. Extract all files into the **same folder** so `index-v6.html` sits right next to `snowman.exe`.
4. Double-click `snowman.exe`.

> **Note:** On Windows, `pywebview` uses the **Microsoft Edge WebView2 Runtime** (preinstalled on Windows 11 and most Windows 10 systems).
> The original overlay files (`index-v6.html`, `snowman.py`, `snowman_server.ps1`, `snowman.bat`) are untouched.
