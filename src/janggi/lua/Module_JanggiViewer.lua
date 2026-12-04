-- Module:JanggiViewer
-- A janggi (Korean chess) board for Wikipedia, drawn from a game as a list of moves and an optional FEN: a
-- viewer that steps through the moves, or a fixed diagram. HTML and TemplateStyles only: no image, no SVG and
-- no script of its own (an optional gadget adds the arrow keys). The stepping, the buttons and the box around
-- the board come from Module:BoardCommon.
--
--   {{#invoke:JanggiViewer|main |moves=h2e2 h9g7 h0g2 b9c7 }}
--   {{#invoke:JanggiViewer|main |fen=3k5/9/9/9/9/9/9/9/4R4/4K4 w |controls=no }}
--
-- The squares are named as in xiangqi's ICCS: the file a to i from Cho's left, the rank 0 to 9 from Cho's side;
-- a move is the square a piece leaves and the one it goes to ("h2e2"), and "pass" is a pass, which janggi allows.
-- Cho (blue, uppercase in a FEN) moves first, from the bottom; Han (red, lowercase) from the top. A FEN lists the
-- ranks from 9 down to 0 and then "w" (Cho to move) or "b"; the pieces are K general, A guard, B elephant,
-- N horse, R chariot, C cannon, P soldier. Each move is checked as it is read: the piece is the mover's and goes
-- where its kind can go (the general and the guards stay in their palace and move along its diagonals too; the
-- elephant steps once straight and twice diagonally, blocked on either step; the horse is stopped on its leg;
-- the chariot slides, along the palace diagonals as well; the cannon must jump exactly one piece, never a
-- cannon, and never takes a cannon; a soldier goes forward or sideways, and diagonally forward in the enemy
-- palace), and no piece takes its own side's. Check and bikjang (the generals facing each other) are not
-- checked: a record is a game that was played.
--
-- Parameters (all optional but one of moves, page, fen):
--   moves     the moves, separated by spaces (numbers like "1." are ignored). A "|" inside must be written {{!}}.
--   page      instead of moves: the title of a page whose whole text is the moves.
--   fen       the position the moves start from, Cho in uppercase; default "rnba1abnr/4k4/1c5c1/p1p1p1p1p/9/9/
--             P1P1P1P1P/1C5C1/4K4/RNBA1ABNR w", a common setup (each side chooses where horses and elephants go).
--   move      the position shown first: a number of moves (plies), 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are moves.
--   coords    yes/no: the files (a to i) and the ranks (0 to 9) around the board. Default no.
--   flip      yes/no: Han at the bottom. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 3em per file.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.txt). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many moves « and » skip, default 10; no: no « ».
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   captured  yes/no: the pieces taken, left (what Cho took) and right (what Han took) of the buttons. Default yes.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play the game from the board (the rules are in the script).
--   info      yes/no: the lines above the board, default yes.
--   title, cho, han, date, result   wikitext for the lines above the board (a list of moves has none).
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:JanggiViewer/styles.css' }
local TILE = 3 -- default size of an intersection, in em of the viewer's text
local PAD = 0.5 -- the wood around the intersections, in tiles (as in the stylesheet)
local MARGIN = 1 -- more wood at the left and the bottom with coordinates
local FILES = 'abcdefghi'
local START = 'rnba1abnr/4k4/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/4K4/RNBA1ABNR w'
-- the characters: Cho's general is 楚 and Han's 漢; a soldier is 卒 for Cho and 兵 for Han
local HAN = {
	K = '楚', A = '士', B = '象', N = '馬', R = '車', C = '包', P = '卒',
	k = '漢', a = '士', b = '象', n = '馬', r = '車', c = '包', p = '兵',
}
local NAMES = { K = 'general', A = 'guard', B = 'elephant', N = 'horse', R = 'chariot', C = 'cannon', P = 'soldier' }
local MSG = {
	name = 'JanggiViewer',
	cho = 'Cho', han = 'Han',
	choToMove = 'Cho to move', hanToMove = 'Han to move',
	board = 'Janggi board',
	count = '%s %d · %s %d',
	pass = 'pass',
}

---------------------------------------------------------------- the position

-- Squares are numbered 0 to 89 from the bottom left, as Cho sees it: file a is 0 to 8, rank 0 is the first
-- row: square = rank * 9 + file. A piece is a letter: uppercase for Cho, lowercase for Han.
local function owner( pc ) return pc:match( '%u' ) and 'c' or 'h' end
local function other( c ) return c == 'c' and 'h' or 'c' end
local function name( i ) return FILES:sub( i % 9 + 1, i % 9 + 1 ) .. math.floor( i / 9 ) end
local function parseSquare( s )
	local f, r = s:match( '^([a-i])([0-9])$' )
	if not f then return nil end
	return tonumber( r ) * 9 + FILES:find( f, 1, true ) - 1
end

local function parseFEN( fen )
	local rows, turn = fen:match( '^%s*(%S+)%s+([wbrc])' )
	if not rows then return nil, 'FEN: "' .. fen:sub( 1, 40 ) .. '" is not a position' end
	local st = { board = {}, turn = ( turn == 'b' ) and 'h' or 'c' }
	local r = 9
	for row in ( rows .. '/' ):gmatch( '([^/]*)/' ) do
		if r < 0 then return nil, 'FEN: more than 10 ranks' end
		local c = 0
		for ch in row:gmatch( '.' ) do
			if ch:match( '%d' ) then c = c + tonumber( ch )
			elseif ch:match( '[kabnrcpKABNRCP]' ) then
				if c > 8 then return nil, 'FEN: a rank of more than 9 files' end
				st.board[ r * 9 + c ] = ch
				c = c + 1
			else return nil, 'FEN: "' .. ch .. '" is not a piece' end
		end
		if c ~= 9 then return nil, 'FEN: a rank of ' .. c .. ' files' end
		r = r - 1
	end
	if r ~= -1 then return nil, 'FEN: ' .. ( 9 - r ) .. ' ranks, not 10' end
	return st
end

-- A palace is 3 × 3 (files d to f, ranks 0-2 for Cho and 7-9 for Han). Its diagonals join the corners and the
-- centre: the points whose x + y is even, x and y counted from the palace's corner.
local function palace( i )
	local f, r = i % 9, math.floor( i / 9 )
	if f < 3 or f > 5 then return nil end
	if r <= 2 then return 'c', f - 3, r end
	if r >= 7 then return 'h', f - 3, r - 7 end
	return nil
end

local function diagonal( a, b ) -- a and b on the same diagonal line of a palace
	local pa, xa, ya = palace( a )
	local pb, xb, yb = palace( b )
	return pa ~= nil and pa == pb and a ~= b and ( xa + ya ) % 2 == 0 and ( xb + yb ) % 2 == 0 and
		math.abs( xa - xb ) == math.abs( ya - yb )
end

-- the pieces strictly between two squares on a line (or a palace diagonal), and the last one found
local function between( board, a, b )
	local df, dr = ( b % 9 ) - ( a % 9 ), math.floor( b / 9 ) - math.floor( a / 9 )
	local n = math.max( math.abs( df ), math.abs( dr ) )
	local sf, sr = df == 0 and 0 or df / math.abs( df ), dr == 0 and 0 or dr / math.abs( dr )
	local c, found = 0, nil
	for k = 1, n - 1 do
		local pc = board[ a + sr * k * 9 + sf * k ]
		if pc then c = c + 1; found = pc end
	end
	return c, found
end

local function sign( x ) return x > 0 and 1 or ( x < 0 and -1 or 0 ) end

-- Can the piece on square a go to square b? ( The destination does not hold a piece of its own side's. )
local function canGo( board, a, b )
	local pc = board[ a ]
	local me, kind = owner( pc ), pc:upper()
	local df, dr = ( b % 9 ) - ( a % 9 ), math.floor( b / 9 ) - math.floor( a / 9 )
	local adf, adr = math.abs( df ), math.abs( dr )
	local forward = me == 'c' and 1 or -1
	local straight = df == 0 or dr == 0
	if kind == 'K' or kind == 'A' then
		if palace( b ) ~= me then return false end
		return adf + adr == 1 or ( adf == 1 and adr == 1 and diagonal( a, b ) )
	end
	if kind == 'B' then -- one step straight, then two diagonally, blocked on either step
		local first, mid
		if adr == 3 and adf == 2 then first, mid = a + sign( dr ) * 9, a + sign( dr ) * 18 + sign( df )
		elseif adf == 3 and adr == 2 then first, mid = a + sign( df ), a + sign( df ) * 2 + sign( dr ) * 9
		else return false end
		return not board[ first ] and not board[ mid ]
	end
	if kind == 'N' then
		if not ( adf == 1 and adr == 2 or adf == 2 and adr == 1 ) then return false end
		local leg = adr == 2 and ( a + sign( dr ) * 9 ) or ( a + sign( df ) )
		return not board[ leg ]
	end
	if kind == 'R' then
		return ( straight or diagonal( a, b ) ) and between( board, a, b ) == 0
	end
	if kind == 'C' then
		if not ( straight or diagonal( a, b ) ) then return false end
		if board[ b ] and board[ b ]:upper() == 'C' then return false end -- never takes a cannon
		local n, screen = between( board, a, b )
		return n == 1 and screen:upper() ~= 'C'
	end
	-- a soldier: forward or sideways, and diagonally forward along the lines of the enemy palace
	if dr == forward and df == 0 then return true end
	if dr == 0 and adf == 1 then return true end
	return dr == forward and adf == 1 and palace( a ) == other( me ) and diagonal( a, b )
end

local function applyMove( st, text )
	if text:lower() == 'pass' or text == '--' then
		return { board = st.board, turn = other( st.turn ) }, nil, nil
	end
	local f, t = text:match( '^([a-i][0-9])%-?([a-i][0-9])$' )
	if not f then return nil, 'not a move' end
	local a, b = parseSquare( f ), parseSquare( t )
	local pc = st.board[ a ]
	if not pc then return nil, 'no piece on ' .. f end
	if owner( pc ) ~= st.turn then return nil, 'the piece on ' .. f .. ' is not ' .. ( st.turn == 'c' and "Cho's" or "Han's" ) end
	if st.board[ b ] and owner( st.board[ b ] ) == st.turn then return nil, 'square ' .. t .. ' holds your own piece' end
	if a == b or not canGo( st.board, a, b ) then return nil, 'the ' .. NAMES[ pc:upper() ] .. ' cannot go from ' .. f .. ' to ' .. t end
	local board = {}
	for k, v in pairs( st.board ) do board[ k ] = v end
	board[ a ], board[ b ] = nil, pc
	return { board = board, turn = other( st.turn ) }, a, b
end

local function parseMoves( text )
	local moves = {}
	for word in text:gsub( '%d+%.', ' ' ):gmatch( '%S+' ) do
		if word ~= '1-0' and word ~= '0-1' and word ~= '1/2-1/2' and word ~= '*' and not word:match( '^%.+$' ) then
			moves[ #moves + 1 ] = word
		end
	end
	return moves
end

local function replay( start, moves )
	local states = { [ 0 ] = { pos = start } }
	local st = start
	for _, m in ipairs( moves ) do
		local nxt, a, b = applyMove( st, m )
		if not nxt then fail( string.format( 'move %d (%s): %s', #states + 1, m, a ) ) end
		local ply = #states
		local mark = st.turn == 'c' and '.' or '…'
		states[ #states + 1 ] = { pos = nxt, from = a, to = b, text = ( math.floor( ply / 2 ) + 1 ) .. mark .. ' ' .. ( a and esc( m ) or MSG.pass ) }
		st = nxt
	end
	return states, #states
end

local function counts( pos )
	local n = { c = 0, h = 0 }
	for _, pc in pairs( pos.board ) do n[ owner( pc ) ] = n[ owner( pc ) ] + 1 end
	return n
end

local function describe( pos )
	local out = {}
	for _, color in ipairs( { 'c', 'h' } ) do
		local list = {}
		for _, kind in ipairs( { 'K', 'A', 'B', 'N', 'R', 'C', 'P' } ) do
			for i = 0, 89 do
				local pc = pos.board[ i ]
				if pc and owner( pc ) == color and pc:upper() == kind then list[ #list + 1 ] = kind .. name( i ) end
			end
		end
		out[ #out + 1 ] = ( color == 'c' and MSG.cho or MSG.han ) .. ': ' .. table.concat( list, ', ' ) .. '.'
	end
	return table.concat( out, ' ' )
end

---------------------------------------------------------------- drawing

-- the position as a FEN, for the script that lets the reader play (board-drag.js)
local function toFEN( pos )
	local rows = {}
	for r = 9, 0, -1 do
		local row, empty = {}, 0
		for f = 0, 8 do
			local pc = pos.board[ r * 9 + f ]
			if pc then
				if empty > 0 then row[ #row + 1 ] = empty; empty = 0 end
				row[ #row + 1 ] = pc
			else empty = empty + 1 end
		end
		if empty > 0 then row[ #row + 1 ] = empty end
		rows[ #rows + 1 ] = table.concat( row )
	end
	return table.concat( rows, '/' ) .. ' ' .. ( pos.turn == 'h' and 'b' or 'w' )
end

local function build( args )
	local record
	if trim( args.moves ) or trim( args[ 1 ] ) or trim( args.page ) then record = C.record( args, 'moves' ) end
	if not record and not trim( args.fen ) then fail( 'no record: give moves=, page= or fen=' ) end
	local start, err = parseFEN( trim( args.fen ) or START )
	if not start then fail( err ) end
	local states, last = replay( start, record and parseMoves( record ) or {} )
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = C.findState( args.move, last, interactive and '0' or 'end' )
	local flip = C.flag( args.flip, false )
	local coords = C.flag( args.coords, false )
	local gid = C.makeId( args )

	local function xy( i )
		local f, r = i % 9, math.floor( i / 9 )
		return 'left:' .. ( flip and 8 - f or f ) .. 'em;top:' .. ( flip and r or 9 - r ) .. 'em'
	end
	local function attr( classes, id ) return classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) end
	local function drawPiece( i, pc, classes, id )
		return '<span class="jv-p ' .. ( owner( pc ) == 'c' and 'jv-cho' or 'jv-han' ) .. attr( classes, id ) ..
			' style="' .. xy( i ) .. '"><i>' .. HAN[ pc ] .. '</i></span>'
	end
	local boards, squares = {}, {}
	for s = 0, last do boards[ s ] = states[ s ].pos.board end
	for i = 0, 89 do squares[ #squares + 1 ] = i end

	local items = {}
	for s = 1, last do
		local st = states[ s ]
		for k, sq in ipairs( st.from and { st.from, st.to } or {} ) do
			items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
				return '<span class="jv-h' .. ( k == 1 and ' jv-hf' or '' ) .. attr( classes, id ) .. ' style="' .. xy( sq ) .. '"></span>'
			end }
		end
	end
	for _, it in ipairs( C.itemsFromBoards( boards, last, squares, drawPiece ) ) do items[ #items + 1 ] = it end
	-- the positions and the pieces for the script that lets the reader play (board-drag.js): play=no leaves them out
	local pal = ''
	if C.flag( args.play, true ) then
		local payloads = {}
		for s = 0, last do payloads[ s ] = toFEN( states[ s ].pos ) end
		for _, it in ipairs( C.playItems( payloads, last ) ) do items[ #items + 1 ] = it end
		local entries = {}
		for _, pc in ipairs( { 'K', 'A', 'B', 'N', 'R', 'C', 'P', 'k', 'a', 'b', 'n', 'r', 'c', 'p' } ) do entries[ #entries + 1 ] = { pc, ( drawPiece( 0, pc, '', nil ) ) } end
		pal = C.palette( flip, entries )
	end

	-- the frame, the lines (all the files run the whole way), the palaces
	local grid = { '<span class="jv-fr"></span>' }
	for r = 1, 8 do grid[ #grid + 1 ] = '<span class="jv-l jv-lh" style="left:0em;top:' .. r .. 'em;width:8em"></span>' end
	for c = 1, 7 do
		grid[ #grid + 1 ] = '<span class="jv-l jv-lv" style="left:' .. c .. 'em;top:0em;height:9em"></span>'
	end
	grid[ #grid + 1 ] = '<span class="jv-pa" style="left:3em;top:0em"></span><span class="jv-pa" style="left:3em;top:7em"></span>'
	if coords then
		for i = 0, 8 do
			local f = flip and 8 - i or i
			grid[ #grid + 1 ] = '<span class="jv-c jv-cf" style="left:' .. i .. 'em"><i>' .. FILES:sub( f + 1, f + 1 ) .. '</i></span>'
		end
		for i = 0, 9 do
			grid[ #grid + 1 ] = '<span class="jv-c jv-cr" style="top:' .. i .. 'em"><i>' .. ( flip and i or 9 - i ) .. '</i></span>'
		end
	end

	local function rest( s )
		local st = states[ s ]
		local left = st.text or ( st.pos.turn == 'c' and MSG.choToMove or MSG.hanToMove )
		local n = counts( st.pos )
		return C.status( left, string.format( MSG.count, MSG.cho, n.c, MSG.han, n.h ) ) ..
			( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	-- the captured pieces, left and right of the buttons: what Cho took and what Han took
	local flank
	if C.flag( args.captured, true ) then
		local function kind( pc ) return pc:upper() end
		local first = C.census( boards[ 0 ], owner, kind )
		local function took( now, side )
			return C.pill( C.lost( first, now, side, { 'R', 'C', 'N', 'B', 'A', 'P' } ), function( k, n )
				local pc = side == 'c' and k or k:lower()
				return '<i class="jv-cx ' .. ( side == 'c' and 'jv-ccho' or 'jv-chan' ) .. '">' .. string.rep( HAN[ pc ], n ) .. '</i>'
			end, 1.1 )
		end
		flank = function( s )
			local now = C.census( boards[ s ], owner, kind )
			return took( now, 'h' ), took( now, 'c' )
		end
	end

	local navs, below, layers, need
	if interactive then
		layers, navs, need = C.stepper( { gid = gid, last = last, start = s0, items = items, rest = rest, jump = C.jump( args ), flank = flank } )
	else
		layers, below = C.fixed( items, s0 ), ''
	end

	local head = ''
	if C.flag( args.info, true ) then
		local meta = {}
		if trim( args.date ) then meta[ #meta + 1 ] = trim( args.date ) end
		if trim( args.result ) then meta[ #meta + 1 ] = trim( args.result ) end
		head = C.header( trim( args.title ), {
			{ dot = 'blue', name = trim( args.cho ), label = MSG.cho },
			{ dot = 'red', name = trim( args.han ), label = MSG.han },
		}, meta, interactive and last or nil )
	end
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive, first = 'dark' } ),
		download = C.download( args, record or trim( args.fen ), record and 'txt' or 'fen' ),
		need = need, game = 'jv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( 9 * TILE ) .. 'em' ), align = C.align( args ),
		wood = 9 + 2 * PAD + ( coords and MARGIN or 0 ), boardClass = coords and 'jv-xy' or nil,
		head = head, label = MSG.board, w = 9, h = 10, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parseFEN, p._parseMoves, p._replay, p._applyMove, p._START, p._canGo = parseFEN, parseMoves, replay, applyMove, START, canGo
return p
