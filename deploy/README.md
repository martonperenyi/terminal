# Windows Terminal — "Confirm close tab" patched build (deployable)

A side-by-side **Windows Terminal (Dev)** build that shows a
**"Do you want to close this tab?"** confirmation (Cancel = default) when you
close a tab via the **✕ button** or a **middle-click** — the two easy accidental
gestures. Intentional closes (`Ctrl+Shift+W`, right-click → *Close tab* /
*Close tabs to the right*) still close immediately.

The source change lives on the `feature/confirm-close-tab` branch of this repo.
This `deploy/` folder is the prebuilt, ready-to-install artifact.

## What's in here

| Item | Purpose |
|------|---------|
| `payload/` | The unsigned loose-layout AppX package (the actual build). **Install runs it in place — don't move/delete after install.** |
| `dependencies/` | Framework packages the app needs: `Microsoft.VCLibs.x64.14.00.Desktop.appx` and `Microsoft.UI.Xaml.2.8.appx`. |
| `Install.ps1` | Enables Developer Mode, installs deps, registers the package, and sets it as your default terminal + adds the context-menu entry. |
| `Uninstall.ps1` | Removes the package and reverts everything Install did. |

> Note: this is an **x64**, unsigned developer build (signing is off; it registers
> as a loose layout under Developer Mode). It targets Windows 10 19041+ / Windows 11.

## Install (on a new machine)

1. Copy the whole `deploy/` folder somewhere permanent (e.g. `C:\Tools\WTConfirmClose\`).
   The package is registered *in place*, so this is where it will run from.
2. Open **Windows PowerShell as Administrator**.
3. Run:
   ```powershell
   cd C:\Tools\WTConfirmClose
   powershell -ExecutionPolicy Bypass -File .\Install.ps1
   ```
   The script will self-elevate if needed. Options:
   - `-SkipDefaultTerminal` — leave the Windows "Default Terminal Application" alone.
   - `-SkipContextMenu` — don't add the "Open in Terminal" right-click entry.
   - `-WithClaudeFlow` — also add a "Claude Flow" right-click entry (needs `claude-flow.cmd` on PATH).

4. Launch it: run **`wtd`**, or Start menu → **Windows Terminal (Dev)**.

**Test:** click a tab's **✕** → you should get the confirmation dialog.

## What Install.ps1 changes

- **Developer Mode**: `HKLM\...\AppModelUnlock\AllowDevelopmentWithoutDevLicense = 1`
  (required to register an unsigned package).
- **Default Terminal Application** → the patched build, via
  `HKCU\Console\%%Startup`:
  - `DelegationConsole  = {1F9F2BF5-5BC3-4F17-B0E6-912413F1F451}`
  - `DelegationTerminal = {051F34EE-C1FD-4B19-AF75-9BA54648434C}`
  This makes consoles launched on demand (cmd/powershell, Win+X → Terminal,
  "Open in Terminal") use the patched build. It does **not** affect the Start-menu
  "Terminal" tile / `wt`, which launch the store package directly.
- **Context menu**: adds `Open in Terminal` (→ `wtd.exe`) under
  `HKCU\...\Directory\shell` and `...\Directory\Background\shell`, and blocks the
  store build's duplicate shell extension (CLSID `{52065414-…}`).

## Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File .\Uninstall.ps1
```
Reverts the default-terminal setting and context menu, and unregisters the package.
(Framework deps and Developer Mode are left in place — harmless.)

## Rebuilding from source (optional)

The build is produced from tag `v1.24.11321.0` with **VS 2022 / MSVC 14.44**.
The key gotcha: pin vcpkg to 14.44 (`VCPKG_VISUAL_STUDIO_PATH`,
`VCPKG_PLATFORM_TOOLSET_VERSION=14.44.35207`) so native deps don't link against a
newer MSVC and leave `__std_find_first_not_of_trivial_pos_1` unresolved.
After building, re-stage `payload/` from
`src/cascadia/CascadiaPackage/bin/x64/Release` (exclude `*.pdb` and `*.appxrecipe`).
