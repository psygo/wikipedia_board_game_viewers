-- Run: luajit src/shogi/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/shogi/lua/Module_ShogiViewer.lua' ) )()

-- the tests that are not about the pieces in hand draw them as text, so that only the board's pieces are counted
local function build( args )
	if not args.hands then local c = {}; for k, v in pairs( args ) do c[ k ] = v end; c.hands = 'text'; args = c end
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local GAME = h.read( 'src/shogi/data/bishop_exchange.usi' )
local START = assert( p._parseSFEN( p._START ) )
local function sq( usi ) local f, r = usi:match( '(%d)(%a)' ); return ( r:byte() - 97 ) * 9 + 9 - tonumber( f ) end

---------------------------------------------------------------- the position
do
	local n = 0
	for _ in pairs( START.board ) do n = n + 1 end
	eq( 'start: 40 pieces', n, 40 )
	eq( 'start: Black pawn on 7g', START.board[ sq( '7g' ) ], 'P' )
	eq( 'start: White bishop on 2b', START.board[ sq( '2b' ) ], 'b' )
	eq( 'start: Black rook on 2h', START.board[ sq( '2h' ) ], 'R' )
	eq( 'start: Black king on 5i', START.board[ sq( '5i' ) ], 'K' )
	eq( 'start: White king on 5a', START.board[ sq( '5a' ) ], 'k' )
	eq( 'start: Black to move', START.turn, 'b' )
	local pos = assert( p._parseSFEN( '4k4/9/4+P4/9/9/9/9/9/4K4 w 2Gp 3' ) )
	eq( 'SFEN: a promoted pawn', pos.board[ sq( '5c' ) ], '+P' )
	eq( 'SFEN: hands', pos.hand.b.G .. ' ' .. pos.hand.w.P, '2 1' )
	check( 'SFEN: a short rank', not p._parseSFEN( 'lnsgkgsn/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1' ) )
	check( 'SFEN: ten ranks', not p._parseSFEN( '9/9/9/9/9/9/9/9/9/9 b - 1' ) )
	check( 'SFEN: a king cannot promote', not p._parseSFEN( '4+k4/9/9/9/9/9/9/9/4K4 b - 1' ) )
end

---------------------------------------------------------------- the rules
do
	local function bad( name, pos, move, needle )
		local r, why = p._applyMove( pos, move )
		check( name, r == nil and why and why:find( needle, 1, true ), tostring( why ) )
	end
	local st = assert( p._applyMove( START, '7g7f' ) )
	eq( 'a pawn step', st.board[ sq( '7f' ) ], 'P' )
	eq( 'a pawn step leaves its square', st.board[ sq( '7g' ) ], nil )
	eq( 'then White', st.turn, 'w' )
	bad( 'not your piece', START, '3c3d', "is not Black's" )
	bad( 'an empty square', START, '5e5d', 'no piece' )
	bad( 'a pawn does not move two', START, '7g7e', 'cannot go' )
	bad( 'a pawn does not move backwards', assert( p._parseSFEN( '4k4/9/9/9/9/4P4/9/9/4K4 b - 1' ) ), '5f5g', 'cannot go' )
	bad( 'a bishop is blocked', START, '8h3c', 'cannot go' )
	bad( 'onto your own piece', START, '5i4i', 'your own piece' )
	bad( 'a knight does not step', assert( p._parseSFEN( '4k4/9/9/9/9/9/9/9/N3K4 b - 1' ) ), '9i9h', 'cannot go' )
	bad( 'a lance is blocked by its own pawn', START, '9i9g', 'your own piece' )
	bad( 'not a move', START, '7g7', 'not a move' )

	-- captures, promotion, drops
	local game = assert( p._parseUSI( GAME ) )
	local states, last = p._replay( START, game.moves )
	eq( 'the demo game has 22 plies', last, 22 )
	local after3 = states[ 3 ].pos
	eq( 'the bishop takes and promotes', after3.board[ sq( '2b' ) ], '+B' )
	eq( 'the captured bishop is in hand', after3.hand.b.B, 1 )
	eq( 'the promoted bishop leaves 8h', after3.board[ sq( '8h' ) ], nil )
	eq( 'White recaptures', states[ 4 ].pos.board[ sq( '2b' ) ], 's' )
	eq( 'and takes a bishop into hand as a bishop, not a horse', states[ 4 ].pos.hand.w.B, 1 )
	eq( 'a drop', states[ 7 ].pos.board[ sq( '4e' ) ], nil )
	local final = states[ last ].pos
	eq( 'the dragon on 2c', final.board[ sq( '2c' ) ], '+R' )
	eq( 'Black has a bishop on 3b, from the hand', final.board[ sq( '3b' ) ], 'B' )
	eq( 'Black\'s hand at the end', ( final.hand.b.S or 0 ) .. ',' .. ( final.hand.b.P or 0 ) .. ',' .. ( final.hand.b.B or 0 ), '1,2,0' )
	eq( 'the move text', states[ 3 ].text, '3. ☗ 8h2b+' )
	eq( 'a White move text', states[ 4 ].text, '4. ☖ 3a2b' )
	bad( 'promotion outside the zone', START, '7g7f+', 'only in the three far ranks' )
	bad( 'a gold does not promote', assert( p._parseSFEN( '4k4/9/4G4/9/9/9/9/9/4K4 b - 1' ) ), '5c5b+', 'cannot promote' )
	bad( 'a drop of a piece not in hand', START, 'B*5e', 'in hand' )
	bad( 'a drop onto a piece', assert( p._parseSFEN( '4k4/9/9/9/9/9/9/9/4K4 b P 1' ) ), 'P*5i', 'not empty' )
	local drop = assert( p._applyMove( assert( p._parseSFEN( '4k4/9/9/9/9/9/9/9/4K4 b P 1' ) ), 'P*5e' ) )
	check( 'a drop uses the piece up', drop.board[ sq( '5e' ) ] == 'P' and next( drop.hand.b ) == nil )
	-- a promoted rook moves one square diagonally as well, a promoted bishop one square straight
	local dragon = assert( p._parseSFEN( '4k4/9/9/9/4+R4/9/9/9/4K4 b - 1' ) )
	check( 'a dragon slides', p._canReach( dragon.board, '+R', sq( '5e' ), sq( '5b' ) ) )
	check( 'a dragon steps diagonally', p._canReach( dragon.board, '+R', sq( '5e' ), sq( '4d' ) ) )
	check( 'a dragon does not slide diagonally', not p._canReach( dragon.board, '+R', sq( '5e' ), sq( '3c' ) ) )
	local horse = assert( p._parseSFEN( '4k4/9/9/9/4+B4/9/9/9/4K4 b - 1' ) )
	check( 'a horse slides diagonally', p._canReach( horse.board, '+B', sq( '5e' ), sq( '2b' ) ) )
	check( 'a horse steps straight', p._canReach( horse.board, '+B', sq( '5e' ), sq( '5d' ) ) )
	check( 'a horse does not slide straight', not p._canReach( horse.board, '+B', sq( '5e' ), sq( '5c' ) ) )
	-- White moves the other way
	local w = assert( p._parseSFEN( '4k4/9/9/4p4/9/9/9/9/4K4 w - 1' ) )
	check( 'a White pawn goes down', p._canReach( w.board, 'p', sq( '5d' ), sq( '5e' ) ) and not p._canReach( w.board, 'p', sq( '5d' ), sq( '5c' ) ) )
	check( 'a White knight', p._canReach( w.board, 'n', sq( '5d' ), sq( '4f' ) ) )
end

---------------------------------------------------------------- USI
do
	local u = assert( p._parseUSI( 'position startpos moves 7g7f 3c3d' ) )
	eq( 'USI: startpos', #u.moves .. ' ' .. tostring( u.sfen ), '2 nil' )
	u = assert( p._parseUSI( 'position sfen 4k4/9/9/9/9/9/9/9/4K4 b - 1 moves 5i5h' ) )
	eq( 'USI: sfen', u.sfen, '4k4/9/9/9/9/9/9/9/4K4 b - 1' )
	eq( 'USI: sfen moves', u.moves[ 1 ], '5i5h' )
	u = assert( p._parseUSI( '7g7f 3c3d' ) )
	eq( 'USI: just the moves', #u.moves, 2 )
	u = assert( p._parseUSI( 'position startpos' ) )
	eq( 'USI: no moves', #u.moves, 0 )
end

---------------------------------------------------------------- the game as drawn
do
	local html = build( { usi = GAME } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'first caption', html, 'Black to move' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 23 )
	has( 'the kanji of a pawn', html, '<i>歩</i>' )
	has( 'a promoted piece', html, 'sv-n' )
	has( 'the other king', html, '<i>玉</i>' )
	has( 'hands', html, '☖ —' )

	local game = assert( p._parseUSI( GAME ) )
	local states, last = p._replay( START, game.moves )
	local function expected( pos )
		local set = {}
		for i = 0, 80 do
			local pc = pos.board[ i ]
			if pc then set[ pc .. ( i % 9 ) .. ',' .. math.floor( i / 9 ) ] = true end
		end
		return set
	end
	local function shownPieces( sim )
		local set = {}
		for _, sp in ipairs( sim:spans( 'sv%-p' ) ) do
			if sp.visible then
				local c, r = sp.style:match( 'left:(%d)em;top:(%d)em' )
				-- the rotation says the owner; the promoted class, the plus
				local rot = sp.class:find( 'sv-g', 1, true ) ~= nil
				local promotedPiece = sp.class:find( 'sv-n', 1, true ) ~= nil
				local glyph = sp.text
				set[ ( rot and 'w' or 'b' ) .. ( promotedPiece and '+' or '' ) .. glyph .. c .. ',' .. r ] = true
			end
		end
		return set
	end
	local KANJI = { K = '王', k = '玉', R = '飛', B = '角', G = '金', S = '銀', N = '桂', L = '香', P = '歩',
		['+R'] = '龍', ['+B'] = '馬', ['+S'] = '全', ['+N'] = '圭', ['+L'] = '杏', ['+P'] = 'と' }
	local function expectedShown( pos )
		local set = {}
		for i = 0, 80 do
			local pc = pos.board[ i ]
			if pc then
				local up = pc:sub( -1 ):match( '%u' ) ~= nil
				local base = ( pc:sub( 1, 1 ) == '+' and '+' or '' ) .. pc:sub( -1 ):upper()
				local glyph = ( base == 'K' and not up ) and '玉' or KANJI[ base ]
				set[ ( up and 'b' or 'w' ) .. ( pc:sub( 1, 1 ) == '+' and '+' or '' ) .. glyph .. ( i % 9 ) .. ',' .. math.floor( i / 9 ) ] = true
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
	check( 'state 0', sameSet( shownPieces( sim ), expectedShown( states[ 0 ].pos ) ) )
	local ok2, bad = true, nil
	for s = 0, last - 1 do
		sim:click( sim:buttons( s ).next )
		local same, k = sameSet( shownPieces( sim ), expectedShown( states[ s + 1 ].pos ) )
		if sim:shown() ~= s + 1 or not same then ok2, bad = false, 'position ' .. ( s + 1 ) .. ' ' .. tostring( k ); break end
	end
	check( 'clicking › through the game shows each position', ok2, bad )
	ok2, bad = true, nil
	for s = last, 1, -1 do
		sim:click( sim:buttons( s ).prev )
		local same, k = sameSet( shownPieces( sim ), expectedShown( states[ s - 1 ].pos ) )
		if sim:shown() ~= s - 1 or not same then ok2, bad = false, 'back to ' .. ( s - 1 ) .. ' ' .. tostring( k ); break end
	end
	check( 'clicking ‹ back through the game', ok2, bad )
	sim = h.sim( html )
	sim:click( sim:buttons( 0 ).fwd )
	check( '» goes ten plies on', sim:shown() == 10 and sameSet( shownPieces( sim ), expectedShown( states[ 10 ].pos ) ) )
	sim:click( sim:buttons( 10 ).last )
	check( '⏭ shows the last position', sim:shown() == last and sameSet( shownPieces( sim ), expectedShown( states[ last ].pos ) ) )
	sim:click( sim:buttons( last ).first )
	check( '⏮ shows the start', sim:shown() == 0 and sameSet( shownPieces( sim ), expectedShown( states[ 0 ].pos ) ) )
end

---------------------------------------------------------------- parameters and errors
do
	local fixed = build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', controls = 'no', coords = 'yes' } )
	hasNot( 'a diagram has no buttons', fixed, 'bv-btn' )
	eq( 'a diagram: three pieces', countOf( ( fixed:gsub( '<span class="bv%-pal".-</span></span>', '' ) ), 'class="sv-p' ), 3 )
	has( 'play: the palette of pieces is there', fixed, 'class="bv-pal"' )
	eq( 'play: the position shown is written for the script, once', countOf( fixed, 'data-pos="' ), 1 )
	hasNot( 'play=no leaves out the palette and the positions', build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', controls = 'no', coords = 'yes', play = 'no' } ), 'bv-pal' )
	local cap = build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', controls = 'no', hands = 'pieces' } )
	eq( 'hands=pieces: the tray of Black is drawn, at the bottom right', countOf( cap, 'class="sv-hd sv-hdb"' ), 1 )
	eq( 'hands=pieces: the tray of White is drawn too, with all its places', countOf( cap, 'class="sv-hs' ), 14 )
	eq( 'hands=pieces: the places of what is not in hand are faded', countOf( cap, 'sv-hs sv-hf' ), 13 )
	has( 'hands=pieces: the count of the golds', cap, '<b class="sv-hn">2</b>' )
	hasNot( 'hands=pieces: the hands are not also written under the board', cap, 'class="sv-hands"' )
	has( 'hands=pieces is the default', p._build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', controls = 'no' } ), 'class="sv-hd sv-hdb"' )
	has( 'hands=text: written under the board', build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', controls = 'no', hands = 'text' } ), 'class="sv-hands"' )
	local _, herr = p._build( { sfen = '4k4/9/4P4/9/9/9/9/9/4K4 b 2G 1', hands = 'many' } )
	has( 'hands=many is refused', herr or '', 'hands=many' )
	has( 'a diagram shows the hands', fixed, '☗ 金×2' )
	has( 'file numbers', fixed, '<span class="sv-c sv-cf" style="left:0em"><i>9</i></span>' )
	has( 'rank kanji', fixed, '<span class="sv-c sv-cr" style="top:2em"><i>三</i></span>' )
	has( 'the coordinates class', fixed, 'sv-board sv-xy' )
	local flipped = build( { sfen = '4k4/9/9/9/9/9/9/9/4K4 b - 1', controls = 'no', flip = 'yes' } )
	has( 'flipped: Black\'s king is at the top and upright', flipped, 'class="sv-p sv-z1 sv-g" style="left:4em;top:0em"><i>王' )
	has( 'default width: 3.1em a square', build( { usi = GAME } ), 'style="width:27.9em;' )
	has( 'moves with sfen', build( { sfen = '4k4/9/9/9/9/9/9/9/4K4 b - 1', moves = '5i5h' } ), '1. ☗ 5i5h' )
	has( 'players from the call', build( { usi = GAME, black = 'Ann', white = 'Bo' } ), '<b>Ann</b>' )
	has( 'a title', build( { usi = GAME, title = 'An opening' } ), '<div class="bv-title">An opening</div>' )
	has( 'a caption', build( { usi = GAME, caption = 'x' } ), '<div class="bv-caption">x</div>' )

	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal move', { usi = 'position startpos moves 7g7f 8c8e' }, 'move 2 (8c8e)' )
	fails( 'a bad SFEN', { sfen = 'nonsense' }, 'SFEN' )
	fails( 'a bad width', { usi = GAME, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { usi = GAME, move = '99' }, 'move=99' )
	local evil = build( { usi = GAME, title = 'x', black = '<script>', caption = 'ok' } )
	check( 'a given player is wikitext, as documented', evil:find( '<script>', 1, true ) ~= nil )
	local out = p.main( mw.frame( { usi = GAME } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:ShogiViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { usi = 'position startpos moves zz' } ) ), '<strong class="error">ShogiViewer:' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { usi = GAME, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'animation: not given', build( { usi = GAME } ), 'data-anim' )
	local html, err = p._build( { usi = GAME, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { usi = GAME, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

print( 'shogi: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
