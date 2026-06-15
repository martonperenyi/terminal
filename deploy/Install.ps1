<#
.SYNOPSIS
    Installs the patched "Windows Terminal (Dev)" build (with the confirm-close-tab
    dialog) on this machine, side-by-side with any existing Windows Terminal.

.DESCRIPTION
    1. Enables Developer Mode (required to register an unsigned loose-layout package).
    2. Installs framework dependencies (VCLibs + WinUI 2.8) from .\dependencies.
    3. Registers the loose-layout package from .\payload (runs in place - do NOT
       move or delete this folder afterwards).
    4. (default) Sets the patched build as the Windows "Default Terminal Application".
    5. (default) Adds an "Open in Terminal" right-click context-menu entry that opens
       the patched build, and suppresses the store build's duplicate entry.

    Run from an ELEVATED Windows PowerShell prompt:
        powershell -ExecutionPolicy Bypass -File .\Install.ps1

.PARAMETER SkipDefaultTerminal
    Don't change the Windows "Default Terminal Application" setting.

.PARAMETER SkipContextMenu
    Don't add the "Open in Terminal" context-menu entries.

.PARAMETER WithClaudeFlow
    Also add a "Claude Flow" context-menu entry (requires claude-flow.cmd on PATH).
#>
[CmdletBinding()]
param(
    [switch]$SkipDefaultTerminal,
    [switch]$SkipContextMenu,
    [switch]$WithClaudeFlow
)
$ErrorActionPreference = 'Stop'

# --- Run under Windows PowerShell (Appx cmdlets); re-launch if in PS 7+ ---
if ($PSVersionTable.PSEdition -eq 'Core') {
    Write-Host "Re-launching under Windows PowerShell for Appx support..."
    $argList = @('-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    if ($SkipDefaultTerminal) { $argList += '-SkipDefaultTerminal' }
    if ($SkipContextMenu)     { $argList += '-SkipContextMenu' }
    if ($WithClaudeFlow)      { $argList += '-WithClaudeFlow' }
    Start-Process powershell.exe -Verb RunAs -ArgumentList $argList
    return
}

# --- Require admin ---
$isAdmin = ([Security.Principal.WindowsPrincipal] `
    [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "Elevation required - re-launching as administrator..."
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        '-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    return
}

$root    = $PSScriptRoot
$payload  = Join-Path $root 'payload'
$deps     = Join-Path $root 'dependencies'
$manifest = Join-Path $payload 'AppxManifest.xml'
$devExe   = Join-Path $payload 'WindowsTerminal.exe'

if (-not (Test-Path $manifest)) { throw "AppxManifest.xml not found in $payload" }

Write-Host "== 1/5 Enabling Developer Mode ==" -ForegroundColor Cyan
$devKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
New-Item -Path $devKey -Force | Out-Null
Set-ItemProperty -Path $devKey -Name AllowDevelopmentWithoutDevLicense -Type DWord -Value 1

Write-Host "== 2/5 Installing framework dependencies ==" -ForegroundColor Cyan
Get-ChildItem $deps -Filter *.appx | ForEach-Object {
    Write-Host "  Add-AppxPackage $($_.Name)"
    try { Add-AppxPackage -Path $_.FullName } catch {
        Write-Warning "  $($_.Name): $($_.Exception.Message) (may already be present)"
    }
}

Write-Host "== 3/5 Registering patched Windows Terminal (Dev) ==" -ForegroundColor Cyan
Add-AppxPackage -Register $manifest
$pkg = Get-AppxPackage *WindowsTerminalDev*
if (-not $pkg) { throw "Registration failed - package not found." }
Write-Host "  Registered $($pkg.PackageFullName)" -ForegroundColor Green

if (-not $SkipDefaultTerminal) {
    Write-Host "== 4/5 Setting Default Terminal Application ==" -ForegroundColor Cyan
    $k = 'HKCU:\Console\%%Startup'
    New-Item -Path $k -Force | Out-Null
    Set-ItemProperty $k DelegationConsole  '{1F9F2BF5-5BC3-4F17-B0E6-912413F1F451}'
    Set-ItemProperty $k DelegationTerminal '{051F34EE-C1FD-4B19-AF75-9BA54648434C}'
} else { Write-Host "== 4/5 Skipped (Default Terminal) ==" }

if (-not $SkipContextMenu) {
    Write-Host "== 5/5 Adding context-menu entries ==" -ForegroundColor Cyan
    function New-MenuEntry($base,$label,$icon,$cmd) {
        New-Item -Path $base -Force | Out-Null
        Set-ItemProperty $base '(default)' $label
        Set-ItemProperty $base 'Icon' $icon
        New-Item -Path "$base\command" -Force | Out-Null
        Set-ItemProperty "$base\command" '(default)' $cmd
    }
    New-MenuEntry 'HKCU:\Software\Classes\Directory\shell\OpenDevTerminal'            'Open in Terminal' $devExe 'wtd.exe -d "%1"'
    New-MenuEntry 'HKCU:\Software\Classes\Directory\Background\shell\OpenDevTerminal' 'Open in Terminal' $devExe 'wtd.exe -d "%V"'
    if ($WithClaudeFlow) {
        New-MenuEntry 'HKCU:\Software\Classes\Directory\shell\ClaudeFlow'            'Claude Flow' $devExe 'wtd.exe -d "%1" cmd /k claude-flow.cmd'
        New-MenuEntry 'HKCU:\Software\Classes\Directory\Background\shell\ClaudeFlow' 'Claude Flow' $devExe 'wtd.exe -d "%V" cmd /k claude-flow.cmd'
    }
    # Suppress the store build's duplicate "Open in Terminal" shell extension
    $blocked = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked'
    New-Item -Path $blocked -Force | Out-Null
    Set-ItemProperty $blocked '{52065414-e077-47ec-a3ac-1cc5455e1b54}' 'Windows Terminal context menu (blocked; replaced by Dev classic entry)'
    Stop-Process -Name explorer -Force; Start-Process explorer.exe
} else { Write-Host "== 5/5 Skipped (Context Menu) ==" }

Write-Host "`nDone. Launch with 'wtd' or Start menu > Windows Terminal (Dev)." -ForegroundColor Green
Write-Host "Test: click a tab's X - you should get a close-confirmation dialog."
