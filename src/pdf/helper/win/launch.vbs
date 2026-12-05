' UULA PDF - starts the helper without a console window. Called for uulapdf:// links (launch.vbs "<link>") and files (several are joined with |: they open the window)
Dim sh, fso, d, a
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
d = fso.GetParentFolderName(WScript.ScriptFullName)
a = ""
Dim i
For i = 0 To WScript.Arguments.Count - 1
  If i > 0 Then a = a & "|"
  a = a & WScript.Arguments(i)
Next
sh.Run "powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & d & "\uula-pdf.ps1"" """ & a & """", 0, False
