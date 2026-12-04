-- Module:XiangqiViewer
-- A xiangqi (Chinese chess) board for Wikipedia, drawn from a game as a list of moves and an optional FEN: a
-- viewer that steps through the moves, or a fixed diagram. HTML and TemplateStyles only: no image, no SVG and
-- no script of its own (an optional gadget adds the arrow keys). The stepping, the buttons and the box around
-- the board come from Module:BoardCommon.
--
--   {{#invoke:XiangqiViewer|main |iccs=h2e2 h9g7 h0g2 b9c7 }}
--   {{#invoke:XiangqiViewer|main |fen=4k4/9/9/9/9/9/9/9/4R4/3K5 w |controls=no }}
--
-- The moves are in the coordinate notation of ICCS: the file a to i from Red's left, the rank 0 to 9 from Red's
-- side, the square a piece leaves and the one it goes to: "h2e2" is the cannon that goes to the middle. Red
-- (uppercase in a FEN) moves first, from the bottom. Each move is checked as it is read: the piece is the
-- mover's and can go there as its kind moves (the general and the advisors stay in their palace, the elephant
-- does not cross the river and is stopped by a piece on its eye, the horse by one on its leg, the cannon needs
-- a screen to capture, a soldier goes sideways only after crossing the river), and no piece takes its own side's.
-- Check and the rule of the flying general are not checked: a record is a game that was played.
--
-- Parameters (all optional but one of iccs, page, fen):
--   iccs      the moves, separated by spaces (numbers like "1." are ignored). A "|" inside must be written {{!}}.
--   page      instead of iccs: the title of a page whose whole text is the moves.
--   fen       the position the moves start from, as in a FEN ("rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w"),
--             Red in uppercase; default: the start.
--   move      the position shown first: a number of moves (plies), 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are moves.
--   coords    yes/no: the files (a to i) and the ranks (0 to 9) around the board. Default no.
--   flip      yes/no: Black at the bottom. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 3em per file.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.txt). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many moves « and » skip, default 10; no: no « ».
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   captured  yes/no: the pieces taken, left (what Red took) and right (what Black took) of the buttons. Default yes.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play the game from the board (the rules are in the script).
--   info      yes/no: the lines above the board, default yes.
--   title, red, black, date, result   wikitext for the lines above the board (a list of moves has none).
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:XiangqiViewer/styles.css' }
local TILE = 3 -- default size of an intersection, in em of the viewer's text
local PAD = 0.5 -- the wood around the intersections, in tiles (as in the stylesheet)
local MARGIN = 1 -- more wood at the left and the bottom with coordinates
local FILES = 'abcdefghi'
local START = 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w'
local HAN = {
	K = '帥', A = '仕', B = '相', N = '傌', R = '俥', C = '炮', P = '兵',
	k = '將', a = '士', b = '象', n = '馬', r = '車', c = '砲', p = '卒',
}
local NAMES = { K = 'general', A = 'advisor', B = 'elephant', N = 'horse', R = 'chariot', C = 'cannon', P = 'soldier' }
local MSG = {
	name = 'XiangqiViewer',
	red = 'Red', black = 'Black',
	redToMove = 'Red to move', blackToMove = 'Black to move',
	board = 'Xiangqi board',
	count = '%s %d · %s %d',
	river = { '楚河', '漢界' },
}

---------------------------------------------------------------- the position

-- Squares are numbered 0 to 89 from the bottom left, as Red sees it: file a is 0 to 8, rank 0 is the first
-- row: square = rank * 9 + file. A piece is a letter: uppercase for Red, lowercase for Black.
local function owner( pc ) return pc:match( '%u' ) and 'r' or 'b' end
local function other( c ) return c == 'r' and 'b' or 'r' end
local function name( i ) return FILES:sub( i % 9 + 1, i % 9 + 1 ) .. math.floor( i / 9 ) end
local function parseSquare( s )
	local f, r = s:match( '^([a-i])([0-9])$' )
	if not f then return nil end
	return tonumber( r ) * 9 + FILES:find( f, 1, true ) - 1
end

local function parseFEN( fen )
	local rows, turn = fen:match( '^%s*(%S+)%s+([wbr])' )
	if not rows then return nil, 'FEN: "' .. fen:sub( 1, 40 ) .. '" is not a position' end
	local st = { board = {}, turn = turn == 'b' and 'b' or 'r' }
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

local function inPalace( i, color )
	local f, r = i % 9, math.floor( i / 9 )
	return f >= 3 and f <= 5 and ( color == 'r' and r <= 2 or r >= 7 )
end

local function count( board, a, b ) -- the pieces strictly between two squares on a line
	local df, dr = ( b % 9 ) - ( a % 9 ), math.floor( b / 9 ) - math.floor( a / 9 )
	local n = math.max( math.abs( df ), math.abs( dr ) )
	local sf, sr = df == 0 and 0 or df / math.abs( df ), dr == 0 and 0 or dr / math.abs( dr )
	local c = 0
	for k = 1, n - 1 do
		if board[ a + sr * k * 9 + sf * k ] then c = c + 1 end
	end
	return c
end

-- Can the piece on square a go to square b? ( The destination does not hold a piece of its own side. )
local function canGo( board, a, b )
	local pc = board[ a ]
	local me, kind = owner( pc ), pc:upper()
	local df, dr = ( b % 9 ) - ( a % 9 ), math.floor( b / 9 ) - math.floor( a / 9 )
	local adf, adr = math.abs( df ), math.abs( dr )
	local forward = me == 'r' and 1 or -1
	local fr = math.floor( a / 9 )
	if kind == 'K' then return adf + adr == 1 and inPalace( b, me ) end
	if kind == 'A' then return adf == 1 and adr == 1 and inPalace( b, me ) end
	if kind == 'B' then
		if adf ~= 2 or adr ~= 2 then return false end
		local rb = math.floor( b / 9 )
		if me == 'r' and rb > 4 or me == 'b' and rb < 5 then return false end -- not over the river
		return not board[ a + ( dr / 2 ) * 9 + df / 2 ] -- the eye
	end
	if kind == 'N' then
		if not ( adf == 1 and adr == 2 or adf == 2 and adr == 1 ) then return false end
		local leg = adr == 2 and ( a + ( dr / 2 ) * 9 ) or ( a + df / 2 )
		return not board[ leg ]
	end
	if kind == 'R' then return ( df == 0 or dr == 0 ) and count( board, a, b ) == 0 end
	if kind == 'C' then
		if df ~= 0 and dr ~= 0 then return false end
		local between = count( board, a, b )
		if board[ b ] then return between == 1 end
		return between == 0
	end
	-- a soldier: forward, and sideways once it has crossed the river
	if dr == forward and df == 0 then return true end
	local crossed = me == 'r' and fr >= 5 or me == 'b' and fr <= 4
	return crossed and dr == 0 and adf == 1
end

local function applyMove( st, text )
	local f, t = text:match( '^([a-i][0-9])%-?([a-i][0-9])$' )
	if not f then return nil, 'not a move' end
	local a, b = parseSquare( f ), parseSquare( t )
	local pc = st.board[ a ]
	if not pc then return nil, 'no piece on ' .. f end
	if owner( pc ) ~= st.turn then return nil, 'the piece on ' .. f .. ' is not ' .. ( st.turn == 'r' and "Red's" or "Black's" ) end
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
		local mark = st.turn == 'r' and '.' or '…'
		states[ #states + 1 ] = { pos = nxt, from = a, to = b, text = ( math.floor( ply / 2 ) + 1 ) .. mark .. ' ' .. esc( m ) }
		st = nxt
	end
	return states, #states
end

local function counts( pos )
	local n = { r = 0, b = 0 }
	for _, pc in pairs( pos.board ) do n[ owner( pc ) ] = n[ owner( pc ) ] + 1 end
	return n
end

local function describe( pos )
	local out = {}
	for _, color in ipairs( { 'r', 'b' } ) do
		local list = {}
		for _, kind in ipairs( { 'K', 'A', 'B', 'N', 'R', 'C', 'P' } ) do
			for i = 0, 89 do
				local pc = pos.board[ i ]
				if pc and owner( pc ) == color and pc:upper() == kind then list[ #list + 1 ] = kind .. name( i ) end
			end
		end
		out[ #out + 1 ] = ( color == 'r' and MSG.red or MSG.black ) .. ': ' .. table.concat( list, ', ' ) .. '.'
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
	return table.concat( rows, '/' ) .. ' ' .. ( pos.turn == 'b' and 'b' or 'w' )
end

local function build( args )
	local record
	if trim( args.iccs ) or trim( args[ 1 ] ) or trim( args.page ) then record = C.record( args, 'iccs' ) end
	if not record and not trim( args.fen ) then fail( 'no record: give iccs=, page= or fen=' ) end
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
		return '<span class="xv-p ' .. ( owner( pc ) == 'r' and 'xv-r' or 'xv-b' ) .. attr( classes, id ) ..
			' style="' .. xy( i ) .. '"><i>' .. HAN[ pc ] .. '</i></span>'
	end
	local boards, squares = {}, {}
	for s = 0, last do boards[ s ] = states[ s ].pos.board end
	for i = 0, 89 do squares[ #squares + 1 ] = i end

	local items = {}
	for s = 1, last do
		local st = states[ s ]
		for k, sq in ipairs( { st.from, st.to } ) do
			items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
				return '<span class="xv-h' .. ( k == 1 and ' xv-hf' or '' ) .. attr( classes, id ) .. ' style="' .. xy( sq ) .. '"></span>'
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

	-- the frame, the lines (the files break at the river, except the outer ones), the palaces, the river
	local grid = { '<span class="xv-fr"></span>' }
	for r = 1, 8 do grid[ #grid + 1 ] = '<span class="xv-l xv-lh" style="left:0em;top:' .. r .. 'em;width:8em"></span>' end
	for c = 1, 7 do
		grid[ #grid + 1 ] = '<span class="xv-l xv-lv" style="left:' .. c .. 'em;top:0em;height:4em"></span>' ..
			'<span class="xv-l xv-lv" style="left:' .. c .. 'em;top:5em;height:4em"></span>'
	end
	grid[ #grid + 1 ] = '<span class="xv-pa" style="left:3em;top:0em"></span><span class="xv-pa" style="left:3em;top:7em"></span>'
	grid[ #grid + 1 ] = '<span class="xv-w" style="left:1em;top:4.5em"><i>' .. MSG.river[ flip and 2 or 1 ] .. '</i></span>' ..
		'<span class="xv-w" style="left:5em;top:4.5em"><i>' .. MSG.river[ flip and 1 or 2 ] .. '</i></span>'
	if coords then
		for i = 0, 8 do
			local f = flip and 8 - i or i
			grid[ #grid + 1 ] = '<span class="xv-c xv-cf" style="left:' .. i .. 'em"><i>' .. FILES:sub( f + 1, f + 1 ) .. '</i></span>'
		end
		for i = 0, 9 do
			grid[ #grid + 1 ] = '<span class="xv-c xv-cr" style="top:' .. i .. 'em"><i>' .. ( flip and i or 9 - i ) .. '</i></span>'
		end
	end

	local function rest( s )
		local st = states[ s ]
		local left = st.text or ( st.pos.turn == 'r' and MSG.redToMove or MSG.blackToMove )
		local n = counts( st.pos )
		return C.status( left, string.format( MSG.count, MSG.red, n.r, MSG.black, n.b ) ) ..
			( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	-- the captured pieces, left and right of the buttons: what Red took and what Black took
	local flank
	if C.flag( args.captured, true ) then
		local function kind( pc ) return pc:upper() end
		local first = C.census( boards[ 0 ], owner, kind )
		local function took( now, side )
			return C.pill( C.lost( first, now, side, { 'R', 'N', 'B', 'A', 'C', 'P' } ), function( k, n )
				local pc = side == 'r' and k or k:lower()
				return '<i class="xv-cx ' .. ( side == 'r' and 'xv-cr' or 'xv-cb' ) .. '">' .. string.rep( HAN[ pc ], n ) .. '</i>'
			end, 1.1 )
		end
		flank = function( s )
			local now = C.census( boards[ s ], owner, kind )
			return took( now, 'b' ), took( now, 'r' )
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
			{ dot = 'red', name = trim( args.red ), label = MSG.red },
			{ dot = 'dark', name = trim( args.black ), label = MSG.black },
		}, meta, interactive and last or nil )
	end
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive, first = 'light' } ),
		download = C.download( args, record or trim( args.fen ), record and 'txt' or 'fen' ),
		need = need, game = 'xv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( 9 * TILE ) .. 'em' ), align = C.align( args ),
		wood = 9 + 2 * PAD + ( coords and MARGIN or 0 ), boardClass = coords and 'xv-xy' or nil,
		head = head, label = MSG.board, w = 9, h = 10, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parseFEN, p._parseMoves, p._replay, p._applyMove, p._START, p._canGo = parseFEN, parseMoves, replay, applyMove, START, canGo
return p
