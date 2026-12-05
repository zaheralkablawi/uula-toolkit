' UULA PDF - starts the helper without a console window. Called for uulapdf:// links: launch.vbs "<link>"
Dim sh, fso, d, a
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
d = fso.GetParentFolderName(WScript.ScriptFullName)
a = ""
If WScript.Arguments.Count > 0 Then a = WScript.Arguments(0)
sh.Run "powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & d & "\uula-pdf.ps1"" """ & a & """", 0, False
