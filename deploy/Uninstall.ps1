<#
.SYNOPSIS
    Removes the patched "Windows Terminal (Dev)" build and reverts all setup
    performed by Install.ps1.

    Run from an ELEVATED Windows PowerShell prompt:
        powershell -ExecutionPolicy Bypass -File .\Uninstall.ps1
#>
$ErrorActionPreference = 'SilentlyContinue'

if ($PSVersionTable.PSEdition -eq 'Core') {
    Start-Process powershell.exe -Verb RunAs -ArgumentList @(
        '-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    return
}

Write-Host "Removing context-menu entries..."
Remove-Item 'HKCU:\Software\Classes\Directory\shell\OpenDevTerminal'            -Recurse -Force
Remove-Item 'HKCU:\Software\Classes\Directory\Background\shell\OpenDevTerminal' -Recurse -Force
Remove-Item 'HKCU:\Software\Classes\Directory\shell\ClaudeFlow'                 -Recurse -Force
Remove-Item 'HKCU:\Software\Classes\Directory\Background\shell\ClaudeFlow'      -Recurse -Force
Remove-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked' '{52065414-e077-47ec-a3ac-1cc5455e1b54}'

Write-Host "Reverting Default Terminal Application to 'Let Windows decide'..."
$k = 'HKCU:\Console\%%Startup'
Set-ItemProperty $k DelegationConsole  '{00000000-0000-0000-0000-000000000000}'
Set-ItemProperty $k DelegationTerminal '{00000000-0000-0000-0000-000000000000}'

Write-Host "Unregistering the package..."
Get-AppxPackage *WindowsTerminalDev* | Remove-AppxPackage

Stop-Process -Name explorer -Force; Start-Process explorer.exe
Write-Host "Done. (Framework deps VCLibs/WinUI and Developer Mode were left in place.)"
