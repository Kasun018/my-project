@echo off
setlocal enabledelayedexpansion

if "%~1"=="" (
  echo Usage: install_windows.bat ^<CHROME_EXTENSION_ID^>
  echo Find your extension ID at chrome://extensions ^(enable Developer mode^).
  exit /b 1
)

set "EXT_ID=%~1"
set "SCRIPT_DIR=%~dp0"
set "WRAPPER=%SCRIPT_DIR%pulseremind_host.bat"
set "MANIFEST=%SCRIPT_DIR%com.pulseremind.host.json"

(
  echo @echo off
  echo python "%SCRIPT_DIR%pulseremind_host.py"
) > "%WRAPPER%"

set "ESC_WRAPPER=%WRAPPER:\=\\%"

(
  echo {
  echo   "name": "com.pulseremind.host",
  echo   "description": "PulseRemind optional OS app detector and launcher",
  echo   "path": "%ESC_WRAPPER%",
  echo   "type": "stdio",
  echo   "allowed_origins": [
  echo     "chrome-extension://%EXT_ID%/"
  echo   ]
  echo }
) > "%MANIFEST%"

reg add "HKCU\Software\Google\Chrome\NativeMessagingHosts\com.pulseremind.host" /ve /t REG_SZ /d "%MANIFEST%" /f >nul
reg add "HKCU\Software\Microsoft\Edge\NativeMessagingHosts\com.pulseremind.host" /ve /t REG_SZ /d "%MANIFEST%" /f >nul
reg add "HKCU\Software\BraveSoftware\Brave-Browser\NativeMessagingHosts\com.pulseremind.host" /ve /t REG_SZ /d "%MANIFEST%" /f >nul

echo.
echo Installed PulseRemind App Helper for Chrome, Edge, and Brave!
echo Open PulseRemind Settings and click "Check App Helper".
