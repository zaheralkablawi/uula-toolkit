@echo off
reg delete "HKCU\Software\Classes\uulapdf" /f >nul 2>&1
del "%APPDATA%\Microsoft\Windows\SendTo\UULA PDF.lnk" >nul 2>&1
del "%USERPROFILE%\Desktop\UULA PDF.lnk" >nul 2>&1
del "%APPDATA%\Microsoft\Windows\Start Menu\Programs\UULA PDF.lnk" >nul 2>&1
rmdir /S /Q "%LOCALAPPDATA%\UULA PDF" 2>nul
echo UULA PDF was removed.
pause
