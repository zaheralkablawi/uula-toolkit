@echo off
reg delete "HKCU\Software\Microsoft\Office\16.0\WEF\Developer" /v "UULA Toolkit" /f >nul 2>&1
reg delete "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" /v "UULA Toolkit Update" /f >nul 2>&1
schtasks /Delete /F /TN "UULA Toolkit Update" >nul 2>&1
rmdir /S /Q "%LOCALAPPDATA%\UULA Toolkit" 2>nul
echo UULA Toolkit was removed. Restart PowerPoint and Word.
pause
