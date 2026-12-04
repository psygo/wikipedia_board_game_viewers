-- Run: luajit src/chess/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/chess/lua/Module_ChessViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local OPERA = h.read( 'src/chess/data/opera_game.pgn' )
local IMMORTAL = h.read( 'src/chess/data/immortal_game.pgn' )

---------------------------------------------------------------- the rules: perft
-- The number of legal move sequences of a depth, from positions that are known to trip up a move generator
-- (castling through check, en passant that exposes the king, promotion, pins).
local make
do
	local legal = p._legalMoves
	local function perft( st, depth )
		if depth == 0 then return 1 end
		local n = 0
		for _, m in ipairs( legal( st ) ) do
			n = n + perft( p._make( st, m ), depth - 1 )
		end
		return n
	end
	local cases = {
		{ 'start', 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1', { 20, 400, 8902 } },
		{ 'kiwipete', 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1', { 48, 2039 } },
		{ 'endgame', '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1', { 14, 191, 2812 } },
		{ 'promotions', 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1', { 6, 264, 9467 } },
		{ 'mirrored', 'r2q1rk1/pP1p2pp/Q4n2/bbp1p3/Np6/1B3NBn/pPPP1PPP/R3K2R b KQ - 0 1', { 6, 264, 9467 } },
		{ 'buggy', 'rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8', { 44, 1486 } },
	}
	for _, c in ipairs( cases ) do
		local st = assert( p._parseFEN( c[ 2 ] ) )
		for d, want in ipairs( c[ 3 ] ) do eq( 'perft ' .. c[ 1 ] .. ' ' .. d, perft( st, d ), want ) end
	end
end

---------------------------------------------------------------- FEN and PGN
do
	local st = assert( p._parseFEN( 'rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 1' ) )
	eq( 'FEN: turn', st.turn, 'b' )
	eq( 'FEN: en passant square', st.ep, 20 )
	eq( 'FEN: pawn on e4', st.board[ 28 ], 'P' )
	check( 'FEN: a rank of 9 squares', not p._parseFEN( 'rnbqkbnrr/8/8/8/8/8/8/RNBQKBNR w - - 0 1' ) )
	check( 'FEN: no king', not p._parseFEN( '8/8/8/8/8/8/8/8 w - - 0 1' ) )
	check( 'FEN without clocks', p._parseFEN( '4k3/8/8/8/8/8/8/4K3 w - -' ) ~= nil )

	local tags, tokens, result = p._parsePGN( OPERA )
	eq( 'PGN tag', tags.White, 'Paul Morphy' )
	eq( 'PGN result', result, '1-0' )
	local moves, comments = 0, 0
	for _, t in ipairs( tokens ) do
		if t.move then moves = moves + 1 elseif t.comment then comments = comments + 1 end
	end
	eq( 'PGN: 33 moves', moves, 33 )
	eq( 'PGN: 5 comments', comments, 5 )
	local _, t2 = p._parsePGN( '1. e4 (1. d4 d5 (1... Nf6)) 1... e5 $1 2. Nf3 ; the rest\n2... Nc6 *' )
	local list = {}
	for _, t in ipairs( t2 ) do list[ #list + 1 ] = t.move end
	eq( 'PGN: variations, NAGs and ; comments are skipped', table.concat( list, ' ' ), 'e4 e5 Nf3 Nc6' )
end

---------------------------------------------------------------- the games
do
	local tags, tokens = p._parsePGN( OPERA )
	local start = p._parseFEN( 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1' )
	local states, last = p._replay( start, tokens )
	eq( 'Opera game: 33 half-moves', last, 33 )
	eq( 'Opera game: ends in mate', states[ last ].text, '17. Rd8#' )
	eq( 'Opera game: the first move', states[ 1 ].text, '1. e4' )
	eq( 'Opera game: a black move', states[ 2 ].text, '1\226\128\166 e5' )
	eq( 'Opera game: the queen sacrifice gives check', states[ 31 ].text, '16. Qb8+' )
	eq( 'Opera game: the knight takes the queen', states[ 32 ].text, '16\226\128\166 Nxb8' )
	eq( 'Opera game: castling queenside', states[ 23 ].text, '12. O-O-O' )
	eq( 'Opera game: rook on d1 after castling', states[ 23 ].pos.board[ 3 ], 'R' )
	eq( 'Opera game: king on c1', states[ 23 ].pos.board[ 2 ], 'K' )
	eq( 'Opera game: a comment on its move', states[ 6 ].comment, 'A weak move: it gives up the pin without a fight.' )
	local _, immortalLast = p._replay( p._parseFEN( 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1' ), select( 2, p._parsePGN( IMMORTAL ) ) )
	eq( 'Immortal game: 45 half-moves', immortalLast, 45 )

	-- the game as drawn
	local html = build( { pgn = OPERA } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'title', html, 'Opera box game' )
	has( 'players', html, 'Paul Morphy' )
	has( 'result', html, 'White won' )
	has( 'length', html, '17 moves' )
	hasNot( 'no turn legend', html, 'to move' )
	hasNot( 'no coordinates by default', html, 'cv-c ' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 34 )
	eq( 'only the first caption is shown', countOf( html, 'bv-nav mw-collapsible"' ), 1 )

	-- every click: the pieces shown are the pieces of the position
	local function expected( pos )
		local set = {}
		for i = 0, 63 do
			local pc = pos.board[ i ]
			if pc then
				local g = ( { k = '\226\153\154', q = '\226\153\155', r = '\226\153\156', b = '\226\153\157', n = '\226\153\158', p = '\226\153\159' } )[ pc:lower() ]
				set[ ( pc:match( '%u' ) and 'w' or 'b' ) .. g .. 'left:' .. i % 8 .. 'em;top:' .. 7 - math.floor( i / 8 ) .. 'em' ] = true
			end
		end
		return set
	end
	local function shownPieces( sim )
		local set = {}
		for _, sp in ipairs( sim:spans( 'cv%-p' ) ) do
			if sp.visible then set[ sp.class:match( 'cv%-p cv%-(%a)' ) .. sp.text:gsub( '\239\184\142', '' ) .. sp.style ] = true end
		end
		return set
	end
	local function sameSet( a, b )
		for k in pairs( a ) do if not b[ k ] then return false, k end end
		for k in pairs( b ) do if not a[ k ] then return false, k end end
		return true
	end
	local sim = h.sim( html )
	eq( 'shows state 0', sim:shown(), 0 )
	local allOk, bad = true, nil
	check( 'state 0: the pieces of the start', sameSet( shownPieces( sim ), expected( states[ 0 ].pos ) ) )
	for s = 0, last - 1 do
		sim:click( sim:buttons( s ).next )
		if sim:shown() ~= s + 1 then allOk, bad = false, 'caption after ' .. s; break end
		local same, k = sameSet( shownPieces( sim ), expected( states[ s + 1 ].pos ) )
		if not same then allOk, bad = false, 'position ' .. ( s + 1 ) .. ' differs at ' .. tostring( k ); break end
	end
	check( 'clicking › through the game shows each position', allOk, bad )
	allOk, bad = true, nil
	for s = last, 1, -1 do
		sim:click( sim:buttons( s ).prev )
		local same, k = sameSet( shownPieces( sim ), expected( states[ s - 1 ].pos ) )
		if sim:shown() ~= s - 1 or not same then allOk, bad = false, 'back to ' .. ( s - 1 ) .. ' ' .. tostring( k ); break end
	end
	check( 'clicking ‹ back through the game', allOk, bad )
	-- the jumps
	sim = h.sim( html )
	local b0 = sim:buttons( 0 )
	check( 'jump buttons in a short game', b0.fwd ~= nil and b0.last ~= nil )
	sim:click( b0.fwd )
	eq( '» goes ten half-moves on', sim:shown(), 10 )
	check( '» shows that position', sameSet( shownPieces( sim ), expected( states[ 10 ].pos ) ) )
	sim:click( sim:buttons( 10 ).last )
	eq( '⏭ goes to the end', sim:shown(), last )
	check( '⏭ shows the last position', sameSet( shownPieces( sim ), expected( states[ last ].pos ) ) )
	sim:click( sim:buttons( last ).first )
	eq( '⏮ goes to the start', sim:shown(), 0 )
	check( '⏮ shows the start', sameSet( shownPieces( sim ), expected( states[ 0 ].pos ) ) )
end

---------------------------------------------------------------- parameters
do
	local html = build( { pgn = OPERA, move = 'end', controls = 'no', coords = 'yes' } )
	hasNot( 'a diagram has no buttons', html, 'bv-btn' )
	eq( 'a diagram: the pieces of the last position', countOf( ( html:gsub( '<span class="bv%-pal".-</span></span>', '' ) ), 'class="cv-p ' ), 20 )
	has( 'play: the palette of pieces is there', html, 'class="bv-pal"' )
	eq( 'play: the position shown is written for the script, once', countOf( html, 'data-pos="' ), 1 )
	has( 'play: the position is a FEN', build( { fen = 'rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6', controls = 'no' } ), 'data-pos="rnbqkbnr/pppp1ppp/8/4p3/4P3/8/PPPP1PPP/RNBQKBNR w KQkq e6"' )
	hasNot( 'play=no leaves out the palette and the positions', build( { pgn = OPERA, move = 'end', controls = 'no', coords = 'yes', play = 'no' } ), 'bv-pal' )
	has( 'coordinates', html, '<span class="cv-c cv-cf cv-cl" style="left:1em;top:7em"><i>b</i></span>' )
	has( 'rank labels', html, '<i>8</i></span>' )
	local flipped = build( { pgn = OPERA, flip = 'yes', coords = 'yes', move = '0', controls = 'no' } )
	has( 'flipped: the white king is at the top', flipped, 'cv-p cv-w" style="left:3em;top:0em"><i>\226\153\154' )

	local fen = build( { fen = '6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1', moves = '1. Ra8#' } )
	has( 'fen and moves', fen, '1. Ra8#' )
	has( 'a king in check is marked', fen, 'class="cv-k' )
	has( 'a width in em', build( { pgn = OPERA, width = '20em' } ), 'width:20em;' )
	has( 'the default width: 3.2em a square', build( { pgn = OPERA } ), 'style="width:25.6em;' )
	hasNot( 'info=no', build( { pgn = OPERA, info = 'no' } ), 'bv-head' )
	has( 'a caption', build( { pgn = OPERA, caption = 'The opera box.' } ), '<div class="bv-caption">The opera box.</div>' )
	hasNot( 'comments=no', build( { pgn = OPERA, comments = 'no' } ), 'bv-comment' )
	has( 'comments', build( { pgn = OPERA } ), 'A weak move' )
	has( 'a title of the call', build( { pgn = OPERA, title = 'Opera' } ), '<div class="bv-title">Opera</div>' )

	-- errors
	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal move', { pgn = '1. e4 e5 2. Ke3' }, 'move 3 (Ke3)' )
	fails( 'a stray brace (it used to loop for ever)', { pgn = '1. e4 } e5' }, 'move 2 (' )
	-- the page's message: escaped once, by main (it used to be twice: &#38;#60; on the page)
	local page = p.main( mw.frame( { pgn = '1. e4 e5 2. Ke3<' } ) )
	has( 'an error is escaped once', page, 'move 3 (Ke3&#60;)' )
	hasNot( 'and not twice', page, '&#38;#' )
	fails( 'a move to nowhere', { pgn = '1. e4 e5 2. Nf6' }, 'move 3' )
	fails( 'an ambiguous move', { fen = '4k3/8/8/8/8/8/4K3/R6R w - - 0 1', moves = '1. Rd1' }, 'ambiguous' )
	fails( 'castling through check', { fen = '4k3/8/8/8/8/5r2/8/R3K2R w KQ - 0 1', moves = '1. O-O' }, 'castling' )
	fails( 'a bad FEN', { fen = 'nonsense' }, 'FEN' )
	fails( 'a bad width', { pgn = OPERA, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { pgn = OPERA, move = '99' }, 'move=99' )
	fails( 'a bad id', { pgn = OPERA, id = 'a b' }, 'id=' )
	fails( 'a bad align', { pgn = OPERA, align = 'up' }, 'align=' )

	-- text from the record never becomes markup
	local evil = build( { pgn = '[Event "<script>alert(1)</script>"]\n[White "a|b"]\n\n1. e4 { <b>x</b> [[link]] } e5' } )
	hasNot( 'no script from the record', evil, '<script' )
	hasNot( 'no wikitext from the comments', evil, '[[link]]' )
	hasNot( 'no markup from the comments', evil, '<b>x</b>' )

	-- the module's own entry point
	local out = p.main( mw.frame( { pgn = OPERA } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:ChessViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { pgn = '1. e9' } ) ), '<strong class="error">ChessViewer:' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { pgn = OPERA, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'sound: off by default', build( { pgn = '1. e4 e5' } ), 'data-sound' )
	has( 'sound=yes', build( { pgn = '1. e4 e5', sound = 'yes' } ), 'data-sound="yes"' )
	has( 'captured: a pawn taken by White', build( { pgn = '1. e4 d5 2. exd5' } ), 'cv-cx cv-g cv-b' )
	hasNot( 'captured: none at the start', build( { pgn = '1. e4 e5' } ), 'cv-cx' )
	hasNot( 'captured=no', build( { pgn = '1. e4 d5 2. exd5', captured = 'no' } ), 'cv-cx' )
	hasNot( 'animation: not given', build( { pgn = OPERA } ), 'data-anim' )
	local html, err = p._build( { pgn = OPERA, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { pgn = OPERA, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

-- the second row of buttons: an empty row for the play script, left out with toolbar=no
do
	local game = '1. e4 e5 2. Nf3 Nc6'
	has( 'toolbar: an empty second row by default', build( { pgn = game } ), '<div class="bv-tools"></div>' )
	check( 'toolbar=no leaves it out', not build( { pgn = game, toolbar = 'no' } ):find( 'bv-tools', 1, true ) )
	check( 'no second row without the buttons', not build( { pgn = game, controls = 'no' } ):find( 'bv-tools', 1, true ) )
end

-- history=yes: the moves as nodes, in coordinate notation, with a dot for the side that moved
do
	local hh = build( { pgn = '1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Bxc6 dxc6 5. O-O', history = 'yes' } )
	has( 'history: coordinate notation next to the nodes', hh, 'data-s="1" role="button" tabindex="0">e2e4</span><span class="bv-hn bv-hd" data-s="2" role="button" tabindex="0">e7e5</span><span class="bv-hn bv-hl" data-s="3" role="button" tabindex="0">g1f3</span>' )
	has( 'history: castling as the king moves', hh, '>e1g1</span>' )
	has( 'history: the first position is marked', hh, '<span class="bv-hn bv-hroot bv-hcur" data-s="0"' )
	hasNot( 'history: no row by default', build( { pgn = '1. e4 e5' } ), 'bv-hist' )
	hasNot( 'history: none without the buttons', build( { pgn = '1. e4 e5', history = 'yes', controls = 'no' } ), 'bv-hist' )
	has( 'treesize: the scale of the tree', build( { pgn = '1. e4 e5', history = 'yes', treesize = '2' } ), ';--hs:2"' )
	for _, v in ipairs( { 'x', '0.2', '4', 'nan', 'inf' } ) do
		check( 'treesize=' .. v .. ' is refused', not p._build( { pgn = '1. e4 e5', history = 'yes', treesize = v } ) )
	end
end

print( 'chess: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
