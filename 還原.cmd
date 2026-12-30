@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
set "DAYI_APPDATA=%APPDATA%"
set "DAYI_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "DAYI_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%~dp0setup.ps1" goto missing
"%DAYI_PS%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0setup.ps1" -Restore -OriginalAppData "%DAYI_APPDATA%" %*
set "DAYI_RESULT=%ERRORLEVEL%"
if "%DAYI_RESULT%"=="0" exit /b 0
if "%DAYI_RESULT%"=="1" exit /b 1
echo 安裝程式無法正常執行，請確認已完整解壓縮，或重新下載完整的設定檔。
pause
exit /b %DAYI_RESULT%

:missing
echo 找不到安裝所需的檔案。請先將整個壓縮檔解壓縮，再點兩下「還原.cmd」。
pause
exit /b 1
