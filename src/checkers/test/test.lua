-- Run: luajit src/checkers/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/checkers/lua/Module_CheckersViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local GAME = h.read( 'src/checkers/data/example_game.pdn' )
local START = assert( p._parseFEN( p._START ) )

---------------------------------------------------------------- the squares
do
	local function pos( n ) local c, r = p._colRow( n ); return c .. ',' .. r end
	eq( 'square 1: top row, second column', pos( 1 ), '1,0' )
	eq( 'square 4', pos( 4 ), '7,0' )
	eq( 'square 5: the next row starts at the left edge', pos( 5 ), '0,1' )
	eq( 'square 8', pos( 8 ), '6,1' )
	eq( 'square 29: bottom row, first column', pos( 29 ), '0,7' )
	eq( 'square 32', pos( 32 ), '6,7' )
	for n = 1, 32 do
		local c, r = p._colRow( n )
		eq( 'square ' .. n .. ' is on a dark square', ( c + r ) % 2, 1 )
		eq( 'square ' .. n .. ' round trip', p._squareAt( c, r ), n )
	end
	check( 'no square on a light square', p._squareAt( 0, 0 ) == nil and p._squareAt( 8, 1 ) == nil )
end

---------------------------------------------------------------- the rules
do
	local n = 0
	for i = 1, 32 do if START.board[ i ] then n = n + 1 end end
	eq( 'start: 24 pieces', n, 24 )
	eq( 'start: black on 1', START.board[ 1 ], 'b' )
	eq( 'start: empty 13', START.board[ 13 ], nil )
	eq( 'start: white on 32', START.board[ 32 ], 'w' )
	eq( 'start: black to move', START.turn, 'b' )

	local st = assert( p._applyMove( START, '11-15' ) )
	eq( 'a step', st.board[ 15 ], 'b' )
	eq( 'a step leaves the square', st.board[ 11 ], nil )
	eq( 'then white', st.turn, 'w' )
	local function bad( name, pos, move, needle )
		local r, why = p._applyMove( pos, move )
		check( name, r == nil and why and why:find( needle, 1, true ), tostring( why ) )
	end
	bad( 'not your piece', START, '21-17', 'no black piece' )
	bad( 'an empty square', START, '13-17', 'no black piece' )
	bad( 'onto a piece', START, '9-13x', 'not a move' )
	bad( 'a man does not go back', assert( p._parseFEN( 'B:W:B14' ) ), '14-10', 'backwards' )
	bad( 'a step of two', START, '9-17', 'next square' )
	bad( 'a jump over nothing', START, '10x17', 'no piece to capture' )
	bad( 'a jump over your own', assert( p._parseFEN( 'B:W:B5,9' ) ), '5x14', 'no piece to capture' )
	bad( 'not a square', START, '0-4', 'does not exist' )
	bad( 'a destination in use', START, '5-1', 'not empty' )

	-- a double jump, and a king made on the last row
	local pos = assert( p._parseFEN( 'B:W14,22,29,30:B10,12' ) )
	local after, at = p._applyMove( pos, '10x17x26' )
	check( 'a double jump takes both pieces', after and after.board[ 14 ] == nil and after.board[ 22 ] == nil and after.board[ 26 ] == 'b' )
	eq( 'a double jump ends on its last square', at, 26 )
	local kinged = assert( p._applyMove( assert( p._parseFEN( 'B:W:B25' ) ), '25-29' ) )
	eq( 'a black man on the last row is a king', kinged.board[ 29 ], 'B' )
	local wk = assert( p._applyMove( assert( p._parseFEN( 'W:W6:B' ) ), '6-2' ) )
	eq( 'a white man on the first row is a king', wk.board[ 2 ], 'W' )
	local back = assert( p._applyMove( assert( p._parseFEN( 'B:W:BK18' ) ), '18-14' ) )
	eq( 'a king goes backwards', back.board[ 14 ], 'B' )
	check( 'FEN: bad side', not p._parseFEN( 'X:W1:B2' ) )
	check( 'FEN: a square twice', not p._parseFEN( 'B:W1:B1' ) )
	check( 'FEN: a square off the board', not p._parseFEN( 'B:W33:B2' ) )
end

---------------------------------------------------------------- PDN and the game
do
	local tags, tokens = p._parsePDN( GAME )
	eq( 'PDN tag', tags.Event, 'An example game, made for this page' )
	local moves = 0
	for _, t in ipairs( tokens ) do if t.move then moves = moves + 1 end end
	eq( 'the example game has 48 plies', moves, 48 )
	local _, t2 = p._parsePDN( '1. 11-15 {a comment} 23-19 (1... 22-18) 2. 8-11 1-0' )
	local list = {}
	for _, t in ipairs( t2 ) do list[ #list + 1 ] = t.move or ( '{' .. t.comment .. '}' ) end
	eq( 'PDN: comments are kept, variations and the result are not', table.concat( list, ' ' ), '11-15 {a comment} 23-19 8-11' )

	local states, last = p._replay( START, tokens )
	eq( 'replay: 48 plies', last, 48 )
	eq( 'replay: the first move', states[ 1 ].text, '1. 10-15' )
	eq( 'replay: a white move', states[ 2 ].text, '1\226\128\166 22-17' )
	eq( 'replay: a double jump keeps its squares', states[ 6 ].text, '3\226\128\166 28x19x12' )
	local function count( pos )
		local n = { b = 0, w = 0, K = 0 }
		for i = 1, 32 do
			local pc = pos.board[ i ]
			if pc then n[ pc:lower() ] = n[ pc:lower() ] + 1; if pc:match( '%u' ) then n.K = n.K + 1 end end
		end
		return n
	end
	local n = count( states[ last ].pos )
	eq( 'the game ends with Black out of pieces', n.b, 0 )
	eq( 'and White with 7, one a king', n.w .. ' ' .. n.K, '7 1' )

	-- the game as drawn
	local html = build( { pdn = GAME } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'title', html, 'An example game, made for this page' )
	has( 'first caption', html, 'Black to move' )
	has( 'the counts', html, 'Black 12 · White 12' )
	has( 'the result', html, 'White won' )
	has( 'the length', html, '48 moves' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 49 )

	local function expected( pos )
		local set = {}
		for i = 1, 32 do
			local pc = pos.board[ i ]
			if pc then
				local c, r = p._colRow( i )
				set[ pc .. 'left:' .. c .. 'em;top:' .. r .. 'em' ] = true
			end
		end
		return set
	end
	local function shownPieces( sim )
		local set = {}
		for _, sp in ipairs( sim:spans( 'dv%-p' ) ) do
			if sp.visible then
				local color, king = sp.class:match( 'dv%-p dv%-(%a)' ), sp.class:find( 'dv-k', 1, true )
				set[ ( king and color:upper() or color ) .. sp.style ] = true
			end
		end
		return set
	end
	local function sameSet( a, b )
		for k in pairs( a ) do if not b[ k ] then return false, k end end
		for k in pairs( b ) do if not a[ k ] then return false, k end end
		return true
	end
	local sim = h.sim( html )
	check( 'state 0', sameSet( shownPieces( sim ), expected( states[ 0 ].pos ) ) )
	local ok2, bad = true, nil
	for s = 0, last - 1 do
		sim:click( sim:buttons( s ).next )
		local same, k = sameSet( shownPieces( sim ), expected( states[ s + 1 ].pos ) )
		if sim:shown() ~= s + 1 or not same then ok2, bad = false, 'position ' .. ( s + 1 ) .. ' ' .. tostring( k ); break end
	end
	check( 'clicking › through the game shows each position', ok2, bad )
	ok2, bad = true, nil
	for s = last, 1, -1 do
		sim:click( sim:buttons( s ).prev )
		local same, k = sameSet( shownPieces( sim ), expected( states[ s - 1 ].pos ) )
		if sim:shown() ~= s - 1 or not same then ok2, bad = false, 'back to ' .. ( s - 1 ) .. ' ' .. tostring( k ); break end
	end
	check( 'clicking ‹ back through the game', ok2, bad )
	sim = h.sim( html )
	sim:click( sim:buttons( 0 ).fwd )
	check( '» goes ten plies on and shows the position', sim:shown() == 10 and sameSet( shownPieces( sim ), expected( states[ 10 ].pos ) ) )
	sim:click( sim:buttons( 10 ).last )
	check( '⏭ shows the last position', sim:shown() == last and sameSet( shownPieces( sim ), expected( states[ last ].pos ) ) )
	sim:click( sim:buttons( last ).first )
	check( '⏮ shows the start', sim:shown() == 0 and sameSet( shownPieces( sim ), expected( states[ 0 ].pos ) ) )
end

---------------------------------------------------------------- parameters and errors
do
	local fixed = build( { fen = 'B:W14,22,29,30:B10,12', moves = '10x17x26', controls = 'no', move = '0', coords = 'yes' } )
	hasNot( 'a diagram has no buttons', fixed, 'bv-btn' )
	eq( 'a diagram: its pieces', countOf( ( fixed:gsub( '<span class="bv%-pal".-</span></span>', '' ) ), 'class="dv-p ' ), 6 )
	has( 'play: the palette of pieces is there', fixed, 'class="bv-pal"' )
	eq( 'play: the position shown is written for the script, once', countOf( fixed, 'data-pos="' ), 1 )
	hasNot( 'play=no leaves out the palette and the positions', build( { fen = 'B:W14,22,29,30:B10,12', moves = '10x17x26', controls = 'no', move = '0', coords = 'yes', play = 'no' } ), 'bv-pal' )
	has( 'square numbers', fixed, '<span class="dv-d" style="left:1em;top:0em"><i>1</i></span>' )
	local problem = build( { fen = 'B:W14,22,29,30:B10,12', moves = '10x17x26' } )
	has( 'a king is marked', build( { fen = 'B:W:BK18' , controls = 'no' } ), 'dv-p dv-b dv-k' )
	has( 'a problem has its move', problem, '1. 10x17x26' )
	has( 'flip', build( { fen = 'B:W:B1', controls = 'no', flip = 'yes' } ), 'style="left:6em;top:7em"' )
	has( 'default width: 3.2em a square', build( { pdn = GAME } ), 'style="width:25.6em;' )
	has( 'a caption', build( { pdn = GAME, caption = 'Hello' } ), '<div class="bv-caption">Hello</div>' )

	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal move', { pdn = '1. 11-15 23-19 2. 15-24' }, 'move 3 (15-24)' )
	check( 'a stray brace is skipped (it used to loop for ever)', ( select( 2, p._build( { pdn = '1. 11-15 } 23-19' } ) ) ) == nil and p._build( { pdn = '1. 11-15 } 23-19' } ):find( '23-19', 1, true ) )
	fails( 'a bad FEN', { fen = 'nonsense' }, 'FEN' )
	fails( 'a bad width', { pdn = GAME, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { pdn = GAME, move = '99' }, 'move=99' )

	local evil = build( { pdn = '[Event "<script>x</script>"]\n\n1. 11-15 {<b>x</b> [[y]]} 23-19' } )
	hasNot( 'no script from the record', evil, '<script' )
	hasNot( 'no markup from a comment', evil, '<b>x</b>' )
	local out = p.main( mw.frame( { pdn = GAME } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:CheckersViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { pdn = '1. 99-98' } ) ), '<strong class="error">CheckersViewer:' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { pdn = GAME, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'animation: not given', build( { pdn = GAME } ), 'data-anim' )
	local html, err = p._build( { pdn = GAME, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { pdn = GAME, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

print( 'checkers: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
