-- UULA PDF - the Mac helper of the PDF tool (UULA Toolkit).
-- Opened by the tool with a link  uulapdf://export?file=<path>&ppi=<n>&t=<id>  (or drop a .pptx on the app).
-- All the work is in core.js (JavaScript): the newest copy is downloaded from the Toolkit site at every run,
-- so this small file rarely changes. It stays ASCII.
property siteCore : "https://zaheralkablawi.github.io/uula-toolkit/pdf/helper/core.js"

on run
	my go({"ready"})
end run

on open theItems
	set L to ""
	repeat with f in theItems
		set L to L & (POSIX path of f) & linefeed
	end repeat
	my go({"add", L})
end open

on open location theURL
	my go({"export", theURL})
end open location

on go(args)
	try
		set c to my coreFile()
		run script ((POSIX file c) as alias) in "JavaScript" with parameters args
	on error e number n
		if n is not -128 then display dialog ("UULA PDF" & return & e & " (" & n & ")") buttons {"OK"} default button 1 with title "UULA PDF" with icon caution
	end try
end go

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
