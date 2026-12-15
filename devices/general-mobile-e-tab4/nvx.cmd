@echo off
rem nvx.cmd - E-Tab 4 nvx1 Windows launcher; delegates everything to nvx.ps1.
setlocal
chcp 65001 >nul
rem Started from a PowerShell 7 window, PSModulePath holds PS7's module folders; Windows PowerShell 5.1
rem then cannot find Get-FileHash and similar. Restore the value Windows itself stores (user + machine).
set "NVX_MP_M="
set "NVX_MP_U="
for /f "tokens=2,*" %%A in ('reg query "HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment" /v PSModulePath 2^>nul ^| find /i "REG_"') do set "NVX_MP_M=%%B"
for /f "tokens=2,*" %%A in ('reg query "HKCU\Environment" /v PSModulePath 2^>nul ^| find /i "REG_"') do set "NVX_MP_U=%%B"
if defined NVX_MP_M call set "NVX_MP_M=%NVX_MP_M%"
if defined NVX_MP_U call set "NVX_MP_U=%NVX_MP_U%"
set "NVX_MP=%NVX_MP_M%"
if defined NVX_MP_U if defined NVX_MP_M set "NVX_MP=%NVX_MP_U%;%NVX_MP_M%"
if defined NVX_MP_U if not defined NVX_MP_M set "NVX_MP=%NVX_MP_U%"
rem Nothing readable: leave it empty, Windows PowerShell 5.1 then builds its own default.
set "PSModulePath=%NVX_MP%"
set "NVX_MP=" & set "NVX_MP_M=" & set "NVX_MP_U="
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0nvx.ps1" %*
exit /b %errorlevel%
