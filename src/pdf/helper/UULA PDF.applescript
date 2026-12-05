-- UULA PDF - the Mac helper of the PDF tool (UULA Toolkit).
-- Opened by the tool with a link  uulapdf://export?file=<path>&ppi=<n>  (or drop a .pptx on the app).
-- The work itself is in core.js (JavaScript): the newest copy is downloaded from the Toolkit site at every export.
-- This file stays ASCII: every text shown to the user comes from core.js ("msg").
property siteCore : "https://zaheralkablawi.github.io/uula-toolkit/pdf/helper/core.js"

on run
	set c to my coreFile()
	display dialog (my msg(c, "ready")) buttons {my msg(c, "ok")} default button 1 with title "UULA PDF"
end run

on open theItems
	set c to my coreFile()
	repeat with f in theItems
		set p to POSIX path of f
		if p ends with ".pptx" then
			my exportFile(c, p, 200, "")
		else
			display dialog (my msg(c, "notPptx")) buttons {my msg(c, "ok")} default button 1 with title "UULA PDF" with icon caution
		end if
	end repeat
end open

on open location theURL
	set c to my coreFile()
	set r to paragraphs of (my core(c, {"parse", theURL}))
	set p to item 1 of r
	set ppi to (item 2 of r) as integer
	set pid to ""
	if (count of r) > 2 then set pid to item 3 of r
	if p is "" then
		display dialog (my msg(c, "notSaved")) buttons {my msg(c, "ok")} default button 1 with title "UULA PDF" with icon caution
	else if p starts with "http" then
		display dialog (my msg(c, "cloud")) buttons {my msg(c, "ok")} default button 1 with title "UULA PDF" with icon caution
	else
		my exportFile(c, p, ppi, pid)
	end if
end open location

-- ---------- the export ----------
on exportFile(c, p, ppi, pid)
	set stamp to do shell script "date +%Y%m%d%H%M%S"
	set w to (POSIX path of (path to home folder)) & "Library/Containers/com.microsoft.Powerpoint/Data/Library/Caches/UULA-PDF/" & stamp & "/"
	set nm to "UULA-PDF-" & stamp
	set conv to w & nm & ".pptx"
	set pdf to w & nm & ".pdf"
	set sup to (POSIX path of (path to application support folder from user domain)) & "UULA PDF/"
	set prog to sup & "progress.json"
	-- the progress the PDF tool shows (a tiny local server, only during the export)
	try
		my setProg(c, prog, pid, 1, "", "")
		set srv to POSIX path of (path to resource "srv.sh")
		do shell script "pkill -f 'Resources/srv.sh' ; pkill -f 'nc -l 127.0.0.1 47615' ; touch " & quoted form of (sup & "serve.on") & " ; /bin/sh " & quoted form of srv & " >/dev/null 2>&1 &"
	end try
	try
		-- 1) the open presentation is saved first (the export reads the file on disk)
		my saveIfOpen(p)
		my setProg(c, prog, pid, 2, "", "")
		-- 2) a copy: Hindi digits, smaller pictures
		do shell script "mkdir -p " & quoted form of (w & "x") & " && /usr/bin/unzip -q -o " & quoted form of p & " -d " & quoted form of (w & "x")
		set info to my core(c, {"prepare", w & "x", ppi as text, prog, pid})
		do shell script "cd " & quoted form of (w & "x") & " && /usr/bin/zip -q -X " & quoted form of conv & " '[Content_Types].xml' && /usr/bin/zip -q -X -r " & quoted form of conv & " . -x '[Content_Types].xml'"
		-- 3) PowerPoint makes the PDF from the copy
		my setProg(c, prog, pid, 4, "", "")
		my pptToPdf(conv, nm & ".pptx", pdf)
		my setProg(c, prog, pid, 5, "", "")
		-- 4) the links, then the PDF goes next to the .pptx
		set r to paragraphs of (my core(c, {"finish", pdf, info, p}))
		set dest to item 1 of r
		set AppleScript's text item delimiters to return
		set m to (items 2 thru -1 of r) as text
		set AppleScript's text item delimiters to ""
		do shell script "rm -rf " & quoted form of w
		set sz to do shell script "stat -f%z " & quoted form of dest
		my setProg(c, prog, pid, 6, sz, (do shell script "basename " & quoted form of dest))
		my stopServer(sup)
		set bOpen to my msg(c, "open")
		set bShow to my msg(c, "show")
		set b to button returned of (display dialog m buttons {bShow, bOpen, my msg(c, "ok")} default button 3 with title "UULA PDF")
		if b is bOpen then do shell script "open " & quoted form of dest
		if b is bShow then do shell script "open -R " & quoted form of dest
	on error e number n
		set AppleScript's text item delimiters to ""
		try
			tell application "Microsoft PowerPoint" to close presentation (nm & ".pptx") saving no
		end try
		try
			do shell script "rm -rf " & quoted form of w
		end try
		try
			my setProg(c, prog, pid, -1, e, "")
			my stopServer(sup)
		end try
		if n is not -128 then display dialog (my msg(c, "failed")) & return & e buttons {my msg(c, "ok")} default button 1 with title "UULA PDF" with icon caution
	end try
end exportFile

on setProg(c, prog, pid, stepN, a, b)
	try
		my core(c, {"progress", prog, pid, stepN as text, a as text, b as text})
	end try
end setProg

-- the server answers a few more seconds (so the tool sees the end), then stops
on stopServer(sup)
	do shell script "rm -f " & quoted form of (sup & "serve.on") & " ; (sleep 6; pkill -f 'nc -l 127.0.0.1 47615') >/dev/null 2>&1 &"
end stopServer

on saveIfOpen(p)
	if application "Microsoft PowerPoint" is not running then return
	set hfs to (POSIX file p) as text
	set fname to do shell script "basename " & quoted form of p
	tell application "Microsoft PowerPoint"
		repeat with pr in presentations
			try
				set fn to full name of pr
				if fn is p or fn is hfs or (fn ends with fname and name of pr is fname) then save pr
			end try
		end repeat
	end tell
end saveIfOpen

on pptToPdf(conv, nm, pdf)
	set cf to POSIX file conv
	set pf to POSIX file pdf
	with timeout of 900 seconds
		tell application "Microsoft PowerPoint" to open cf
		set pr to missing value
		repeat 240 times
			try
				tell application "Microsoft PowerPoint" to set pr to presentation nm
				exit repeat
			end try
			delay 0.5
		end repeat
		if pr is missing value then error "PowerPoint: open"
		tell application "Microsoft PowerPoint"
			try
				save pr in pf as save as PDF
			on error
				save pr in (pf as text) as save as PDF
			end try
		end tell
		-- the file is complete when its size stops changing
		set prevS to -1
		repeat 600 times
			set s to (do shell script "stat -f%z " & quoted form of pdf & " 2>/dev/null || echo 0") as integer
			if s > 0 and s = prevS then exit repeat
			set prevS to s
			delay 0.5
		end repeat
		tell application "Microsoft PowerPoint" to close pr saving no
	end timeout
	do shell script "test -s " & quoted form of pdf
end pptToPdf

-- ---------- core.js ----------
on coreFile()
	set sup to (POSIX path of (path to application support folder from user domain)) & "UULA PDF/"
	set cached to sup & "core.js"
	try
		do shell script "mkdir -p " & quoted form of sup & " && /usr/bin/curl -fsSL --max-time 6 " & quoted form of (siteCore & "?t=" & (do shell script "date +%s")) & " -o " & quoted form of (cached & ".new") & " && grep -q UULA_PDF_CORE " & quoted form of (cached & ".new") & " && mv -f " & quoted form of (cached & ".new") & " " & quoted form of cached
	end try
	try
		do shell script "test -s " & quoted form of cached
		return cached
	end try
	return POSIX path of (path to resource "core.js")
end coreFile

on core(c, args)
	return run script ((POSIX file c) as alias) in "JavaScript" with parameters args
end core

on msg(c, k)
	return my core(c, {"msg", k})
end msg
