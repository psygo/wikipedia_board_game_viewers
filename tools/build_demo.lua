-- Builds prototype/article.html: tools/article.template.html with each <!--BOARD:name--> replaced by
-- the HTML that Module:GobanViewer really produces (run through luajit and the mw mock), plus the
-- wikitext call that made it; then copies the stylesheet and the key script to lua/ for pasting
-- into the wiki.
-- Also writes drafts/Goban_viewer_demo.wikitext, the same article for a wiki page: the template
-- tools/article.template.wikitext with each <!--BOARD:name--> replaced by the whole call (the record
-- inside <nowiki>), and each <!--CALL:name--> by the call shown with a long record cut short.
-- Run from the project root:  luajit tools/build_demo.lua
-- Started from the sibling project wikipedia_barchart.
package.path = 'lua/test/?.lua;' .. package.path
require( 'mw_mock' )
local p = assert( loadfile( 'lua/Module_GobanViewer.lua' ) )()

local function read( path )
	local f = assert( io.open( path, 'rb' ) ); local s = f:read( '*a' ); f:close(); return s
end
local function write( path, s )
	local f = assert( io.open( path, 'wb' ) ); f:write( s ); f:close()
end
local function sgf( name ) return ( read( 'data/' .. name .. '.sgf' ):gsub( '%s+$', '' ) ) end

-- name -> { parameters in display order, then the parameters }
local boards = {
	kisei = { 'sgf', 'align', {
		sgf = sgf( 'kisei_1983_game7' ),
		align = 'right',
	} },
	tsumego = { 'sgf', 'region', 'width', 'caption', {
		sgf = sgf( 'tsumego' ),
		region = 'K19:T9',
		width = '20em',
		caption = 'The problem: step through the solution with the arrows.',
	} },
	figure = { 'sgf', 'controls', 'numbers', 'move', 'align', 'caption', {
		sgf = sgf( 'honinbo_81_game4' ),
		controls = 'no',
		numbers = 'yes',
		move = '50',
		align = 'center',
		caption = 'Moves 1–50.',
	} },
	marks = { 'sgf', 'controls', 'region', 'coords', 'width', 'caption', {
		sgf = sgf( 'kim_eunji_vs_lee_jihyeon' ),
		controls = 'no',
		region = 'A10:K1',
		coords = 'yes',
		width = '16em',
		caption = 'The lower left corner after move 31, where the record marks two points, A and 1.',
	} },
	nine = { 'sgf', 'width', {
		sgf = sgf( 'example_9x9' ),
		width = '22em',
	} },
}

-- The wikitext that makes the board. Shown: a long SGF is cut. Whole: the SGF goes inside <nowiki>,
-- which keeps a "|", "}}" or "[[" of the record from being read as wikitext.
local function wikitext( spec, whole )
	local args = spec[ #spec ]
	local out = { '{{Goban viewer' }
	for _, k in ipairs( spec ) do
		if type( k ) == 'string' then
			local v = args[ k ]
			if k == 'sgf' and whole then
				assert( not v:find( '</nowiki', 1, true ), 'a record holds </nowiki' )
				v = '<nowiki>' .. v .. '</nowiki>'
			elseif k == 'sgf' and #v > 160 then
				v = v:sub( 1, 150 ):match( '^(.*%])' ) .. ' …)' -- after a whole value, never inside a character
			end
			out[ #out + 1 ] = '|' .. k .. '=' .. v
		end
	end
	out[ #out + 1 ] = '}}'
	return table.concat( out, '\n' )
end

local function html( s )
	return ( s:gsub( '[&<>]', { [ '&' ] = '&amp;', [ '<' ] = '&lt;', [ '>' ] = '&gt;' } ) )
end

local sizes = {}
local article = read( 'tools/article.template.html' ):gsub( '<!%-%-BOARD:(%w+)%-%->', function( name )
	local spec = assert( boards[ name ], 'unknown board ' .. name )
	local args = spec[ #spec ]
	local out = p.main( mw.frame( args ) )
	assert( not out:find( 'class="error"', 1, true ), out )
	out = out:gsub( '<templatestyles[^>]*/>', '' ) -- the demo page links goban.css instead
	sizes[ #sizes + 1 ] = string.format( '  %-8s %7d bytes', name, #out )
	-- a floated board takes its wikitext along, at its width (in the panel's smaller type)
	local style = ''
	if args.align == 'right' then
		local em = tonumber( out:match( 'class="gbv gbv%-right" style="width:([%d.]+)em;' ) )
		style = string.format( ' style="float:right;clear:right;width:%.2fem;margin-left:1.4em"', em * 0.9 / 0.85 )
	end
	return out .. '\n<details class="wikitext"' .. style .. '><summary>Wikitext</summary><pre>' .. html( wikitext( spec ) ) .. '</pre></details>'
end )
write( 'prototype/article.html', article )
print( 'wrote prototype/article.html (' .. #article .. ' bytes)' )
print( table.concat( sizes, '\n' ) )

-- the same boards as a wiki page
local used = {}
local draft = read( 'tools/article.template.wikitext' ):gsub( '<!%-%-(%u+):(%w+)%-%->', function( kind, name )
	local spec = assert( boards[ name ], 'unknown board ' .. name )
	if kind == 'BOARD' then
		used[ name ] = true
		return wikitext( spec, true )
	elseif kind == 'CALL' then
		return '<syntaxhighlight lang="wikitext">\n' .. wikitext( spec ) .. '\n</syntaxhighlight>'
	end
	error( 'unknown placeholder ' .. kind )
end )
for name in pairs( boards ) do assert( used[ name ], 'board missing from the wiki page: ' .. name ) end
write( 'drafts/Goban_viewer_demo.wikitext', draft )
print( 'wrote drafts/Goban_viewer_demo.wikitext (' .. #draft .. ' bytes)' )

-- the stylesheet goes to Module:GobanViewer/styles.css unchanged, and the key script to the gadget
-- MediaWiki:Gadget-GobanViewer.js: keep the paste-ready copies in step
write( 'lua/GobanViewer__styles.css', read( 'prototype/goban.css' ) )
print( 'wrote lua/GobanViewer__styles.css' )
write( 'lua/Gadget-GobanViewer.js', read( 'prototype/goban-keys.js' ) )
print( 'wrote lua/Gadget-GobanViewer.js' )
