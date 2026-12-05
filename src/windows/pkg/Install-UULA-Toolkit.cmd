@echo off
rem UULA Toolkit - install without the exe (if Windows blocks it). Also installs the auto-update.
set "D=%LOCALAPPDATA%\UULA Toolkit"
mkdir "%D%" 2>nul
copy /Y "%~dp0UULA-Toolkit.xml" "%D%\UULA-Toolkit.xml" >nul
copy /Y "%~dp0update.ps1" "%D%\update.ps1" >nul
reg add "HKCU\Software\Microsoft\Office\16.0\WEF\Developer" /v "UULA Toolkit" /t REG_SZ /d "%D%\UULA-Toolkit.xml" /f >nul
set "U=powershell -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File \"%D%\update.ps1\""
reg add "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "UULA Toolkit Update" /t REG_SZ /d "%U%" /f >nul
schtasks /Create /F /TN "UULA Toolkit Update" /TR "%U%" /SC HOURLY /MO 6 >nul 2>&1
echo.
echo UULA Toolkit is installed. Close PowerPoint and Word and open them again.
echo.
pause
