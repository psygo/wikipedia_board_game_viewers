-- Builds the demo of each game from src/<game>/demo/spec.lua: site/<game>/article.html, the article
-- template with each <!--BOARD:name--> replaced by the HTML that the game's module really produces (run
-- through luajit and the mw mock), plus the wikitext call that made it; the stylesheets and scripts the
-- article links, next to it; and the shared files in site/assets/.
-- If the spec has `wikitext`, also the same article as a wiki page: its template with each
-- <!--BOARD:name--> replaced by the whole call (the record inside <nowiki>), and each <!--CALL:name-->
-- by the call shown with a long record cut short.
-- Run from the project root:  luajit tools/build.lua [game ...]     (default: every game in src/)
-- It also writes site/index.html, the list of the demos (the games in this order, those that have a spec).
-- Started from the sibling project wikipedia_barchart.
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )

local function read( path )
	local f = assert( io.open( path, 'rb' ) ); local s = f:read( '*a' ); f:close(); return s
end
local function write( path, s )
	local f = assert( io.open( path, 'wb' ) ); f:write( s ); f:close()
end
local function shell( cmd )
	local p = assert( io.popen( cmd ) ); local out = p:read( '*a' ); p:close(); return out
end
local function html( s )
	return ( s:gsub( '[&<>]', { [ '&' ] = '&amp;', [ '<' ] = '&lt;', [ '>' ] = '&gt;' } ) )
end
local function basename( path ) return path:match( '[^/]+$' ) end

-- the shared files of the demo pages
os.execute( 'mkdir -p site/assets' )
for _, f in ipairs( { 'collapsible-shim.js', 'theme-toggle.js', 'vector-stub.css', 'board-keys.js', 'board-animate.js', 'board-drag.js', 'board-resize.js' } ) do
	write( 'site/assets/' .. f, read( 'src/common/js/' .. f ) )
end

local games = {}
for _, a in ipairs( arg ) do games[ #games + 1 ] = a end
if #games == 0 then
	for dir in shell( 'ls src' ):gmatch( '%S+' ) do
		local f = io.open( 'src/' .. dir .. '/demo/spec.lua' )
		if f then f:close(); games[ #games + 1 ] = dir end
	end
end

for _, game in ipairs( games ) do
	local spec = assert( dofile( 'src/' .. game .. '/demo/spec.lua' ) )
	print( game )
	for name, file in pairs( spec.preload or {} ) do
		package.preload[ name ] = function() return assert( loadfile( file ) )() end
	end
	local p = assert( loadfile( spec.module ) )()
	local out = 'site/' .. game
	os.execute( 'mkdir -p ' .. out )

	-- The wikitext that makes the board. Shown: a long record is cut. Whole: the record goes inside
	-- <nowiki>, which keeps a "|", "}}" or "[[" of the record from being read as wikitext.
	local function wikitext( board, whole )
		local args = board[ #board ]
		local lines = { '{{' .. spec.template }
		for _, k in ipairs( board ) do
			if type( k ) == 'string' then
				local v = args[ k ]
				if k == spec.record and whole then
					assert( not v:find( '</nowiki', 1, true ), 'a record holds </nowiki' )
					v = '<nowiki>' .. v .. '</nowiki>'
				elseif k == spec.record and #v > 160 then
					v = ( spec.cut or function( s ) return s:sub( 1, 150 ):match( '^(.*%])' ) .. ' …)' end )( v )
				end
				lines[ #lines + 1 ] = '|' .. k .. '=' .. v
			end
		end
		lines[ #lines + 1 ] = '}}'
		return table.concat( lines, '\n' )
	end

	local sizes = {}
	local source
	if spec.body then -- the common shell around the game's body
		source = read( 'src/common/demo/article.shell.html' )
		local function put( key, value )
			source = source:gsub( '%%%%' .. key .. '%%%%', function() return value end )
		end
		put( 'TITLE', spec.title )
		put( 'STYLESHEET', basename( spec.css ) )
		put( 'BODY', read( spec.body ) )
		local tags = {}
		for _, f in ipairs( spec.scripts or {} ) do tags[ #tags + 1 ] = '<script src="' .. basename( f ) .. '"></script>' end
		put( 'SCRIPTS', table.concat( tags, '\n' ) )
	else
		source = read( spec.article )
	end
	local article = source:gsub( '<!%-%-BOARD:(%w+)%-%->', function( name )
		local board = assert( spec.boards[ name ], 'unknown board ' .. name )
		local args = board[ #board ]
		local res = p.main( mw.frame( args ) )
		assert( not res:find( 'class="error"', 1, true ), res )
		res = res:gsub( '<templatestyles[^>]*/>', '' ) -- the demo page links the stylesheets instead
		sizes[ #sizes + 1 ] = string.format( '  %-8s %7d bytes', name, #res )
		-- a floated board takes its wikitext along, at its width (in the panel's smaller type)
		local style = ''
		if args.align == 'right' then
			local em = tonumber( res:match( 'class="[^"]*%-right[^"]*" style="width:([%d.]+)em;' ) )
			style = string.format( ' style="float:right;clear:right;width:%.2fem;margin-left:1.4em"', em * 0.9 / 0.85 )
		end
		return res .. '\n<details class="wikitext"' .. style .. '><summary>Wikitext</summary><pre>' .. html( wikitext( board ) ) .. '</pre></details>'
	end )
	write( out .. '/article.html', article )
	print( '  wrote ' .. out .. '/article.html (' .. #article .. ' bytes)' )
	print( table.concat( sizes, '\n' ) )

	for _, file in ipairs( spec.files or {} ) do
		write( out .. '/' .. basename( file ), read( file ) )
	end

	if spec.wikitext then
		local used = {}
		local draft = read( spec.wikitext.template ):gsub( '<!%-%-(%u+):(%w+)%-%->', function( kind, name )
			local board = assert( spec.boards[ name ], 'unknown board ' .. name )
			if kind == 'BOARD' then
				used[ name ] = true
				return wikitext( board, true )
			elseif kind == 'CALL' then
				return '<syntaxhighlight lang="wikitext">\n' .. wikitext( board ) .. '\n</syntaxhighlight>'
			end
			error( 'unknown placeholder ' .. kind )
		end )
		for name in pairs( spec.boards ) do assert( used[ name ], 'board missing from the wiki page: ' .. name ) end
		write( spec.wikitext.out, draft )
		print( '  wrote ' .. spec.wikitext.out .. ' (' .. #draft .. ' bytes)' )
	end
end

-- the front page: a list of links to each game's demo
local ORDER = {
	{ 'go', 'Go', 'SGF records and diagrams' },
	{ 'chess', 'Chess', 'PGN and FEN' },
	{ 'shogi', 'Shogi', 'USI and SFEN, with drops and hands' },
	{ 'xiangqi', 'Xiangqi', 'Chinese chess: moves in ICCS and FEN' },
	{ 'janggi', 'Janggi', 'Korean chess: moves in ICCS and FEN, with passes' },
	{ 'checkers', 'Checkers', 'English draughts: PDN and FEN' },
	{ 'backgammon', 'Backgammon', 'turns with the dice, and positions' },
	{ 'mahjong', 'Mahjong', 'riichi rounds from Tenhou logs' },
}
local items = {}
for _, g in ipairs( ORDER ) do
	local f = io.open( 'src/' .. g[ 1 ] .. '/demo/spec.lua' )
	if f then
		f:close()
		items[ #items + 1 ] = string.format( '<li><a href="%s/article.html">%s</a><br><span>%s</span></li>', g[ 1 ], g[ 2 ], g[ 3 ] )
	end
end
write( 'site/index.html', ( read( 'src/common/demo/index.shell.html' ):gsub( '%%%%LIST%%%%', function() return table.concat( items, '\n' ) end ) ) )
print( 'wrote site/index.html (' .. #items .. ' games)' )
