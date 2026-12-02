-- Previews drafts/Goban_viewer_demo.wikitext on a real wiki without saving anything: a parse request with
-- TemplateSandbox's preview parameters runs the page as if Module:GobanViewer held the text sent along,
-- so the modules run on the wiki's own Scribunto and parser. A preview stands in for one page only, so
-- Module:SGF is inlined into Module:GobanViewer, and the boards call the module with #invoke instead
-- of the template. The stylesheet is not sent (sh tools/check_css.sh checks it): the preview uses the
-- saved Module:GobanViewer/styles.css, or reports that its page has no content if there is none.
--
-- Prints the limit report and every error in the page, and writes sandbox/preview/page.html: the
-- parser's HTML with the prototype's stylesheet and collapsible shim, to open in a browser.
-- Run from the project root:  luajit tools/preview_demo.lua [api url, default en.wikipedia]
local API = arg[ 1 ] or 'https://en.wikipedia.org/w/api.php'
assert( API:match( '^https://[%w%.%-]+/w/api%.php$' ), 'not a wiki API url: ' .. API )
local DIR = 'sandbox/preview' -- ignored by git

local function read( path )
	local f = assert( io.open( path, 'rb' ) ); local s = f:read( '*a' ); f:close(); return s
end
local function write( path, s )
	local f = assert( io.open( path, 'wb' ) ); f:write( s ); f:close()
end

-- a small JSON reader, enough for the API's answer
local function utf8( cp )
	local floor = math.floor
	if cp < 0x80 then return string.char( cp ) end
	if cp < 0x800 then return string.char( 0xC0 + floor( cp / 64 ), 0x80 + cp % 64 ) end
	if cp < 0x10000 then return string.char( 0xE0 + floor( cp / 4096 ), 0x80 + floor( cp / 64 ) % 64, 0x80 + cp % 64 ) end
	return string.char( 0xF0 + floor( cp / 262144 ), 0x80 + floor( cp / 4096 ) % 64, 0x80 + floor( cp / 64 ) % 64, 0x80 + cp % 64 )
end
local ESC = { b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }
local function decodeJSON( s )
	local pos = 1
	local function ws() pos = s:find( '[^ \t\r\n]', pos ) or #s + 1 end
	local function str()
		local out, i = {}, pos + 1
		while true do
			local j = assert( s:find( '["\\]', i ), 'unterminated string' )
			out[ #out + 1 ] = s:sub( i, j - 1 )
			if s:sub( j, j ) == '"' then pos = j + 1; return table.concat( out ) end
			local c = s:sub( j + 1, j + 1 )
			if c == 'u' then
				local cp = tonumber( s:sub( j + 2, j + 5 ), 16 ); i = j + 6
				if cp >= 0xD800 and cp < 0xDC00 and s:sub( i, i + 1 ) == '\\u' then
					cp = 0x10000 + ( cp - 0xD800 ) * 0x400 + ( tonumber( s:sub( i + 2, i + 5 ), 16 ) - 0xDC00 ); i = i + 6
				end
				out[ #out + 1 ] = utf8( cp )
			else
				out[ #out + 1 ] = ESC[ c ] or c; i = j + 2
			end
		end
	end
	local value
	function value()
		ws()
		local c = s:sub( pos, pos )
		if c == '"' then return str() end
		if c == '{' or c == '[' then
			local t, close = {}, c == '{' and '}' or ']'
			pos = pos + 1; ws()
			if s:sub( pos, pos ) == close then pos = pos + 1; return t end
			repeat
				if close == '}' then
					ws(); local k = str(); ws(); pos = pos + 1 -- the colon
					t[ k ] = value()
				else
					t[ #t + 1 ] = value()
				end
				ws(); c = s:sub( pos, pos ); pos = pos + 1
			until c == close
			return t
		end
		local lit = assert( s:match( '^[%w%.%+%-]+', pos ), 'bad JSON at ' .. pos )
		pos = pos + #lit
		if lit == 'true' then return true elseif lit == 'false' then return false elseif lit == 'null' then return nil end
		return tonumber( lit )
	end
	return value()
end

os.execute( 'mkdir -p ' .. DIR )

-- Module:GobanViewer with Module:SGF inside it
local module, n = read( 'lua/Module_GobanViewer.lua' ):gsub( "local SGF = require%( 'Module:SGF' %)", function()
	return 'local SGF = ( function ()\n' .. read( 'lua/Module_SGF.lua' ) .. '\nend )()'
end )
assert( n == 1, 'require of Module:SGF not found' )
write( DIR .. '/module.lua', module )
local page = read( 'drafts/Goban_viewer_demo.wikitext' ):gsub( '{{Goban viewer\n', '{{#invoke:GobanViewer|main\n' )
write( DIR .. '/page.wikitext', page )

local answer = DIR .. '/answer.json'
local ok = os.execute( "curl -sS -m 120 -A 'wikipedia_goban-preview/1.0' -o " .. answer .. " '" .. API .. "'" ..
	" --data-urlencode action=parse --data-urlencode format=json --data-urlencode formatversion=2" ..
	" --data-urlencode 'title=Goban viewer demo' --data-urlencode contentmodel=wikitext" ..
	" --data-urlencode 'prop=text|limitreportdata'" ..
	" --data-urlencode text@" .. DIR .. "/page.wikitext" ..
	" --data-urlencode templatesandboxtitle=Module:GobanViewer" ..
	" --data-urlencode templatesandboxcontentmodel=Scribunto" ..
	" --data-urlencode templatesandboxtext@" .. DIR .. "/module.lua" )
assert( ok == 0 or ok == true, 'curl failed' )

local res = decodeJSON( read( answer ) )
if not res or not res.parse then
	print( 'no page in the answer: ' .. read( answer ):sub( 1, 400 ) )
	os.exit( 2 )
end
local html = res.parse.text

print( 'limit report:' )
for _, row in ipairs( res.parse.limitreportdata or {} ) do
	if not row.name:find( '^cachereport' ) and row.name ~= 'limitreport-timingprofile' then
		print( string.format( '  %-38s %s', row.name, tostring( row[ '0' ] ) .. ( row[ '1' ] and ( ' of ' .. tostring( row[ '1' ] ) ) or '' ) ) )
	end
end

local boards = select( 2, html:gsub( 'class="gbv[ "]', '' ) )
print( 'boards: ' .. boards )
local errors = 0
local nostyles = 0
for e in html:gmatch( '<strong class="error">(.-)</strong>' ) do
	e = e:gsub( '<[^>]+>', '' )
	if e:find( 'styles.css has no content', 1, true ) then
		nostyles = nostyles + 1 -- expected: the stylesheet is not sent
	else
		errors = errors + 1
		print( 'error: ' .. e )
	end
end
if nostyles > 0 then print( 'stylesheet page missing (expected before it is saved): ' .. nostyles .. ' times' ) end
for e in html:gmatch( 'class="scribunto%-error[^"]*">(.-)</span>' ) do
	errors = errors + 1
	print( 'script error: ' .. e:gsub( '<[^>]+>', '' ) )
end

write( DIR .. '/page.html', table.concat( {
	'<!doctype html><html lang="en" class="client-js"><head><meta charset="utf-8">',
	'<title>Goban viewer demo, as the wiki parsed it</title>',
	'<link rel="stylesheet" href="../../prototype/vector-stub.css">',
	'<link rel="stylesheet" href="../../prototype/goban.css">',
	'</head><body><div class="page"><h1>Goban viewer demo</h1>', html, '</div>',
	'<script src="../../prototype/collapsible-shim.js"></script></body></html>\n',
} ) )
print( 'wrote ' .. DIR .. '/page.html' )
os.exit( ( boards == 5 and errors == 0 ) and 0 or 1 )
