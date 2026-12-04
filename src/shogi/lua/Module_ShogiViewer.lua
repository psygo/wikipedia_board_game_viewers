-- Module:ShogiViewer
-- A shogi board for Wikipedia, drawn from a game in the USI notation or a position in SFEN: a viewer that
-- steps through the moves, or a fixed diagram. HTML and TemplateStyles only: no image, no SVG and no script
-- of its own (an optional gadget adds the arrow keys). The stepping, the buttons and the box around the board
-- come from Module:BoardCommon.
--
--   {{#invoke:ShogiViewer|main |usi=position startpos moves 7g7f 3c3d 8h2b+ 3a2b B*4e }}
--   {{#invoke:ShogiViewer|main |sfen=4k4/9/4P4/9/9/9/9/9/4K4 b G 1 |controls=no }}
--
-- The squares are named as in USI: the file 9 to 1 from the left (Black's view), then the rank a to i from the
-- top: "7g" is where Black's pawn stands at the start. A move is "7g7f", with a "+" for a promotion
-- ("8h2b+"), a drop is "P*5e". Black ("sente", ☗) moves first, from the bottom; White ("gote", ☖) from the top.
-- Each move is checked as it is read: the piece is the mover's, it can reach the square by the way it moves
-- (blocked lines included), the square does not hold the mover's own piece, a promotion is of a piece that
-- can promote, in the promotion zone, and a drop is of a piece in hand onto an empty square. Captured pieces
-- go to the mover's hand and are shown under the board. Check, double pawns and the other rules of the
-- position are not checked: a record is a game that was played.
--
-- Parameters (all optional but one of usi, page, sfen):
--   usi       the game: "position startpos moves ..." or "position sfen ... moves ...", or just the moves. A "|"
--             inside it must be written {{!}}; <nowiki>...</nowiki> around it is fine.
--   page      instead of usi: the title of a page whose whole text is the USI.
--   sfen      the position the moves start from (default: the start).
--   moves     moves, instead of the record's.
--   move      the position shown first: a number of moves (plies), 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are moves.
--   coords    yes/no: the files (1 to 9) and the ranks (in kanji) around the board. Default no.
--   flip      yes/no: White at the bottom. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 3.1em per square.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.usi). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many moves « and » skip, default 10; no: no « ».
--   hands     pieces (default): the pieces in hand drawn in two columns beside the board, White's at the top left and Black's at the
--             bottom right (the other way round with flip=yes): a place for each kind, faded when there is none and with a count when
--             there are several; text: written under the board; no: not shown.
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play the game from the board (the rules are in the script).
--   info      yes/no: the lines above the board, default yes.
--   title, black, white, date, result   wikitext for the lines above the board (a USI record has none).
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:ShogiViewer/styles.css' }
local TILE = 3.1 -- default size of a square, in em of the viewer's text
local PAD = 0.4 -- the wood around the squares, in squares (as in the stylesheet)
local HANDW = 1.6 -- the wood at each side for the pieces in hand, in squares (as in the stylesheet)
local MARGIN = 0.9 -- more wood on the top and the right with coordinates
local START = 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b - 1'
local KANJI = {
	K = '王', R = '飛', B = '角', G = '金', S = '銀', N = '桂', L = '香', P = '歩',
	['+R'] = '龍', ['+B'] = '馬', ['+S'] = '全', ['+N'] = '圭', ['+L'] = '杏', ['+P'] = 'と',
}
local KING2 = '玉' -- the king of White, as in a game: the other character
local RANKS = { '一', '二', '三', '四', '五', '六', '七', '八', '九' }
local NAMES = { K = 'king', R = 'rook', B = 'bishop', G = 'gold', S = 'silver', N = 'knight', L = 'lance', P = 'pawn' }
local ORDER = { 'R', 'B', 'G', 'S', 'N', 'L', 'P' }
-- the size class of a piece, as in a real set: the king's tile is the biggest, the pawn's the smallest
local SIZE = { K = 1, R = 1, B = 1, G = 3, S = 3, N = 5, L = 5, P = 7 }
local PROMOTES = { R = true, B = true, S = true, N = true, L = true, P = true }
local MSG = {
	name = 'ShogiViewer',
	black = 'Black', white = 'White',
	blackToMove = 'Black to move', whiteToMove = 'White to move',
	board = 'Shogi board',
	hand = '%s in hand: ', none = 'none',
}
local SENTE, GOTE = '☗', '☖'

---------------------------------------------------------------- the position

-- Squares are numbered 0 to 80 from the top left, as drawn: column 0 is file 9, row 0 is rank a.
-- A piece is a string: 'P' (Black's pawn), 'p' (White's), '+P', '+p' promoted.
local function owner( pc ) return pc:sub( -1 ):match( '%u' ) and 'b' or 'w' end
local function kind( pc ) return pc:sub( -1 ):upper() end
local function promoted( pc ) return pc:sub( 1, 1 ) == '+' end
local function other( c ) return c == 'b' and 'w' or 'b' end
local function usiSquare( i ) return ( 9 - i % 9 ) .. string.char( 97 + math.floor( i / 9 ) ) end
local function parseSquare( s )
	local f, r = s:match( '^([1-9])([a-i])$' )
	if not f then return nil end
	return ( r:byte() - 97 ) * 9 + 9 - tonumber( f )
end

local function parseSFEN( sfen )
	local rows, turn, hands = sfen:match( '^%s*(%S+)%s+([bw])%s+(%S+)' )
	if not rows then return nil, 'SFEN: "' .. sfen:sub( 1, 40 ) .. '" is not a position' end
	local st = { board = {}, turn = turn, hand = { b = {}, w = {} } }
	local r = 0
	for row in ( rows .. '/' ):gmatch( '([^/]*)/' ) do
		if r > 8 then return nil, 'SFEN: more than 9 ranks' end
		local c, plus = 0, false
		for ch in row:gmatch( '.' ) do
			if ch:match( '%d' ) then c = c + tonumber( ch )
			elseif ch == '+' then plus = true
			elseif ch:match( '[KRBGSNLPkrbgsnlp]' ) then
				if c > 8 then return nil, 'SFEN: a rank of more than 9 squares' end
				if plus and not PROMOTES[ ch:upper() ] then return nil, 'SFEN: "+' .. ch .. '" cannot promote' end
				st.board[ r * 9 + c ] = ( plus and '+' or '' ) .. ch
				c, plus = c + 1, false
			else return nil, 'SFEN: "' .. ch .. '" is not a piece' end
		end
		if c ~= 9 then return nil, 'SFEN: a rank of ' .. c .. ' squares' end
		r = r + 1
	end
	if r ~= 9 then return nil, 'SFEN: ' .. r .. ' ranks, not 9' end
	if hands ~= '-' then
		for count, ch in hands:gmatch( '(%d*)([RBGSNLPrbgsnlp])' ) do
			local c = ch:match( '%u' ) and 'b' or 'w'
			st.hand[ c ][ ch:upper() ] = ( st.hand[ c ][ ch:upper() ] or 0 ) + ( tonumber( count ) or 1 )
		end
	end
	return st
end

-- the position as an SFEN, for the script that lets the reader play (board-drag.js)
local function toSFEN( pos )
	local rows = {}
	for r = 0, 8 do
		local row, empty = {}, 0
		for c = 0, 8 do
			local pc = pos.board[ r * 9 + c ]
			if pc then
				if empty > 0 then row[ #row + 1 ] = empty; empty = 0 end
				row[ #row + 1 ] = pc
			else empty = empty + 1 end
		end
		if empty > 0 then row[ #row + 1 ] = empty end
		rows[ #rows + 1 ] = table.concat( row )
	end
	local hands = {}
	for _, side in ipairs( { 'b', 'w' } ) do
		for k in ( 'RBGSNLP' ):gmatch( '.' ) do
			local n = pos.hand[ side ][ k ] or 0
			if n > 0 then hands[ #hands + 1 ] = ( n > 1 and n or '' ) .. ( side == 'b' and k or k:lower() ) end
		end
	end
	return table.concat( rows, '/' ) .. ' ' .. pos.turn .. ' ' .. ( #hands > 0 and table.concat( hands ) or '-' )
end

local function copyHands( h )
	local out = { b = {}, w = {} }
	for _, c in ipairs( { 'b', 'w' } ) do
		for k, v in pairs( h[ c ] ) do out[ c ][ k ] = v end
	end
	return out
end

-- Can a piece of that kind get from square a to square b, with what is on the board in between?
local STEP = {
	-- ( file step, rank step ) with "forward" the direction of the mover; sliders: lines
	P = { { 0, 1 } },
	N = { { -1, 2 }, { 1, 2 } },
	S = { { 0, 1 }, { -1, 1 }, { 1, 1 }, { -1, -1 }, { 1, -1 } },
	G = { { 0, 1 }, { -1, 1 }, { 1, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 } },
	K = { { 0, 1 }, { -1, 1 }, { 1, 1 }, { -1, 0 }, { 1, 0 }, { 0, -1 }, { -1, -1 }, { 1, -1 } },
}
local LINES = {
	L = { { 0, 1 } },
	R = { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } },
	B = { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } },
}
local function canReach( board, pc, a, b )
	local dir = owner( pc ) == 'b' and -1 or 1 -- the rows go down the screen; Black moves up
	local dc, dr = ( b % 9 ) - ( a % 9 ), math.floor( b / 9 ) - math.floor( a / 9 )
	local k = kind( pc )
	local steps, lines
	if promoted( pc ) then
		if k == 'R' then steps, lines = { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }, LINES.R
		elseif k == 'B' then steps, lines = { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }, LINES.B
		else steps = STEP.G end
	else
		steps, lines = STEP[ k ], LINES[ k ]
	end
	for _, s in ipairs( steps or {} ) do
		if dc == s[ 1 ] and dr == s[ 2 ] * dir then return true end
	end
	for _, l in ipairs( lines or {} ) do
		local lc, lr = l[ 1 ], l[ 2 ] * dir
		-- the same direction, n squares away, nothing in between
		local n = lc ~= 0 and dc / lc or dr / lr
		if n >= 1 and n == math.floor( n ) and dc == lc * n and dr == lr * n then
			for i = 1, n - 1 do
				if board[ a + ( lr * i ) * 9 + lc * i ] then return false end
			end
			return true
		end
	end
	return false
end

-- A move in USI. Returns the new position, the squares it touches ( from or nil, to ) and what it captured,
-- or nil and why not.
local function applyMove( st, usi )
	local board = {}
	for k, v in pairs( st.board ) do board[ k ] = v end
	local hand = copyHands( st.hand )
	local me = st.turn
	local piece, to = usi:match( '^([RBGSNLP])%*([1-9][a-i])$' )
	if piece then
		local sq = parseSquare( to )
		if board[ sq ] then return nil, 'square ' .. to .. ' is not empty' end
		if ( hand[ me ][ piece ] or 0 ) < 1 then return nil, 'no ' .. NAMES[ piece ] .. ' in hand' end
		hand[ me ][ piece ] = hand[ me ][ piece ] - 1
		if hand[ me ][ piece ] == 0 then hand[ me ][ piece ] = nil end
		board[ sq ] = me == 'b' and piece or piece:lower()
		return { board = board, turn = other( me ), hand = hand }, nil, sq
	end
	local f, t, plus = usi:match( '^([1-9][a-i])([1-9][a-i])(%+?)$' )
	if not f then return nil, 'not a move' end
	local a, b = parseSquare( f ), parseSquare( t )
	local pc = board[ a ]
	if not pc then return nil, 'no piece on ' .. f end
	if owner( pc ) ~= me then return nil, 'the piece on ' .. f .. ' is not ' .. ( me == 'b' and 'Black' or 'White' ) .. "'s" end
	local target = board[ b ]
	if target and owner( target ) == me then return nil, 'square ' .. t .. ' holds your own piece' end
	if not canReach( board, pc, a, b ) then return nil, 'the ' .. NAMES[ kind( pc ) ] .. ' cannot go from ' .. f .. ' to ' .. t end
	local captured
	if target then
		captured = kind( target )
		hand[ me ][ captured ] = ( hand[ me ][ captured ] or 0 ) + 1
	end
	board[ a ] = nil
	if plus == '+' then
		if promoted( pc ) or not PROMOTES[ kind( pc ) ] then return nil, 'the ' .. NAMES[ kind( pc ) ] .. ' cannot promote' end
		local zone = me == 'b' and function( i ) return i < 27 end or function( i ) return i >= 54 end
		if not zone( a ) and not zone( b ) then return nil, 'promotion only in the three far ranks' end
		pc = '+' .. pc
	end
	board[ b ] = pc
	return { board = board, turn = other( me ), hand = hand }, a, b, captured
end

---------------------------------------------------------------- USI

-- "position startpos moves 7g7f ..." or "position sfen <4 fields> moves ..." or only the moves
local function parseUSI( text )
	text = text:gsub( '\r', '' ):gsub( '%s+', ' ' ):gsub( '^ ', '' )
	local sfen
	local rest = text:gsub( '^position ', '' )
	if rest:match( '^startpos' ) then
		rest = rest:gsub( '^startpos ?', '' )
	elseif rest:match( '^sfen ' ) then
		sfen, rest = rest:match( '^sfen (%S+ %S+ %S+ ?%d*) ?(.*)$' )
		if not sfen then return nil, 'USI: "sfen" must be followed by a position' end
	end
	rest = rest:gsub( '^moves ?', '' )
	local moves = {}
	for m in rest:gmatch( '%S+' ) do
		if m ~= 'resign' and m ~= 'win' then moves[ #moves + 1 ] = m end
	end
	return { sfen = sfen, moves = moves }
end

local function replay( start, moves )
	local states = { [ 0 ] = { pos = start } }
	local st = start
	for _, m in ipairs( moves ) do
		local nxt, a, b, captured = applyMove( st, m )
		if not nxt then fail( string.format( 'move %d (%s): %s', #states + 1, m, a ) ) end
		states[ #states + 1 ] = { pos = nxt, from = a, to = b, captured = captured,
			text = #states + 1 .. '. ' .. ( st.turn == 'b' and SENTE or GOTE ) .. ' ' .. esc( m ) }
		st = nxt
	end
	return states, #states
end

local function handText( hand )
	local out = {}
	for _, k in ipairs( ORDER ) do
		local n = hand[ k ]
		if n and n > 0 then out[ #out + 1 ] = KANJI[ k ] .. ( n > 1 and ( '×' .. n ) or '' ) end
	end
	return #out > 0 and table.concat( out, ' ' ) or '—'
end

local function describe( pos )
	local out = {}
	for _, color in ipairs( { 'b', 'w' } ) do
		local list = {}
		for i = 0, 80 do
			local pc = pos.board[ i ]
			if pc and owner( pc ) == color then
				list[ #list + 1 ] = ( promoted( pc ) and '+' or '' ) .. kind( pc ) .. usiSquare( i )
			end
		end
		local hand = {}
		for _, k in ipairs( ORDER ) do
			local n = pos.hand[ color ][ k ]
			if n then hand[ #hand + 1 ] = k .. ( n > 1 and ( 'x' .. n ) or '' ) end
		end
		out[ #out + 1 ] = ( color == 'b' and MSG.black or MSG.white ) .. ': ' .. table.concat( list, ', ' ) ..
			( #hand > 0 and ( '; in hand ' .. table.concat( hand, ', ' ) ) or '' ) .. '.'
	end
	return table.concat( out, ' ' )
end

---------------------------------------------------------------- drawing

local function build( args )
	local start, moves, err
	local record
	if trim( args.usi ) or trim( args[ 1 ] ) or trim( args.page ) then record = C.record( args, 'usi' ) end
	local sfenGiven = trim( args.sfen )
	if not record and not sfenGiven then fail( 'no record: give usi=, page= or sfen=' ) end
	local usi = { moves = {} }
	if record then
		usi, err = parseUSI( record )
		if not usi then fail( err ) end
	end
	if trim( args.moves ) then
		local text = trim( args.moves )
		if text:find( '\127', 1, true ) then text = mw.text.decode( mw.text.unstripNoWiki( text ) ) end
		usi.moves = parseUSI( text ).moves
	end
	start, err = parseSFEN( sfenGiven or usi.sfen or START )
	if not start then fail( err ) end
	local states, last = replay( start, usi.moves )
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = C.findState( args.move, last, interactive and '0' or 'end' )
	local flip = C.flag( args.flip, false )
	local coords = C.flag( args.coords, false )
	local gid = C.makeId( args )

	local function xy( i )
		local c, r = i % 9, math.floor( i / 9 )
		return 'left:' .. ( flip and 8 - c or c ) .. 'em;top:' .. ( flip and 8 - r or r ) .. 'em'
	end
	local function attr( classes, id ) return classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) end
	local function drawPiece( i, pc, classes, id )
		local rotated = ( owner( pc ) == 'w' ) ~= flip
		return '<span class="sv-p sv-z' .. SIZE[ kind( pc ) ] .. ( rotated and ' sv-g' or '' ) .. ( promoted( pc ) and ' sv-n' or '' ) .. attr( classes, id ) ..
			' style="' .. xy( i ) .. '"><i>' .. KANJI[ ( promoted( pc ) and '+' or '' ) .. kind( pc ) ] .. '</i></span>'
	end
	local function drawPieceK( i, pc, classes, id )
		local html = drawPiece( i, pc, classes, id )
		if kind( pc ) == 'K' and owner( pc ) == 'w' then html = html:gsub( KANJI.K, KING2 ) end
		return html
	end
	local boards, squares = {}, {}
	for s = 0, last do boards[ s ] = states[ s ].pos.board end
	for i = 0, 80 do squares[ #squares + 1 ] = i end

	local items = {}
	for s = 1, last do
		local st = states[ s ]
		for _, sq in ipairs( { st.from, st.to } ) do
			items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
				return '<span class="sv-h' .. attr( classes, id ) .. ' style="' .. xy( sq ) .. '"></span>'
			end }
		end
	end
	for _, it in ipairs( C.itemsFromBoards( boards, last, squares, drawPieceK ) ) do items[ #items + 1 ] = it end
	-- the positions and the pieces for the script that lets the reader play (board-drag.js): play=no leaves them out
	local pal = ''
	if C.flag( args.play, true ) then
		local payloads = {}
		for s = 0, last do payloads[ s ] = toSFEN( states[ s ].pos ) end
		for _, it in ipairs( C.playItems( payloads, last ) ) do items[ #items + 1 ] = it end
		local entries = {}
		for _, pc in ipairs( { 'K', 'R', 'B', 'G', 'S', 'N', 'L', 'P', '+R', '+B', '+S', '+N', '+L', '+P', 'k', 'r', 'b', 'g', 's', 'n', 'l', 'p', '+r', '+b', '+s', '+n', '+l', '+p' } ) do entries[ #entries + 1 ] = { pc, ( drawPieceK( 0, pc, '', nil ) ) } end
		pal = C.palette( flip, entries )
	end

	-- the lines inside the grid, the star points, and the coordinates
	local grid = {}
	for i = 1, 8 do
		grid[ #grid + 1 ] = '<span class="sv-l sv-lh" style="top:' .. i .. 'em"></span><span class="sv-l sv-lv" style="left:' .. i .. 'em"></span>'
	end
	for _, c in ipairs( { 3, 6 } ) do
		for _, r in ipairs( { 3, 6 } ) do grid[ #grid + 1 ] = '<span class="sv-o" style="left:' .. c .. 'em;top:' .. r .. 'em"></span>' end
	end
	if coords then
		for i = 0, 8 do
			local c, r = flip and 8 - i or i, flip and 8 - i or i
			grid[ #grid + 1 ] = '<span class="sv-c sv-cf" style="left:' .. i .. 'em"><i>' .. ( 9 - c ) .. '</i></span>'
			grid[ #grid + 1 ] = '<span class="sv-c sv-cr" style="top:' .. i .. 'em"><i>' .. RANKS[ r + 1 ] .. '</i></span>'
		end
	end

	-- the pieces in hand drawn at the corners of the board, one item for each stretch of positions with the same hands
	local handMode = trim( args.hands ) and trim( args.hands ):lower() or 'pieces'
	if handMode ~= 'text' and handMode ~= 'pieces' and handMode ~= 'no' then fail( 'hands=' .. handMode .. ': text, pieces or no' ) end
	local showPieces = handMode == 'pieces'
	if showPieces then
		local function signature( hand )
			local out = {}
			for _, side in ipairs( { 'b', 'w' } ) do
				for k in ( 'RBGSNLP' ):gmatch( '.' ) do out[ #out + 1 ] = ( hand[ side ][ k ] or 0 ) end
			end
			return table.concat( out, ',' )
		end
		-- a column of seven places, one for each kind: the pieces not in hand are faded, those in hand are drawn,
		-- with their number when there are more than one (Lishogi's pockets). The top left reads P L N S G B R from
		-- the top, the bottom right R B G S N L P, so that the two are the same turned round
		local function tray( hand, side, where )
			local out, order = {}, where == 'sv-hdt' and 'PLNSGBR' or 'RBGSNLP'
			for k in order:gmatch( '.' ) do
				local n = hand[ side ][ k ] or 0
				out[ #out + 1 ] = '<span class="sv-hs' .. ( n == 0 and ' sv-hf' or '' ) .. '">' ..
					( drawPiece( 0, side == 'b' and k or k:lower(), '', nil ):gsub( ' style="[^"]*"', '', 1 ) ) ..
					( n > 1 and ( '<b class="sv-hn">' .. n .. '</b>' ) or '' ) .. '</span>'
			end
			return '<span class="sv-hd ' .. where .. ( coords and where == 'sv-hdb' and ' sv-hdc' or '' ) .. '">' .. table.concat( out ) .. '</span>'
		end
		local runStart = 0
		for s = 0, last do
			local sig, nextSig = signature( states[ s ].pos.hand ), s < last and signature( states[ s + 1 ].pos.hand ) or nil
			if sig ~= nextSig then
				local from, hand = runStart, states[ s ].pos.hand
				local topSide, bottomSide = 'w', 'b'
				if flip then topSide, bottomSide = 'b', 'w' end
				local html = tray( hand, topSide, 'sv-hdt' ) .. tray( hand, bottomSide, 'sv-hdb' )
				do
					items[ #items + 1 ] = { born = from, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
						return '<span class="sv-hw' .. attr( classes, id ) .. '>' .. html .. '</span>'
					end }
				end
				runStart = s + 1
			end
		end
	end

	local function rest( s )
		local st = states[ s ]
		local left = st.text or ( st.pos.turn == 'b' and MSG.blackToMove or MSG.whiteToMove )
		local hands = '<div class="sv-hands"><span>' .. GOTE .. ' ' .. handText( st.pos.hand.w ) .. '</span><span>' ..
			SENTE .. ' ' .. handText( st.pos.hand.b ) .. '</span></div>'
		if flip then hands = '<div class="sv-hands"><span>' .. SENTE .. ' ' .. handText( st.pos.hand.b ) .. '</span><span>' ..
			GOTE .. ' ' .. handText( st.pos.hand.w ) .. '</span></div>' end
		if handMode ~= 'text' then hands = '' end
		return C.status( left, nil ) .. hands .. ( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	local navs, below, layers
	if interactive then
		layers, navs = C.stepper( { gid = gid, last = last, start = s0, items = items, rest = rest, jump = C.jump( args ) } )
	else
		-- a fixed diagram shows the hands under the board too
		layers, below = C.fixed( items, s0 ), rest( s0 ):match( '(<div class="sv%-hands">.-</div>)' ) or ''
	end

	-- the players, and what a record gives
	local function name( key ) return trim( args[ key ] ) end
	local head = ''
	if C.flag( args.info, true ) then
		local meta = {}
		if trim( args.date ) then meta[ #meta + 1 ] = trim( args.date ) end
		if trim( args.result ) then meta[ #meta + 1 ] = trim( args.result ) end
		head = C.header( trim( args.title ), {
			{ dot = 'dark', name = name( 'black' ), label = MSG.black },
			{ dot = 'light', name = name( 'white' ), label = MSG.white },
		}, meta, interactive and last or nil )
	end
	local extra = ( coords and MARGIN or 0 ) + ( showPieces and 2 * ( HANDW - PAD ) or 0 )
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive, first = 'dark' } ),
		download = C.download( args, record or sfenGiven, record and 'usi' or 'sfen' ),
		game = 'sv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( 9 * TILE ) .. 'em' ), align = C.align( args ), wood = 9 + 2 * PAD + extra,
		boardClass = ( coords or showPieces ) and ( ( coords and 'sv-xy' or '' ) .. ( coords and showPieces and ' ' or '' ) .. ( showPieces and 'sv-hh' or '' ) ) or nil,
		head = head, label = MSG.board, w = 9, h = 9, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parseSFEN, p._parseUSI, p._replay, p._applyMove, p._START, p._canReach = parseSFEN, parseUSI, replay, applyMove, START, canReach
return p
