-- Module:ChessViewer
-- A chess board for Wikipedia, drawn from a game in PGN or a position in FEN: a viewer that steps through
-- the moves, or a fixed diagram. HTML and TemplateStyles only: no image, no SVG and no script of its own
-- (an optional gadget adds the arrow keys). The stepping, the buttons and the box around the board come
-- from Module:BoardCommon.
--
--   {{#invoke:ChessViewer|main |pgn=[White "…"] … 1. e4 e5 2. Nf3 … }}
--   {{#invoke:ChessViewer|main |fen=6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1 |moves=1. Ra8# }}
--
-- The moves are checked as they are read, with the rules of chess (a move that is not legal is an error
-- that names it), so a record that shows is a game that could be played. Castling, en passant and
-- promotion are drawn; variations, NAGs ($1) and the comments of the record are read: { comments } are
-- shown under the board.
--
-- Parameters (all optional but one of pgn, page, fen):
--   pgn       the game in PGN, the first game of the text. A "|" inside it must be written {{!}};
--             <nowiki>...</nowiki> around it is fine.
--   page      instead of pgn: the title of a page whose whole text is the PGN.
--   fen       the position the moves start from (default: the FEN tag of the record, else the start).
--   moves     moves in SAN, instead of the record's (with fen, for a problem).
--   move      the position shown first: a half-move number, 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are moves.
--   coords    yes/no: the files and ranks, inside the squares. Default no.
--   flip      yes/no: Black at the bottom. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 3.2em per square.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.pgn). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many moves « and » skip, default 10; no: no « ».
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   captured  yes/no: the pieces taken, left (what White took) and right (what Black took) of the buttons. Default yes.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play the game from the board (the rules are in the script).
--   comments  yes/no: the record's comments under the board, default yes.
--   info      yes/no: the lines above the board, default yes.
--   title, white, black, date, result   wikitext that replaces what the record says.
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:ChessViewer/styles.css' }
local TILE = 3.2 -- default size of a square, in em of the viewer's text
local PAD = 0.15 -- the wood around the squares, in squares (as in the stylesheet)
local FILES = 'abcdefgh'
local START = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1'
-- text presentation (the selector \239\184\142 after the glyph): the black pawn is an emoji on some systems
local VS = '\239\184\142'
local GLYPH = { k = '\226\153\154', q = '\226\153\155', r = '\226\153\156', b = '\226\153\157', n = '\226\153\158', p = '\226\153\159' }
local NAME = { k = 'king', q = 'queen', r = 'rook', b = 'bishop', n = 'knight', p = 'pawn' }
local VALUE = { p = 1, n = 3, b = 3, r = 5, q = 9, k = 0 }
local MSG = {
	name = 'ChessViewer',
	white = 'White', black = 'Black',
	whiteToMove = 'White to move', blackToMove = 'Black to move',
	board = 'Chess board',
	won = '%s won', draw = 'Draw', unknown = 'Result unknown',
	ahead = '%s +%d',
}

---------------------------------------------------------------- the rules

local function colorOf( pc ) return pc:match( '%u' ) and 'w' or 'b' end
local function sqName( i ) return FILES:sub( i % 8 + 1, i % 8 + 1 ) .. ( math.floor( i / 8 ) + 1 ) end

-- the position as a FEN, for the script that lets the reader play (board-drag.js)
local function toFEN( pos )
	local rows = {}
	for r = 7, 0, -1 do
		local row, empty = {}, 0
		for f = 0, 7 do
			local pc = pos.board[ r * 8 + f ]
			if pc then
				if empty > 0 then row[ #row + 1 ] = empty; empty = 0 end
				row[ #row + 1 ] = pc
			else empty = empty + 1 end
		end
		if empty > 0 then row[ #row + 1 ] = empty end
		rows[ #rows + 1 ] = table.concat( row )
	end
	local castle = ( pos.castle.K and 'K' or '' ) .. ( pos.castle.Q and 'Q' or '' ) .. ( pos.castle.k and 'k' or '' ) .. ( pos.castle.q and 'q' or '' )
	return table.concat( rows, '/' ) .. ' ' .. pos.turn .. ' ' .. ( castle == '' and '-' or castle ) .. ' ' .. ( pos.ep and sqName( pos.ep ) or '-' )
end

local KNIGHT = { { 1, 2 }, { 2, 1 }, { 2, -1 }, { 1, -2 }, { -1, -2 }, { -2, -1 }, { -2, 1 }, { -1, 2 } }
local KING = { { 1, 0 }, { 1, 1 }, { 0, 1 }, { -1, 1 }, { -1, 0 }, { -1, -1 }, { 0, -1 }, { 1, -1 } }
local ROOK = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
local BISHOP = { { 1, 1 }, { -1, 1 }, { -1, -1 }, { 1, -1 } }

-- A position: board[ 0 .. 63 ] (a1 = 0, b1 = 1, ... h8 = 63) holds 'P', 'n'...; turn 'w' or 'b'; castle,
-- the set of rights 'K', 'Q', 'k', 'q'; ep, the square a pawn passed over, or nil; full, the move number.
local function parseFEN( fen )
	local rows, turn, castle, ep, _, full = fen:match( '^%s*(%S+)%s+([wb])%s+(%S+)%s+(%S+)%s*(%d*)%s*(%d*)' )
	if not rows then
		-- a FEN may leave out the clocks
		rows, turn, castle, ep = fen:match( '^%s*(%S+)%s+([wb])%s+(%S+)%s+(%S+)' )
		if not rows then
			rows, turn, castle = fen:match( '^%s*(%S+)%s+([wb])%s+(%S+)%s*$' )
			ep = '-'
		end
	end
	if not rows then return nil, 'FEN: "' .. fen:sub( 1, 40 ) .. '" is not a position' end
	local st = { board = {}, turn = turn, castle = {}, full = tonumber( full ) or 1 }
	local r = 7
	for row in ( rows .. '/' ):gmatch( '([^/]*)/' ) do
		if r < 0 then return nil, 'FEN: more than 8 ranks' end
		local f = 0
		for c in row:gmatch( '.' ) do
			if c:match( '%d' ) then f = f + tonumber( c )
			elseif c:match( '[pnbrqkPNBRQK]' ) then
				if f > 7 then return nil, 'FEN: a rank of more than 8 squares' end
				st.board[ r * 8 + f ] = c
				f = f + 1
			else return nil, 'FEN: "' .. c .. '" is not a piece' end
		end
		if f ~= 8 then return nil, 'FEN: a rank of ' .. f .. ' squares' end
		r = r - 1
	end
	if r ~= -1 then return nil, 'FEN: fewer than 8 ranks' end
	for c in castle:gmatch( '[KQkq]' ) do st.castle[ c ] = true end
	if ep ~= '-' and ep:match( '^[a-h][36]$' ) then
		st.ep = ( tonumber( ep:sub( 2 ) ) - 1 ) * 8 + FILES:find( ep:sub( 1, 1 ), 1, true ) - 1
	end
	local kings = { K = 0, k = 0 }
	for i = 0, 63 do
		local pc = st.board[ i ]
		if pc == 'K' or pc == 'k' then kings[ pc ] = kings[ pc ] + 1 end
	end
	if kings.K ~= 1 or kings.k ~= 1 then return nil, 'FEN: each side needs one king' end
	return st
end

local function attacked( b, sq, by )
	local f, r = sq % 8, math.floor( sq / 8 )
	local own = by == 'w'
	local function at( df, dr )
		local nf, nr = f + df, r + dr
		if nf < 0 or nf > 7 or nr < 0 or nr > 7 then return nil end
		return b[ nr * 8 + nf ]
	end
	local pawn = own and 'P' or 'p'
	if at( -1, own and -1 or 1 ) == pawn or at( 1, own and -1 or 1 ) == pawn then return true end
	local knight, king = own and 'N' or 'n', own and 'K' or 'k'
	for _, d in ipairs( KNIGHT ) do if at( d[ 1 ], d[ 2 ] ) == knight then return true end end
	for _, d in ipairs( KING ) do if at( d[ 1 ], d[ 2 ] ) == king then return true end end
	local function ray( dirs, a, q )
		for _, d in ipairs( dirs ) do
			local k = 1
			while true do
				local pc = at( d[ 1 ] * k, d[ 2 ] * k )
				if pc == nil and ( f + d[ 1 ] * k < 0 or f + d[ 1 ] * k > 7 or r + d[ 2 ] * k < 0 or r + d[ 2 ] * k > 7 ) then break end
				if pc then
					if pc == a or pc == q then return true end
					break
				end
				k = k + 1
			end
		end
		return false
	end
	local Q = own and 'Q' or 'q'
	return ray( ROOK, own and 'R' or 'r', Q ) or ray( BISHOP, own and 'B' or 'b', Q )
end

local function findKing( b, color )
	local k = color == 'w' and 'K' or 'k'
	for i = 0, 63 do if b[ i ] == k then return i end end
end

local function other( c ) return c == 'w' and 'b' or 'w' end

-- the moves a side may try, not yet checked for leaving its king attacked
local function pseudoMoves( st )
	local b, me, moves = st.board, st.turn, {}
	local function add( from, to, extra )
		local m = extra or {}
		m.from, m.to, m.piece = from, to, b[ from ]:lower()
		moves[ #moves + 1 ] = m
	end
	for i = 0, 63 do
		local pc = b[ i ]
		if pc and colorOf( pc ) == me then
			local f, r, t = i % 8, math.floor( i / 8 ), pc:lower()
			if t == 'p' then
				local dir, start, last = me == 'w' and 1 or -1, me == 'w' and 1 or 6, me == 'w' and 7 or 0
				local function push( to, extra )
					if math.floor( to / 8 ) == last then
						for _, pr in ipairs( { 'q', 'r', 'b', 'n' } ) do
							local m = { promo = pr }
							for k, v in pairs( extra or {} ) do m[ k ] = v end
							add( i, to, m )
						end
					else add( i, to, extra ) end
				end
				local one = ( r + dir ) * 8 + f
				if r + dir >= 0 and r + dir <= 7 and not b[ one ] then
					push( one )
					if r == start and not b[ one + dir * 8 ] then add( i, one + dir * 8, { double = one } ) end
				end
				for _, df in ipairs( { -1, 1 } ) do
					if f + df >= 0 and f + df <= 7 and r + dir >= 0 and r + dir <= 7 then
						local to = ( r + dir ) * 8 + f + df
						if b[ to ] and colorOf( b[ to ] ) ~= me then push( to, { capture = true } )
						elseif st.ep == to and not b[ to ] then add( i, to, { ep = true, capture = true } ) end
					end
				end
			elseif t == 'n' or t == 'k' then
				for _, d in ipairs( t == 'n' and KNIGHT or KING ) do
					local nf, nr = f + d[ 1 ], r + d[ 2 ]
					if nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 then
						local to = nr * 8 + nf
						if not b[ to ] then add( i, to ) elseif colorOf( b[ to ] ) ~= me then add( i, to, { capture = true } ) end
					end
				end
				if t == 'k' and not attacked( b, i, other( me ) ) then
					local base = me == 'w' and 0 or 56
					if i == base + 4 then
						local K, Q = me == 'w' and 'K' or 'k', me == 'w' and 'Q' or 'q'
						if st.castle[ K ] and b[ base + 7 ] == ( me == 'w' and 'R' or 'r' ) and not b[ base + 5 ] and not b[ base + 6 ]
							and not attacked( b, base + 5, other( me ) ) then
							add( i, base + 6, { castle = 'K' } )
						end
						if st.castle[ Q ] and b[ base ] == ( me == 'w' and 'R' or 'r' ) and not b[ base + 1 ] and not b[ base + 2 ]
							and not b[ base + 3 ] and not attacked( b, base + 3, other( me ) ) then
							add( i, base + 2, { castle = 'Q' } )
						end
					end
				end
			else
				local dirs = t == 'r' and ROOK or t == 'b' and BISHOP or nil
				for _, d in ipairs( dirs or KING ) do
					local nf, nr = f + d[ 1 ], r + d[ 2 ]
					while nf >= 0 and nf <= 7 and nr >= 0 and nr <= 7 do
						local to = nr * 8 + nf
						if b[ to ] then
							if colorOf( b[ to ] ) ~= me then add( i, to, { capture = true } ) end
							break
						end
						add( i, to )
						nf, nr = nf + d[ 1 ], nr + d[ 2 ]
					end
				end
			end
		end
	end
	return moves
end

local function make( st, m )
	local b = {}
	for i = 0, 63 do b[ i ] = st.board[ i ] end
	local me = st.turn
	local pc = b[ m.from ]
	b[ m.from ] = nil
	if m.ep then b[ math.floor( m.from / 8 ) * 8 + m.to % 8 ] = nil end
	b[ m.to ] = m.promo and ( me == 'w' and m.promo:upper() or m.promo ) or pc
	local castle = {}
	for k in pairs( st.castle ) do castle[ k ] = true end
	if m.castle then
		local base = me == 'w' and 0 or 56
		local rook = me == 'w' and 'R' or 'r'
		if m.castle == 'K' then b[ base + 7 ] = nil; b[ base + 5 ] = rook else b[ base ] = nil; b[ base + 3 ] = rook end
	end
	if m.piece == 'k' then
		castle[ me == 'w' and 'K' or 'k' ] = nil; castle[ me == 'w' and 'Q' or 'q' ] = nil
	end
	for _, sq in ipairs( { m.from, m.to } ) do
		if sq == 0 then castle.Q = nil elseif sq == 7 then castle.K = nil elseif sq == 56 then castle.q = nil elseif sq == 63 then castle.k = nil end
	end
	return { board = b, turn = other( me ), castle = castle, ep = m.double, full = st.full + ( me == 'b' and 1 or 0 ) }
end

local function inCheck( st, color )
	local k = findKing( st.board, color )
	return k ~= nil and attacked( st.board, k, other( color ) )
end

local function legalMoves( st )
	local out = {}
	for _, m in ipairs( pseudoMoves( st ) ) do
		if not inCheck( make( st, m ), st.turn ) then out[ #out + 1 ] = m end
	end
	return out
end

-- The move that a SAN token names, among the legal ones; or nil and why not.
local function readSAN( st, token )
	local s = token:gsub( '[+#!?]+$', '' )
	local legal = legalMoves( st )
	local base = st.turn == 'w' and 0 or 56
	if s:match( '^[O0]%-[O0]$' ) or s:match( '^[O0]%-[O0]%-[O0]$' ) then
		local side = #s == 3 and 'K' or 'Q'
		for _, m in ipairs( legal ) do if m.castle == side then return m end end
		return nil, 'castling is not legal'
	end
	local piece, ff, fr, cap, to, promo = s:match( '^([KQRBN]?)([a-h]?)([1-8]?)(x?)([a-h][1-8])=?([QRBNqrbn]?)$' )
	if not to then return nil, 'not a move' end
	if piece == '' then piece = 'P' end
	local tosq = ( tonumber( to:sub( 2 ) ) - 1 ) * 8 + FILES:find( to:sub( 1, 1 ), 1, true ) - 1
	local found
	for _, m in ipairs( legal ) do
		if m.piece == piece:lower() and m.to == tosq and not m.castle
			and ( promo == '' and not m.promo or promo ~= '' and m.promo == promo:lower() )
			and ( ff == '' or FILES:sub( m.from % 8 + 1, m.from % 8 + 1 ) == ff )
			and ( fr == '' or math.floor( m.from / 8 ) + 1 == tonumber( fr ) ) then
			if found then return nil, 'ambiguous' end
			found = m
		end
	end
	if not found then return nil, 'not legal here' end
	return found
end

---------------------------------------------------------------- PGN

-- tags, and the movetext as tokens: { move = 'Nf3' } or { comment = '...' }
local function parsePGN( text )
	text = text:gsub( '\r', '' )
	local tags = {}
	local rest = text
	rest = rest:gsub( '^%s*', '' )
	while rest:sub( 1, 1 ) == '[' do
		local name, value, after = rest:match( '^%[(%w+)%s+"(.-)"%s*%]%s*()' )
		if not name then break end
		tags[ name ] = value:gsub( '\\(["\\])', '%1' )
		rest = rest:sub( after )
	end
	local tokens, i, depth = {}, 1, 0
	local result
	while i <= #rest do
		local c = rest:sub( i, i )
		if c == '{' then
			local j = rest:find( '}', i, true ) or #rest + 1
			if depth == 0 then tokens[ #tokens + 1 ] = { comment = rest:sub( i + 1, j - 1 ):gsub( '%s+', ' ' ):match( '^%s*(.-)%s*$' ) } end
			i = j + 1
		elseif c == ';' then
			i = ( rest:find( '\n', i, true ) or #rest ) + 1
		elseif c == '(' then depth = depth + 1; i = i + 1
		elseif c == ')' then depth = math.max( 0, depth - 1 ); i = i + 1
		elseif c:match( '%s' ) then i = i + 1
		else
			local j = rest:find( '[%s{};()]', i + 1 ) or #rest + 1 -- from i + 1: a stray } is a word, not a stop
			local word = rest:sub( i, j - 1 )
			i = j
			if depth == 0 then
				if word == '1-0' or word == '0-1' or word == '1/2-1/2' or word == '*' then
					result = word
					break -- the end of the game (a second game would follow)
				elseif not word:match( '^%$%d+$' ) then
					word = word:gsub( '^%d+%.*', '' )
					if word ~= '' and word ~= '.' and not word:match( '^%.+$' ) then tokens[ #tokens + 1 ] = { move = word } end
				end
			end
		end
	end
	return tags, tokens, result
end

---------------------------------------------------------------- the game

-- states[ 0 .. last ]: { pos, move (the move made to get here), text (its SAN with the number), comment }
local function replay( start, tokens )
	local states = { [ 0 ] = { pos = start } }
	local st = start
	for _, t in ipairs( tokens ) do
		if t.comment then
			local s = states[ #states ]
			s.comment = s.comment and ( s.comment .. '\n' .. t.comment ) or t.comment
		else
			local m, why = readSAN( st, t.move )
			if not m then fail( string.format( 'move %d (%s): %s', #states + 1, t.move, why ) ) end
			local nxt = make( st, m )
			local suffix = ''
			if inCheck( nxt, nxt.turn ) then suffix = #legalMoves( nxt ) == 0 and '#' or '+' end
			local san = t.move:gsub( '[+#!?]+$', '' ) .. suffix
			local number = st.turn == 'w' and ( st.full .. '.' ) or ( st.full .. '\226\128\166' )
			states[ #states + 1 ] = { pos = nxt, move = m, text = number .. ' ' .. esc( san ), check = suffix ~= '' }
			st = nxt
		end
	end
	return states, #states
end

local function material( pos )
	local sum = { w = 0, b = 0 }
	for i = 0, 63 do
		local pc = pos.board[ i ]
		if pc then sum[ colorOf( pc ) ] = sum[ colorOf( pc ) ] + VALUE[ pc:lower() ] end
	end
	return sum.w - sum.b
end

local function describe( pos )
	local out = {}
	for _, color in ipairs( { 'w', 'b' } ) do
		local list = {}
		for _, t in ipairs( { 'k', 'q', 'r', 'b', 'n', 'p' } ) do
			for i = 0, 63 do
				local pc = pos.board[ i ]
				if pc and colorOf( pc ) == color and pc:lower() == t then
					list[ #list + 1 ] = ( t == 'p' and '' or t:upper() ) .. sqName( i )
				end
			end
		end
		out[ #out + 1 ] = ( color == 'w' and MSG.white or MSG.black ) .. ': ' .. table.concat( list, ', ' ) .. '.'
	end
	return table.concat( out, ' ' )
end

local function resultText( re )
	re = trim( re )
	if not re or re == '*' then return nil end
	if re == '1-0' then return string.format( MSG.won, MSG.white ) end
	if re == '0-1' then return string.format( MSG.won, MSG.black ) end
	if re == '1/2-1/2' then return MSG.draw end
	return esc( re )
end

---------------------------------------------------------------- drawing

local function header( tags, args, plies )
	local function player( key, elo )
		local given = trim( args[ key ] )
		if given then return given end
		local name = trim( tags[ key == 'white' and 'White' or 'Black' ] )
		if not name or name == '?' then return nil end
		local rating = trim( tags[ elo ] )
		return esc( name ) .. ( ( rating and rating ~= '?' ) and ( ' ' .. esc( rating ) ) or '' )
	end
	local title = trim( args.title )
	if not title then
		local ev = trim( tags.Event )
		if ev and ev ~= '?' then
			local round = trim( tags.Round )
			title = esc( ev ) .. ( ( round and round ~= '?' and round ~= '-' ) and ( ', ' .. esc( round ) ) or '' )
		end
	end
	local meta = {}
	local date = trim( args.date )
	if not date and trim( tags.Date ) then
		-- 1858.??.?? is the year only
		local d = tags.Date:gsub( '%.%?%?', '' ):gsub( '%.', '-' )
		if d ~= '????' and not d:find( '^%?' ) then date = esc( d ) end
	end
	if date then meta[ #meta + 1 ] = date end
	local result = trim( args.result ) or resultText( tags.Result )
	if result then meta[ #meta + 1 ] = result end
	local moves = plies and math.ceil( plies / 2 ) or nil
	return C.header( title, {
		{ dot = 'light', name = player( 'white', 'WhiteElo' ), label = MSG.white },
		{ dot = 'dark', name = player( 'black', 'BlackElo' ), label = MSG.black },
	}, meta, moves )
end

local function build( args )
	local text, tags, tokens, startFen = nil, {}, {}, nil
	local hasRecord = trim( args.pgn ) or trim( args[ 1 ] ) or trim( args.page )
	if hasRecord then
		text = C.record( args, 'pgn' )
		tags, tokens = parsePGN( text )
	end
	if not hasRecord and not trim( args.fen ) then fail( 'no record: give pgn=, page= or fen=' ) end
	startFen = trim( args.fen ) or trim( tags.FEN ) or START
	if trim( args.moves ) then
		local moves = trim( args.moves )
		if moves:find( '\127', 1, true ) then moves = mw.text.decode( mw.text.unstripNoWiki( moves ) ) end
		local _, t = parsePGN( moves )
		tokens = t
	end
	local start, err = parseFEN( startFen )
	if not start then fail( err ) end
	local states, plies = replay( start, tokens )
	local last = #states
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = C.findState( args.move, last, interactive and '0' or 'end' )
	local flip = C.flag( args.flip, false )
	local coords = C.flag( args.coords, false )
	local gid = C.makeId( args )

	local squares, boards = {}, {}
	for s = 0, last do boards[ s ] = states[ s ].pos.board end
	for i = 0, 63 do squares[ #squares + 1 ] = i end
	local function xy( i )
		local f, r = i % 8, math.floor( i / 8 )
		return 'left:' .. ( flip and 7 - f or f ) .. 'em;top:' .. ( flip and r or 7 - r ) .. 'em'
	end
	local function drawPiece( i, pc, classes, id )
		return '<span class="cv-p cv-' .. colorOf( pc ) .. classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) ..
			' style="' .. xy( i ) .. '"><i>' .. GLYPH[ pc:lower() ] .. VS .. '</i></span>'
	end
	local items = {}
	-- under the pieces: the squares of the last move, and the king in check
	for s = 1, last do
		local m = states[ s ].move
		if m then
			for _, sq in ipairs( { m.from, m.to } ) do
				items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
					return '<span class="cv-h' .. classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) .. ' style="' .. xy( sq ) .. '"></span>'
				end }
			end
			local pos = states[ s ].pos
			if states[ s ].check then
				local k = findKing( pos.board, pos.turn )
				items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
					return '<span class="cv-k' .. classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) .. ' style="' .. xy( k ) .. '"></span>'
				end }
			end
		end
	end
	local pieceItems = C.itemsFromBoards( boards, last, squares, drawPiece )
	for _, it in ipairs( pieceItems ) do items[ #items + 1 ] = it end
	-- the positions and the pieces for the script that lets the reader play (board-drag.js): play=no leaves them out
	local pal = ''
	if C.flag( args.play, true ) then
		local payloads = {}
		for s = 0, last do payloads[ s ] = toFEN( states[ s ].pos ) end
		for _, it in ipairs( C.playItems( payloads, last ) ) do items[ #items + 1 ] = it end
		local entries = {}
		for _, pc in ipairs( { 'K', 'Q', 'R', 'B', 'N', 'P', 'k', 'q', 'r', 'b', 'n', 'p' } ) do entries[ #entries + 1 ] = { pc, ( drawPiece( 0, pc, '', nil ) ) } end
		pal = C.palette( flip, entries )
	end

	-- the dark squares, then the coordinates
	local grid = {}
	for i = 0, 63 do
		if ( i % 8 + math.floor( i / 8 ) ) % 2 == 0 then grid[ #grid + 1 ] = '<span class="cv-d" style="' .. xy( i ) .. '"></span>' end
	end
	if coords then
		for i = 0, 7 do
			local file, rank = flip and 7 - i or i, flip and i or 7 - i
			-- the file at the bottom of the board, the rank at the left: in the colour of the other square
			grid[ #grid + 1 ] = '<span class="cv-c cv-cf' .. ( ( i + ( flip and 1 or 0 ) ) % 2 == 1 and ' cv-cl' or '' ) .. '" style="left:' .. i ..
				'em;top:7em"><i>' .. FILES:sub( file + 1, file + 1 ) .. '</i></span>'
			grid[ #grid + 1 ] = '<span class="cv-c cv-cr' .. ( rank % 2 == 1 and ' cv-cl' or '' ) .. '" style="left:0em;top:' .. i .. 'em"><i>' .. ( rank + 1 ) .. '</i></span>'
		end
	end

	local hasComments = false
	for s = 0, last do if states[ s ].comment then hasComments = true end end
	local showComments = hasComments and C.flag( args.comments, true )
	local function rest( s )
		local st = states[ s ]
		local left = st.text -- no 'to move': the board shows whose turn it is (the text is a result, a check)
		local ahead = material( st.pos )
		local right = ahead ~= 0 and string.format( MSG.ahead, ahead > 0 and MSG.white or MSG.black, math.abs( ahead ) ) or ''
		return C.status( left, right ) .. ( showComments and C.comment( st.comment ) or '' ) ..
			( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	-- the captured pieces, left and right of the buttons: what White took (Black's pieces missing) and what Black took
	local flank
	if C.flag( args.captured, true ) then
		local function kind( pc ) return pc:lower() end
		local first = C.census( boards[ 0 ], colorOf, kind )
		local function took( now, side )
			local spare = 0 -- the pawns that promoted were not taken
			for _, k in ipairs( { 'q', 'r', 'b', 'n' } ) do
				spare = spare + math.max( 0, ( now[ side ] and now[ side ][ k ] or 0 ) - ( first[ side ] and first[ side ][ k ] or 0 ) )
			end
			return C.pill( C.lost( first, now, side, { 'q', 'r', 'b', 'n', 'p' }, { p = spare } ), function( k, n )
				local g = GLYPH[ k ] .. VS
				local cell = '<i class="cv-cx cv-' .. side .. '">' .. g .. '</i>'
				return '<i class="cv-cx cv-g cv-' .. side .. '">' .. g .. '</i>' .. string.rep( cell, n - 1 )
			end, 0.55 )
		end
		flank = function( s )
			local now = C.census( boards[ s ], colorOf, kind )
			return took( now, 'b' ), took( now, 'w' )
		end
	end

	local navs, below, layers, need = nil, nil, nil
	if interactive then
		layers, navs, need = C.stepper( { gid = gid, last = last, start = s0, items = items, rest = rest, jump = C.jump( args ), flank = flank } )
	else
		layers = C.fixed( items, s0 )
		below = ''
	end
	local width = C.width( args ) or ( num( 8 * TILE ) .. 'em' )
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive, first = 'light', label = function( s ) local m = states[ s ].move; return m and ( sqName( m.from ) .. sqName( m.to ) .. ( m.promo or '' ) ) or nil end } ),
		download = C.download( args, text or trim( args.fen ), text and 'pgn' or 'fen' ),
		need = need, game = 'cv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = width, align = C.align( args ), wood = 8 + 2 * PAD,
		head = C.flag( args.info, true ) and header( tags, args, interactive and plies or nil ) or '',
		label = MSG.board, w = 8, h = 8, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parseFEN, p._parsePGN, p._replay, p._legalMoves, p._make = parseFEN, parsePGN, replay, legalMoves, make
return p
