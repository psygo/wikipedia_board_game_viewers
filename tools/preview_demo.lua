-- Previews src/go/wiki/Goban_viewer_demo.wikitext on a real wiki without saving anything: a parse request with
-- TemplateSandbox's preview parameters runs the page as if Module:GobanViewer held the text sent along,
-- so the modules run on the wiki's own Scribunto and parser. A preview stands in for one page only, so
-- Module:SGF is inlined into Module:GobanViewer. The boards keep their {{Goban viewer}} calls: the saved
-- template's #invoke reaches the text sent along, and the size counts the template as an article
-- would (twice the module's output: MediaWiki counts each level of nesting). The stylesheet is not sent (sh tools/check_css.sh checks it): the preview uses the
-- saved Module:GobanViewer/styles.css, or reports that its page has no content if there is none.
--
-- Prints the limit report and every error in the page, and writes sandbox/preview/page.html: the
-- parser's HTML with the demo's stylesheet and collapsible shim, to open in a browser.
-- Run from the project root:  luajit tools/preview_demo.lua [api url, default en.wikipedia]
local API = arg[ 1 ] or 'https://en.wikipedia.org/w/api.php'
assert( API:match( '^https://[%w%.%-]+/w/api%.php$' ), 'not a wiki API url: ' .. API )
local DIR = 'sandbox/preview' -- ignored by git

local wiki = require 'tools.wikiapi'
local read, write = wiki.read, wiki.write

os.execute( 'mkdir -p ' .. DIR )

-- Module:GobanViewer with Module:SGF inside it
local module, n = read( 'src/go/lua/Module_GobanViewer.lua' ):gsub( "local SGF = require%( 'Module:SGF' %)", function()
	return 'local SGF = ( function ()\n' .. read( 'src/go/lua/Module_SGF.lua' ) .. '\nend )()'
end )
assert( n == 1, 'require of Module:SGF not found' )
write( DIR .. '/module.lua', module )
write( DIR .. '/page.wikitext', read( 'src/go/wiki/Goban_viewer_demo.wikitext' ) )

local res, raw = wiki.post( API, {
	'action=parse', 'format=json', 'formatversion=2', 'title=Goban viewer demo', 'contentmodel=wikitext',
	'prop=text|limitreportdata', 'text@' .. DIR .. '/page.wikitext',
	'templatesandboxtitle=Module:GobanViewer', 'templatesandboxcontentmodel=Scribunto',
	'templatesandboxtext@' .. DIR .. '/module.lua',
}, { out = DIR .. '/answer.json', agent = 'wikipedia_board_game_viewers-preview/1.0' } )
if not res or not res.parse then
	print( 'no page in the answer: ' .. tostring( raw ):sub( 1, 400 ) )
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
	'<link rel="stylesheet" href="../../site/assets/vector-stub.css">',
	'<link rel="stylesheet" href="../../site/go/goban.css">',
	'</head><body><div class="page"><h1>Goban viewer demo</h1>', html, '</div>',
	'<script src="../../site/assets/collapsible-shim.js"></script></body></html>\n',
} ) )
print( 'wrote ' .. DIR .. '/page.html' )
os.exit( ( boards == 5 and errors == 0 ) and 0 or 1 )
