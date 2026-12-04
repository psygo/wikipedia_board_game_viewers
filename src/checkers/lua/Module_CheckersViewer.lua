-- Module:CheckersViewer
-- A checkers (English draughts, 8×8) board for Wikipedia, drawn from a game in PDN or a position: a viewer
-- that steps through the moves, or a fixed diagram. HTML and TemplateStyles only: no image, no SVG and no
-- script of its own (an optional gadget adds the arrow keys). The stepping, the buttons and the box around
-- the board come from Module:BoardCommon.
--
--   {{#invoke:CheckersViewer|main |pdn=[Black "…"] … 1. 11-15 23-19 2. 8-11 22-17 … }}
--   {{#invoke:CheckersViewer|main |fen=B:W18,24,27,28,K10:B12,16,20,K22 |controls=no }}
--
-- The squares are numbered 1 to 32, from Black's side (square 1 is at the top, next to the left corner), as
-- in PDN: a step is "11-15", a capture "22x18", a multiple capture lists every landing square, "22x15x8".
-- Black moves first. Every move is checked as it is read: the piece is the mover's, a man steps forward, a
-- king both ways, every jump goes over an enemy piece onto an empty square. The rule that a capture must be
-- made is not checked (a record is a game that was played).
--
-- Parameters (all optional but one of pdn, page, fen):
--   pdn       the game in PDN, the first game of the text. A "|" inside it must be written {{!}};
--             <nowiki>...</nowiki> around it is fine.
--   page      instead of pdn: the title of a page whose whole text is the PDN.
--   fen       the position the moves start from, "B:W18,24,K10:B12,16" (the side to move, then the white and
--             the black pieces, K for a king); default: the record's FEN tag, else the start.
--   moves     moves, instead of the record's (with fen, for a problem).
--   move      the position shown first: a number of moves (plies), 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are moves.
--   coords    yes/no: the numbers of the squares, inside them. Default no.
--   flip      yes/no: White at the top. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 3.2em per square.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.pdn). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many moves « and » skip, default 10; no: no « ».
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play the game from the board (the rules are in the script).
--   comments  yes/no: the record's comments under the board, default yes.
--   info      yes/no: the lines above the board, default yes.
--   title, black, white, date, result   wikitext that replaces what the record says.
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:CheckersViewer/styles.css' }
local TILE = 3.2 -- default size of a square, in em of the viewer's text
local PAD = 0.15 -- the wood around the squares, in squares (as in the stylesheet)
local START = 'B:W21,22,23,24,25,26,27,28,29,30,31,32:B1,2,3,4,5,6,7,8,9,10,11,12'
local MSG = {
	name = 'CheckersViewer',
	black = 'Black', white = 'White',
	blackToMove = 'Black to move', whiteToMove = 'White to move',
	board = 'Checkers board',
	won = '%s won', draw = 'Draw',
	count = '%s %d · %s %d',
	man = 'man', king = 'king',
}

---------------------------------------------------------------- the squares

-- Square n (1 to 32): the column and the row (0 at the top, Black's side) of a dark square. Row 0 has
-- its squares on columns 1, 3, 5, 7; the next row on 0, 2, 4, 6; and so on.
local function colRow( n )
	local row = math.floor( ( n - 1 ) / 4 )
	local idx = ( n - 1 ) % 4
	return ( row % 2 == 0 ) and ( 2 * idx + 1 ) or ( 2 * idx ), row
end
local function squareAt( col, row )
	if col < 0 or col > 7 or row < 0 or row > 7 or ( col + row ) % 2 == 0 then return nil end
	return row * 4 + math.floor( col / 2 ) + 1
end

---------------------------------------------------------------- the rules

local function other( c ) return c == 'b' and 'w' or 'b' end
local function colorOf( pc ) return pc:lower() end

-- "B:W18,24,K10:B12,16": the side to move, then the white and the black pieces in either order
local function parseFEN( fen )
	local st = { board = {} }
	local parts = {}
	for part in ( fen:gsub( '%.%s*$', '' ) .. ':' ):gmatch( '([^:]*):' ) do parts[ #parts + 1 ] = part:gsub( '%s', '' ) end
	local turn = parts[ 1 ]
	if turn ~= 'B' and turn ~= 'W' then return nil, 'FEN: starts with B or W (the side to move)' end
	st.turn = turn:lower()
	for i = 2, #parts do
		local color = parts[ i ]:sub( 1, 1 )
		if color ~= 'B' and color ~= 'W' then return nil, 'FEN: "' .. parts[ i ]:sub( 1, 12 ) .. '" is not a list of pieces' end
		for item in ( parts[ i ]:sub( 2 ) .. ',' ):gmatch( '([^,]*),' ) do
			if item ~= '' then
				local king, n = item:match( '^(K?)(%d+)$' )
				n = tonumber( n )
				if not n or n < 1 or n > 32 then return nil, 'FEN: "' .. item .. '" is not a square (1 to 32)' end
				if st.board[ n ] then return nil, 'FEN: square ' .. n .. ' twice' end
				local c = color:lower()
				st.board[ n ] = king == 'K' and c:upper() or c
			end
		end
	end
	return st
end

-- the position as "B:W21,K22:B1,2", for the script that lets the reader play (board-drag.js)
local function toFEN( pos )
	local lists = { w = {}, b = {} }
	for n = 1, 32 do
		local pc = pos.board[ n ]
		if pc then
			local l = lists[ pc:lower() ]
			l[ #l + 1 ] = ( pc:match( '%u' ) and 'K' or '' ) .. n
		end
	end
	return pos.turn:upper() .. ':W' .. table.concat( lists.w, ',' ) .. ':B' .. table.concat( lists.b, ',' )
end

local function copy( board )
	local b = {}
	for n = 1, 32 do b[ n ] = board[ n ] end
	return b
end

-- A move as text: "11-15", "22x18", "22x15x8". Returns the new position and the last square, or nil and why.
local function applyMove( st, text )
	local squares, seps = {}, {}
	local first, rest = text:match( '^(%d+)(.*)$' )
	if not first then return nil, 'not a move' end
	squares[ 1 ] = tonumber( first )
	for sep, n in rest:gmatch( '([-x:])(%d+)' ) do
		squares[ #squares + 1 ] = tonumber( n )
		seps[ #seps + 1 ] = sep == '-' and '-' or 'x'
	end
	if #squares < 2 or rest:gsub( '[-x:]%d+', '' ) ~= '' then return nil, 'not a move' end
	for _, n in ipairs( squares ) do
		if n < 1 or n > 32 then return nil, 'square ' .. n .. ' does not exist' end
	end
	local board = copy( st.board )
	local from = squares[ 1 ]
	local pc = board[ from ]
	if not pc or colorOf( pc ) ~= st.turn then return nil, 'no ' .. ( st.turn == 'b' and 'black' or 'white' ) .. ' piece on square ' .. from end
	local king = pc:match( '%u' ) ~= nil
	board[ from ] = nil
	if seps[ 1 ] == '-' and #squares ~= 2 then return nil, 'a step is one move' end
	local at = from
	for i = 2, #squares do
		local c1, r1 = colRow( at )
		local c2, r2 = colRow( squares[ i ] )
		local dc, dr = c2 - c1, r2 - r1
		if board[ squares[ i ] ] then return nil, 'square ' .. squares[ i ] .. ' is not empty' end
		local forward = st.turn == 'b' and 1 or -1
		if not king and dr * forward <= 0 then return nil, 'a man does not move backwards' end
		if seps[ i - 1 ] == '-' then
			if math.abs( dc ) ~= 1 or math.abs( dr ) ~= 1 then return nil, 'a step goes to the next square' end
		else
			if math.abs( dc ) ~= 2 or math.abs( dr ) ~= 2 then return nil, 'a jump goes over a piece to the second square' end
			local mid = squareAt( c1 + dc / 2, r1 + dr / 2 )
			if not board[ mid ] or colorOf( board[ mid ] ) == st.turn then return nil, 'no piece to capture on square ' .. mid end
			board[ mid ] = nil
		end
		at = squares[ i ]
	end
	local _, row = colRow( at )
	if not king and row == ( st.turn == 'b' and 7 or 0 ) then king = true end
	board[ at ] = king and st.turn:upper() or st.turn
	return { board = board, turn = other( st.turn ) }, at, from
end

---------------------------------------------------------------- PDN

local function parsePDN( text )
	text = text:gsub( '\r', '' )
	local tags = {}
	local rest = text:gsub( '^%s*', '' )
	while rest:sub( 1, 1 ) == '[' do
		local name, value, after = rest:match( '^%[(%w+)%s+"(.-)"%s*%]%s*()' )
		if not name then break end
		tags[ name ] = value
		rest = rest:sub( after )
	end
	local tokens, i, depth, result = {}, 1, 0, nil
	while i <= #rest do
		local c = rest:sub( i, i )
		if c == '{' then
			local j = rest:find( '}', i, true ) or #rest + 1
			if depth == 0 then tokens[ #tokens + 1 ] = { comment = rest:sub( i + 1, j - 1 ):gsub( '%s+', ' ' ):match( '^%s*(.-)%s*$' ) } end
			i = j + 1
		elseif c == '(' then depth = depth + 1; i = i + 1
		elseif c == ')' then depth = math.max( 0, depth - 1 ); i = i + 1
		elseif c:match( '%s' ) then i = i + 1
		else
			local j = rest:find( '[%s{}()]', i + 1 ) or #rest + 1 -- from i + 1: a stray } is a word, not a stop
			local word = rest:sub( i, j - 1 )
			i = j
			if depth == 0 then
				if word == '1-0' or word == '0-1' or word == '1/2-1/2' or word == '*' or word == '2-0' or word == '0-2' then
					result = word
					break
				end
				word = word:gsub( '^%d+%.+', '' ) -- the number of the move, 12.
				if word ~= '' and word:match( '%d' ) then tokens[ #tokens + 1 ] = { move = word } end
			end
		end
	end
	return tags, tokens, result
end

local function replay( start, tokens )
	local states = { [ 0 ] = { pos = start } }
	local st = start
	for _, t in ipairs( tokens ) do
		if t.comment then
			local s = states[ #states ]
			s.comment = s.comment and ( s.comment .. '\n' .. t.comment ) or t.comment
		else
			local nxt, at, from = applyMove( st, t.move )
			if not nxt then fail( string.format( 'move %d (%s): %s', #states + 1, t.move, at ) ) end
			local ply = #states
			local number = math.floor( ply / 2 ) + 1
			local mark = st.turn == 'b' and '.' or '\226\128\166'
			states[ #states + 1 ] = { pos = nxt, text = number .. mark .. ' ' .. esc( t.move:gsub( ':', 'x' ) ), from = from, to = at }
			st = nxt
		end
	end
	return states, #states
end

local function counts( pos )
	local n = { b = 0, w = 0 }
	for i = 1, 32 do
		local pc = pos.board[ i ]
		if pc then n[ colorOf( pc ) ] = n[ colorOf( pc ) ] + 1 end
	end
	return n
end

local function describe( pos )
	local out = {}
	for _, color in ipairs( { 'b', 'w' } ) do
		local list = {}
		for i = 1, 32 do
			local pc = pos.board[ i ]
			if pc and colorOf( pc ) == color then list[ #list + 1 ] = ( pc:match( '%u' ) and 'K' or '' ) .. i end
		end
		out[ #out + 1 ] = ( color == 'b' and MSG.black or MSG.white ) .. ': ' .. ( #list > 0 and table.concat( list, ', ' ) or '-' ) .. '.'
	end
	return table.concat( out, ' ' )
end

---------------------------------------------------------------- drawing

local function resultText( re )
	re = trim( re )
	if not re or re == '*' then return nil end
	if re == '1-0' or re == '2-0' then return string.format( MSG.won, MSG.black ) end
	if re == '0-1' or re == '0-2' then return string.format( MSG.won, MSG.white ) end
	if re == '1/2-1/2' then return MSG.draw end
	return esc( re )
end

local function header( tags, args, plies )
	local function player( key, tag )
		local given = trim( args[ key ] )
		if given then return given end
		local name = trim( tags[ tag ] )
		if not name or name == '?' then return nil end
		return esc( name )
	end
	local title = trim( args.title )
	if not title then
		local ev = trim( tags.Event )
		if ev and ev ~= '?' then title = esc( ev ) end
	end
	local meta = {}
	local date = trim( args.date )
	if not date and trim( tags.Date ) then
		local d = tags.Date:gsub( '%.%?%?', '' ):gsub( '%.', '-' )
		if d ~= '????' and not d:find( '^%?' ) then date = esc( d ) end
	end
	if date then meta[ #meta + 1 ] = date end
	local result = trim( args.result ) or resultText( tags.Result )
	if result then meta[ #meta + 1 ] = result end
	return C.header( title, {
		{ dot = 'dark', name = player( 'black', 'Black' ), label = MSG.black },
		{ dot = 'light', name = player( 'white', 'White' ), label = MSG.white },
	}, meta, plies )
end

local function build( args )
	local tags, tokens, text = {}, {}, nil
	local hasRecord = trim( args.pdn ) or trim( args[ 1 ] ) or trim( args.page )
	if hasRecord then text = C.record( args, 'pdn' ); tags, tokens = parsePDN( text ) end
	if not hasRecord and not trim( args.fen ) then fail( 'no record: give pdn=, page= or fen=' ) end
	local start, err = parseFEN( trim( args.fen ) or trim( tags.FEN ) or START )
	if not start then fail( err ) end
	if trim( args.moves ) then
		local moves = trim( args.moves )
		if moves:find( '\127', 1, true ) then moves = mw.text.decode( mw.text.unstripNoWiki( moves ) ) end
		local _, t = parsePDN( moves )
		tokens = t
	end
	local states, last = replay( start, tokens )
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = C.findState( args.move, last, interactive and '0' or 'end' )
	local flip = C.flag( args.flip, false )
	local coords = C.flag( args.coords, false )
	local gid = C.makeId( args )

	local function xy( n )
		local col, row = colRow( n )
		return 'left:' .. ( flip and 7 - col or col ) .. 'em;top:' .. ( flip and 7 - row or row ) .. 'em'
	end
	local function attr( classes, id ) return classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) end
	local function drawPiece( n, pc, classes, id )
		return '<span class="dv-p dv-' .. colorOf( pc ) .. ( pc:match( '%u' ) and ' dv-k' or '' ) .. attr( classes, id ) ..
			' style="' .. xy( n ) .. '"></span>'
	end
	local boards, squares = {}, {}
	for s = 0, last do boards[ s ] = states[ s ].pos.board end
	for n = 1, 32 do squares[ #squares + 1 ] = n end

	local items = {}
	for s = 1, last do
		for _, sq in ipairs( { states[ s ].from, states[ s ].to } ) do
			items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
				return '<span class="dv-h' .. attr( classes, id ) .. ' style="' .. xy( sq ) .. '"></span>'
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
		for _, pc in ipairs( { 'b', 'B', 'w', 'W' } ) do entries[ #entries + 1 ] = { pc, ( drawPiece( 1, pc, '', nil ) ) } end
		pal = C.palette( flip, entries )
	end

	-- the dark squares, with their numbers when asked
	local grid = {}
	for n = 1, 32 do
		grid[ #grid + 1 ] = '<span class="dv-d" style="' .. xy( n ) .. '">' .. ( coords and ( '<i>' .. n .. '</i>' ) or '' ) .. '</span>'
	end

	local hasComments = false
	for s = 0, last do if states[ s ].comment then hasComments = true end end
	local showComments = hasComments and C.flag( args.comments, true )
	local function rest( s )
		local st = states[ s ]
		local left = st.text or ( st.pos.turn == 'b' and MSG.blackToMove or MSG.whiteToMove )
		local n = counts( st.pos )
		return C.status( left, string.format( MSG.count, MSG.black, n.b, MSG.white, n.w ) ) ..
			( showComments and C.comment( st.comment ) or '' ) .. ( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	local navs, below, layers
	if interactive then
		layers, navs = C.stepper( { gid = gid, last = last, start = s0, items = items, rest = rest, jump = C.jump( args ) } )
	else
		layers, below = C.fixed( items, s0 ), ''
	end
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive, first = 'dark' } ),
		download = C.download( args, text or trim( args.fen ), text and 'pdn' or 'fen' ),
		game = 'dv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( 8 * TILE ) .. 'em' ), align = C.align( args ), wood = 8 + 2 * PAD,
		head = C.flag( args.info, true ) and header( tags, args, interactive and last or nil ) or '',
		label = MSG.board, w = 8, h = 8, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parseFEN, p._parsePDN, p._replay, p._applyMove, p._colRow, p._squareAt = parseFEN, parsePDN, replay, applyMove, colRow, squareAt
p._START = START
return p
