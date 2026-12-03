-- Run: luajit src/xiangqi/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/xiangqi/lua/Module_XiangqiViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local GAME = h.read( 'src/xiangqi/data/central_cannon.txt' )
local START = assert( p._parseFEN( p._START ) )
local FILES = 'abcdefghi'
local function sq( s ) return tonumber( s:sub( 2 ) ) * 9 + FILES:find( s:sub( 1, 1 ), 1, true ) - 1 end
local function pos( fen ) return assert( p._parseFEN( fen ) ) end

---------------------------------------------------------------- the position
do
	local n = 0
	for _ in pairs( START.board ) do n = n + 1 end
	eq( 'start: 32 pieces', n, 32 )
	eq( 'start: Red general on e0', START.board[ sq( 'e0' ) ], 'K' )
	eq( 'start: Black general on e9', START.board[ sq( 'e9' ) ], 'k' )
	eq( 'start: Red cannon on h2', START.board[ sq( 'h2' ) ], 'C' )
	eq( 'start: Black cannon on b7', START.board[ sq( 'b7' ) ], 'c' )
	eq( 'start: Red soldier on a3', START.board[ sq( 'a3' ) ], 'P' )
	eq( 'start: Red to move', START.turn, 'r' )
	eq( 'FEN: Black to move', pos( '4k4/9/9/9/9/9/9/9/4R4/3K5 b' ).turn, 'b' )
	check( 'FEN: a short rank', not p._parseFEN( 'rnbakabn/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w' ) )
	check( 'FEN: nine ranks', not p._parseFEN( '9/9/9/9/9/9/9/9/9 w' ) )
	check( 'FEN: not a piece', not p._parseFEN( '4x4/9/9/9/9/9/9/9/9/9 w' ) )
end

---------------------------------------------------------------- the rules
do
	local function ok( name, st, from, to ) check( name, p._canGo( st.board, sq( from ), sq( to ) ) ) end
	local function no( name, st, from, to ) check( name, not p._canGo( st.board, sq( from ), sq( to ) ) ) end
	-- the start
	no( 'a chariot is blocked by its own soldier line', START, 'a0', 'a4' )
	ok( 'a soldier steps forward', START, 'a3', 'a4' )
	no( 'a soldier does not step sideways before the river', START, 'c3', 'd3' )
	no( 'a soldier does not go back', pos( '4k4/9/9/9/4P4/9/9/9/9/4K4 w' ), 'e5', 'e4' )
	ok( 'a soldier goes sideways after the river', pos( '4k4/9/9/9/4P4/9/9/9/9/4K4 w' ), 'e5', 'd5' )
	no( 'a soldier does not go sideways before the river', pos( '4k4/9/9/9/9/4P4/9/9/9/4K4 w' ), 'e4', 'd4' )
	ok( 'a Black soldier goes down', START, 'a6', 'a5' )
	ok( 'a cannon moves along a clear line', START, 'h2', 'e2' )
	no( 'a cannon does not capture without a screen', pos( '4k4/9/9/9/p8/9/9/C8/9/4K4 w' ), 'a2', 'a5' )
	local c = pos( '4k4/9/9/p8/9/9/P8/C8/9/4K4 w' )
	ok( 'a cannon captures over one screen', c, 'a2', 'a6' )
	no( 'a cannon does not move over a screen', c, 'a2', 'a4' )
	no( 'a cannon does not capture over two pieces', pos( '4k4/9/p8/p8/p8/9/9/C8/9/4K4 w' ), 'a2', 'a7' )
	no( 'a cannon does not capture the screen', pos( '4k4/9/9/p8/p8/9/9/C8/9/4K4 w' ), 'a2', 'a5' )
	ok( 'a cannon captures the second piece it meets', pos( '4k4/9/9/p8/p8/9/9/C8/9/4K4 w' ), 'a2', 'a6' )
	-- the horse
	ok( 'a horse', START, 'b0', 'c2' )
	no( 'a horse with its leg blocked', pos( '4k4/9/9/9/9/9/9/1P7/1N7/4K4 w' ), 'b1', 'c3' )
	ok( 'a horse with its leg free', pos( '4k4/9/9/9/9/9/9/9/1N7/4K4 w' ), 'b1', 'c3' )
	no( 'a horse does not move like a rook', START, 'b0', 'b2' )
	-- the elephant
	ok( 'an elephant', START, 'c0', 'e2' )
	no( 'an elephant with a blocked eye', pos( '4k4/9/9/9/9/9/9/3P5/2B6/4K4 w' ), 'c1', 'e3' )
	no( 'an elephant does not cross the river', pos( '4k4/9/9/9/9/4B4/9/9/9/4K4 w' ), 'e4', 'g6' )
	ok( 'a Black elephant stays on its side', START, 'c9', 'e7' )
	-- the advisor and the general
	ok( 'an advisor', START, 'd0', 'e1' )
	no( 'an advisor does not leave the palace', pos( '4k4/9/9/9/9/9/9/3A5/9/4K4 w' ), 'd2', 'c3' )
	ok( 'a general steps', START, 'e0', 'e1' )
	no( 'a general does not step sideways out of the palace', pos( '4k4/9/9/9/9/9/9/9/9/3K5 w' ), 'd0', 'c0' )
	no( 'a general does not step diagonally', START, 'e0', 'd1' )
	-- a chariot
	ok( 'a chariot slides', pos( '4k4/9/9/9/9/9/9/9/4R4/4K4 w' ) , 'e1', 'a1' )
	no( 'a chariot does not jump', pos( '4k4/9/9/9/9/9/9/4p4/4R4/3K5 w' ), 'e1', 'e9' )

	local function bad( name, st, move, needle )
		local r, why = p._applyMove( st, move )
		check( name, r == nil and why and why:find( needle, 1, true ), tostring( why ) )
	end
	bad( 'not your piece', START, 'a9a8', "is not Red's" )
	bad( 'an empty square', START, 'e5e6', 'no piece' )
	bad( 'onto your own piece', START, 'a0b0', 'your own piece' )
	bad( 'not a move', START, 'a0', 'not a move' )
	bad( 'a general cannot leave', START, 'e0e5', 'cannot go' )
	local st = assert( p._applyMove( START, 'h2e2' ) )
	eq( 'a move', st.board[ sq( 'e2' ) ], 'C' )
	eq( 'a move leaves its square', st.board[ sq( 'h2' ) ], nil )
	eq( 'then Black', st.turn, 'b' )
	local cap = assert( p._applyMove( pos( '4k4/9/9/p8/9/9/P8/C8/9/4K4 w' ), 'a2a6' ) )
	eq( 'a capture replaces the piece', cap.board[ sq( 'a6' ) ], 'C' )
end

---------------------------------------------------------------- the game
do
	local moves = p._parseMoves( GAME )
	eq( 'the game has 20 plies', #moves, 20 )
	eq( 'numbers are dropped', moves[ 1 ], 'h2e2' )
	eq( 'the results are dropped', #p._parseMoves( '1. h2e2 h9g7 1-0' ), 2 )
	local states, last = p._replay( START, moves )
	eq( 'replay: 20 plies', last, 20 )
	eq( 'replay: the first move', states[ 1 ].text, '1. h2e2' )
	eq( 'replay: a Black move', states[ 2 ].text, '1… h9g7' )
	eq( 'the cannon took the pawn on e6', states[ 9 ].pos.board[ sq( 'e6' ) ], 'C' )
	eq( 'and the horse took the cannon', states[ 10 ].pos.board[ sq( 'e6' ) ], 'n' )

	local html = build( { iccs = GAME } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'first caption', html, 'Red to move' )
	has( 'the counts', html, 'Red 16 · Black 16' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 21 )
	has( 'a Red chariot', html, '<i>俥</i>' )
	has( 'a Black horse', html, '<i>馬</i>' )
	eq( 'the palaces', countOf( html, 'class="xv-pa"' ), 2 )
	eq( 'the lines', countOf( html, 'xv-l xv-lh' ) + countOf( html, 'xv-l xv-lv' ), 8 + 14 )

	local function expected( st )
		local set = {}
		for i, pc in pairs( st.board ) do
			set[ ( pc:match( '%u' ) and 'r' or 'b' ) .. pc:upper() .. 'left:' .. i % 9 .. 'em;top:' .. 9 - math.floor( i / 9 ) .. 'em' ] = true
		end
		return set
	end
	local HAN = { K = '帥', A = '仕', B = '相', N = '傌', R = '俥', C = '炮', P = '兵', k = '將', a = '士', b = '象', n = '馬', r = '車', c = '砲', p = '卒' }
	local back = {}
	for letter, han in pairs( HAN ) do back[ han ] = letter end
	local function shownPieces( sim )
		local set = {}
		for _, sp in ipairs( sim:spans( 'xv%-p ' ) ) do
			if sp.visible then
				local letter = back[ sp.text ]
				set[ ( letter:match( '%u' ) and 'r' or 'b' ) .. letter:upper() .. sp.style ] = true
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
	check( '» goes ten plies on', sim:shown() == 10 and sameSet( shownPieces( sim ), expected( states[ 10 ].pos ) ) )
	sim:click( sim:buttons( 10 ).last )
	check( '⏭ shows the last position', sim:shown() == last and sameSet( shownPieces( sim ), expected( states[ last ].pos ) ) )
	sim:click( sim:buttons( last ).first )
	check( '⏮ shows the start', sim:shown() == 0 and sameSet( shownPieces( sim ), expected( states[ 0 ].pos ) ) )
end

---------------------------------------------------------------- parameters and errors
do
	local fixed = build( { fen = '4k4/9/9/9/9/9/9/9/4R4/3K5 w', controls = 'no', coords = 'yes' } )
	hasNot( 'a diagram has no buttons', fixed, 'bv-btn' )
	eq( 'a diagram: three pieces', countOf( ( fixed:gsub( '<span class="bv%-pal".-</span></span>', '' ) ), 'class="xv-p ' ), 3 )
	has( 'play: the palette of pieces is there', fixed, 'class="bv-pal"' )
	eq( 'play: the position shown is written for the script, once', countOf( fixed, 'data-pos="' ), 1 )
	hasNot( 'play=no leaves out the palette and the positions', build( { fen = '4k4/9/9/9/9/9/9/9/4R4/3K5 w', controls = 'no', coords = 'yes', play = 'no' } ), 'bv-pal' )
	has( 'file letters', fixed, '<span class="xv-c xv-cf" style="left:0em"><i>a</i></span>' )
	has( 'rank numbers', fixed, '<span class="xv-c xv-cr" style="top:0em"><i>9</i></span>' )
	has( 'the coordinates class', fixed, 'xv-board xv-xy' )
	local flipped = build( { fen = '4k4/9/9/9/9/9/9/9/9/4K4 w', controls = 'no', flip = 'yes' } )
	has( 'flipped: Red\'s general is at the top', flipped, 'class="xv-p xv-r" style="left:4em;top:0em"' )
	has( 'default width: 3em a file', build( { iccs = GAME } ), 'style="width:27em;' )
	has( 'players', build( { iccs = GAME, red = 'Ann', black = 'Bo' } ), '<b>Ann</b>' )
	has( 'moves with fen', build( { fen = '4k4/9/9/9/9/9/9/9/4R4/3K5 w', iccs = 'e1e8' } ), '1. e1e8' )
	has( 'a caption', build( { iccs = GAME, caption = 'x' } ), '<div class="bv-caption">x</div>' )

	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal move', { iccs = 'h2e2 h9g7 e2e9' }, 'move 3 (e2e9)' )
	fails( 'a bad FEN', { fen = 'nonsense' }, 'FEN' )
	fails( 'a bad width', { iccs = GAME, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { iccs = GAME, move = '99' }, 'move=99' )
	local out = p.main( mw.frame( { iccs = GAME } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:XiangqiViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { iccs = 'zz' } ) ), '<strong class="error">XiangqiViewer:' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { iccs = GAME, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'animation: not given', build( { iccs = GAME } ), 'data-anim' )
	local html, err = p._build( { iccs = GAME, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { iccs = GAME, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

print( 'xiangqi: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
