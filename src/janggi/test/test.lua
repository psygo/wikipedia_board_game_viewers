-- Run: luajit src/janggi/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/janggi/lua/Module_JanggiViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local GAME = h.read( 'src/janggi/data/opening_game.txt' )
local START = assert( p._parseFEN( p._START ) )
local FILES = 'abcdefghi'
local function sq( s ) return tonumber( s:sub( 2 ) ) * 9 + FILES:find( s:sub( 1, 1 ), 1, true ) - 1 end
local function pos( fen ) return assert( p._parseFEN( fen ) ) end

---------------------------------------------------------------- the position
do
	local n = 0
	for _ in pairs( START.board ) do n = n + 1 end
	eq( 'start: 32 pieces', n, 32 )
	eq( 'start: Cho general on e1', START.board[ sq( 'e1' ) ], 'K' )
	eq( 'start: Han general on e8', START.board[ sq( 'e8' ) ], 'k' )
	eq( 'start: Cho cannon on h2', START.board[ sq( 'h2' ) ], 'C' )
	eq( 'start: Cho to move', START.turn, 'c' )
	eq( 'FEN: Han to move', pos( '3k5/9/9/9/9/9/9/9/9/4K4 b' ).turn, 'h' )
	check( 'FEN: a short rank', not p._parseFEN( 'rnba1abn/4k4/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/4K4/RNBA1ABNR w' ) )
	check( 'FEN: nine ranks', not p._parseFEN( '9/9/9/9/9/9/9/9/9 w' ) )
	check( 'FEN: not a piece', not p._parseFEN( '4x4/9/9/9/9/9/9/9/9/9 w' ) )
end

---------------------------------------------------------------- the rules
do
	local function ok( name, st, from, to ) check( name, p._canGo( st.board, sq( from ), sq( to ) ) ) end
	local function no( name, st, from, to ) check( name, not p._canGo( st.board, sq( from ), sq( to ) ) ) end
	local E = '9/9/9/9/9/9/9/9/9/9'
	local function with( rows ) return pos( rows .. ' w' ) end
	-- the general and the guards: the palace, and its diagonals
	local g = with( '9/9/9/9/9/9/9/9/9/4K4' )
	ok( 'the general steps straight', g, 'e0', 'e1' )
	no( 'the general does not leave the palace', with( '9/9/9/9/9/9/9/3K5/9/9' ), 'd2', 'c2' )
	no( 'the general does not step from a side to a corner', with( '9/9/9/9/9/9/9/9/4K4/9' ), 'e1', 'e1' )
	ok( 'the general steps along a diagonal from the centre', with( '9/9/9/9/9/9/9/9/4K4/9' ), 'e1', 'd0' )
	ok( 'the general steps along a diagonal to the centre', with( '9/9/9/9/9/9/9/9/9/3K5' ), 'd0', 'e1' )
	no( 'the general does not step diagonally off the lines', with( '9/9/9/9/9/9/9/9/9/4K4' ), 'e0', 'd1' )
	no( 'the general does not jump a diagonal', with( '9/9/9/9/9/9/9/9/9/3K5' ), 'd0', 'f2' )
	ok( 'a guard along a diagonal', with( '9/9/9/9/9/9/9/9/9/3A5' ), 'd0', 'e1' )
	no( 'a Han guard does not enter Cho\'s palace', pos( '9/9/9/9/9/9/9/9/9/3a5 b' ), 'd0', 'd1' )
	-- the elephant: one straight, two diagonal, blocked on either
	local e = with( '9/9/9/9/9/9/9/9/9/2B6' )
	ok( 'an elephant goes up', e, 'c0', 'e3' )
	ok( 'an elephant goes sideways', e, 'c0', 'f2' )
	ok( 'an elephant goes up the other way', e, 'c0', 'a3' )
	no( 'an elephant is not a xiangqi elephant', e, 'c0', 'e2' )
	no( 'an elephant blocked on its first step', with( '9/9/9/9/9/9/9/9/2P6/2B6' ), 'c0', 'e3' )
	no( 'an elephant blocked on its second step', with( '9/9/9/9/9/9/9/3P5/9/2B6' ), 'c0', 'e3' )
	no( 'an elephant blocked on its first step, sideways', with( '9/9/9/9/9/9/9/9/9/2BP5' ), 'c0', 'f2' )
	no( 'an elephant blocked on its second step, sideways', with( '9/9/9/9/9/9/9/9/4P4/2B6' ), 'c0', 'f2' )
	ok( 'an elephant crosses the river', with( '9/9/9/9/9/9/9/2B6/9/9' ), 'c2', 'e5' )
	-- the horse
	ok( 'a horse', START, 'b0', 'c2' )
	no( 'a horse with its leg blocked', with( '9/9/9/9/9/9/9/1P7/1N7/9' ), 'b1', 'c3' )
	ok( 'a horse with its leg free', with( '9/9/9/9/9/9/9/9/1N7/9' ), 'b1', 'c3' )
	no( 'a horse is not a rook', START, 'b0', 'b2' )
	-- the chariot
	no( 'a chariot is blocked by its own soldier line', START, 'a0', 'a4' )
	ok( 'a chariot slides', with( '9/9/9/9/9/9/9/9/9/R8' ), 'a0', 'a9' )
	ok( 'a chariot captures', with( '9/9/9/9/9/9/9/9/9/R7r' ), 'a0', 'i0' )
	no( 'a chariot does not jump', with( '9/9/9/9/9/9/9/9/9/RP6r' ), 'a0', 'i0' )
	ok( 'a chariot along a palace diagonal', with( '9/9/9/9/9/9/9/9/9/3R5' ), 'd0', 'e1' )
	ok( 'a chariot along both palace diagonals', with( '9/9/9/9/9/9/9/9/9/3R5' ), 'd0', 'f2' )
	no( 'a chariot blocked on the diagonal', with( '9/9/9/9/9/9/9/9/4P4/3R5' ), 'd0', 'f2' )
	no( 'a chariot does not take a diagonal outside the palace', with( '9/9/9/9/9/9/9/9/9/2R6' ), 'c0', 'e2' )
	-- the cannon
	no( 'a cannon does not move without a screen', START, 'h2', 'e2' )
	local c = with( '4k4/9/9/p8/9/9/P8/C8/9/9' )
	ok( 'a cannon captures over one screen', c, 'a2', 'a6' )
	ok( 'a cannon moves over one screen', c, 'a2', 'a4' )
	no( 'a cannon does not slide to a square before the screen', with( '9/9/9/9/9/9/P8/C8/9/9' ), 'a2', 'a3' )
	no( 'a cannon does not jump two pieces', with( '9/9/p8/p8/p8/9/9/C8/9/9' ), 'a2', 'a7' )
	no( 'a cannon does not jump a cannon', with( '9/9/9/9/c8/9/9/C8/9/9' ), 'a2', 'a7' )
	no( 'a cannon does not capture a cannon', with( '9/9/c8/9/p8/9/9/C8/9/9' ), 'a2', 'a7' )
	ok( 'a cannon jumps over the screen to capture a soldier', with( '9/9/p8/9/P8/9/9/C8/9/9' ), 'a2', 'a7' )
	ok( 'a cannon along a palace diagonal', with( '9/9/9/9/9/9/9/9/4P4/3C5' ), 'd0', 'f2' )
	no( 'a cannon does not jump a cannon along a diagonal', with( '9/9/9/9/9/9/9/9/4C4/3C5' ), 'd0', 'f2' )
	-- the soldier
	ok( 'a soldier steps forward', START, 'a3', 'a4' )
	ok( 'a soldier steps sideways at once', START, 'c3', 'd3' )
	no( 'a soldier does not go back', with( '9/9/9/9/9/9/4P4/9/9/9' ), 'e3', 'e2' )
	ok( 'a Han soldier goes down', START, 'a6', 'a5' )
	ok( 'a soldier goes diagonally in the enemy palace', with( '9/9/3P5/9/9/9/9/9/9/9' ), 'd7', 'e8' )
	ok( 'a soldier from the centre of the enemy palace', with( '9/4P4/9/9/9/9/9/9/9/9' ), 'e8', 'f9' )
	no( 'a soldier does not go diagonally elsewhere', with( '9/9/9/9/9/9/9/9/4P4/9' ), 'e1', 'd2' )
	no( 'a soldier does not go diagonally backward', with( '9/4P4/9/9/9/9/9/9/9/9' ), 'e8', 'd7' )
end

---------------------------------------------------------------- one move
do
	local function bad( name, st, text, needle )
		local nxt, err = p._applyMove( st, text )
		check( name, nxt == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	bad( 'not your piece', START, 'a9a8', "is not Cho's" )
	bad( 'an empty square', START, 'e5e6', 'no piece' )
	bad( 'onto your own piece', START, 'a0b0', 'your own piece' )
	bad( 'not a move', START, 'a0', 'not a move' )
	bad( 'a cannon needs a screen', START, 'h2e2', 'cannot go' )
	local st = assert( p._applyMove( START, 'a3a4' ) )
	eq( 'a move', st.board[ sq( 'a4' ) ], 'P' )
	eq( 'a move leaves its square', st.board[ sq( 'a3' ) ], nil )
	eq( 'then Han', st.turn, 'h' )
	local pass = assert( p._applyMove( START, 'pass' ) )
	eq( 'a pass changes the turn', pass.turn, 'h' )
	eq( 'a pass keeps the pieces', pass.board[ sq( 'e1' ) ], 'K' )
end

---------------------------------------------------------------- the game
do
	local moves = p._parseMoves( GAME )
	eq( 'the game has 18 plies', #moves, 18 )
	eq( 'numbers are dropped', moves[ 1 ], 'e3e4' )
	local states, last = p._replay( START, moves )
	eq( 'replay: 18 plies', last, 18 )
	eq( 'replay: the first move', states[ 1 ].text, '1. e3e4' )
	eq( 'replay: a Han move', states[ 2 ].text, '1… e6e5' )
	eq( 'replay: a pass', states[ 16 ].text, '8… pass' )
	check( 'a pass lights no squares', states[ 16 ].from == nil )
	eq( 'the chariot took the cannon on b7', states[ 13 ].pos.board[ sq( 'b7' ) ], 'R' )
	eq( 'the cannon took the soldier on e4', states[ 14 ].pos.board[ sq( 'e4' ) ], 'c' )

	local html = build( { moves = GAME } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'first caption', html, 'Cho to move' )
	has( 'the counts', html, 'Cho 16 · Han 16' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 19 )
	has( 'a Cho chariot', html, '<i>車</i>' )
	has( 'a general', html, '<i>楚</i>' )
	eq( 'the palaces', countOf( html, 'class="jv-pa"' ), 2 )
	eq( 'the lines', countOf( html, 'jv-l jv-lh' ) + countOf( html, 'jv-l jv-lv' ), 8 + 7 )

	local function expected( st )
		local set = {}
		for i, pc in pairs( st.board ) do
			set[ ( pc:match( '%u' ) and 'c' or 'h' ) .. pc:upper() .. 'left:' .. i % 9 .. 'em;top:' .. 9 - math.floor( i / 9 ) .. 'em' ] = true
		end
		return set
	end
	local function shownPieces( sim )
		local set = {}
		for _, sp in ipairs( sim:spans( 'jv%-p ' ) ) do
			if sp.visible then
				local cho = sp.class:find( 'jv-cho', 1, true ) ~= nil
				local kind
				for letter, han in pairs( { K = cho and '楚' or '漢', A = '士', B = '象', N = '馬', R = '車', C = '包', P = cho and '卒' or '兵' } ) do
					if han == sp.text then kind = letter end
				end
				set[ ( cho and 'c' or 'h' ) .. kind .. sp.style ] = true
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
	eq( 'a diagram: three pieces', countOf( ( fixed:gsub( '<span class="bv%-pal".-</span></span>', '' ) ), 'class="jv-p ' ), 3 )
	has( 'play: the palette of pieces is there', fixed, 'class="bv-pal"' )
	eq( 'play: the position shown is written for the script, once', countOf( fixed, 'data-pos="' ), 1 )
	hasNot( 'play=no leaves out the palette and the positions', build( { fen = '4k4/9/9/9/9/9/9/9/4R4/3K5 w', controls = 'no', coords = 'yes', play = 'no' } ), 'bv-pal' )
	has( 'file letters', fixed, '<span class="jv-c jv-cf" style="left:0em"><i>a</i></span>' )
	has( 'rank numbers', fixed, '<span class="jv-c jv-cr" style="top:0em"><i>9</i></span>' )
	has( 'the coordinates class', fixed, 'jv-board jv-xy' )
	local flipped = build( { fen = '4k4/9/9/9/9/9/9/9/9/4K4 w', controls = 'no', flip = 'yes' } )
	has( 'flipped: Cho\'s general is at the top', flipped, 'class="jv-p jv-cho" style="left:4em;top:0em"' )
	has( 'default width: 3em a file', build( { moves = GAME } ), 'style="width:27em;' )
	has( 'players', build( { moves = GAME, cho = 'Ann', han = 'Bo' } ), '<b>Ann</b>' )
	has( 'moves with fen', build( { fen = '4k4/9/9/9/9/9/9/9/4R4/3K5 w', moves = 'e1e8' } ), '1. e1e8' )
	has( 'a caption', build( { moves = GAME, caption = 'x' } ), '<div class="bv-caption">x</div>' )

	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal move', { moves = 'a3a4 a6a5 a4a9' }, 'move 3 (a4a9)' )
	fails( 'a bad FEN', { fen = 'nonsense' }, 'FEN' )
	fails( 'a bad width', { moves = GAME, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { moves = GAME, move = '99' }, 'move=99' )
	local out = p.main( mw.frame( { moves = GAME } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:JanggiViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { moves = 'zz' } ) ), '<strong class="error">JanggiViewer:' )
	hasNot( 'XSS: the record is escaped', p.main( mw.frame( { moves = '<script>' } ) ), '<script>' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { moves = GAME, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'animation: not given', build( { moves = GAME } ), 'data-anim' )
	local html, err = p._build( { moves = GAME, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { moves = GAME, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

print( 'janggi: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
