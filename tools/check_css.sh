#!/bin/sh
# Checks a stylesheet (default src/go/css/goban.css) against the TemplateStyles sanitizer of en.wikipedia, without saving
# anything: a parse request with TemplateSandbox's preview parameters renders a <templatestyles> tag
# as if the stylesheet were saved, and the result carries every error the sanitizer found.
# (The plain parse with contentmodel=sanitized-css reports only the last error of each kind.)
# Run from the project root:  sh tools/check_css.sh [file]
set -eu
css="${1:-src/go/css/goban.css}"
out=$(curl -sS -m 60 -A "wikipedia_board_game_viewers-css-check/1.0" "https://en.wikipedia.org/w/api.php" \
	--data-urlencode "action=parse" --data-urlencode "format=json" --data-urlencode "formatversion=2" \
	--data-urlencode "title=Sandbox" --data-urlencode "contentmodel=wikitext" --data-urlencode "prop=text" \
	--data-urlencode 'text=<templatestyles src="Module:GobanViewerCheck/styles.css" />' \
	--data-urlencode "templatesandboxtitle=Module:GobanViewerCheck/styles.css" \
	--data-urlencode "templatesandboxcontentmodel=sanitized-css" \
	--data-urlencode "templatesandboxtext@$css")
printf '%s' "$out" | luajit -e '
	local s = io.read( "*a" )
	if not s:find( "<style", 1, true ) then print( "no stylesheet in the answer:\n" .. s:sub( 1, 400 ) ); os.exit( 2 ) end
	local n = 0
	for msg in s:gmatch( "(%u[%a ]-unsupported [^.]-%.)" ) do
		n = n + 1
		print( ( msg:gsub( "\226\167\188", "<" ):gsub( "\226\167\189", ">" ):gsub( "\226\128\144", "-" ) ) )
	end
	print( n == 0 and "ok: the sanitizer kept every rule" or ( n .. " error(s)" ) )
	os.exit( n == 0 and 0 or 1 )'
