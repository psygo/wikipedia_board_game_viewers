-- Module:GobanViewer
-- A Go board for Wikipedia, drawn from an SGF game record: a game viewer that steps through the moves,
-- or a fixed diagram. HTML and TemplateStyles only: no image, no SVG, and no script of its own (an
-- optional gadget, MediaWiki:Gadget-GobanViewer.js, adds the arrow keys).
--
--   {{#invoke:GobanViewer|main |sgf=(;SZ[19]PB[...];B[pd];W[dp]...) }}
--   {{#invoke:GobanViewer|main |page=Some page holding the SGF |move=end |controls=no |numbers=yes }}
--
-- Stepping through the moves uses MediaWiki's own collapsible elements (jquery.makeCollapsible, which
-- core loads on any page with the class mw-collapsible): every stone that comes or goes, and every
-- move's caption, is a "custom collapsible", and the next/previous buttons are "custom togglers" that
-- list exactly the elements that change between two positions. The buttons are ⏮ « ‹ n › » ⏭ and #
-- (move numbers); ⏮ ⏭ and « » only when their size allows (see jump). Without JavaScript the reader
-- sees the starting position and no buttons.
--
-- Parameters (all optional but one of sgf/page):
--   sgf       the SGF text. A "|" inside it must be written {{!}}; <nowiki>...</nowiki> around it is fine.
--   page      instead of sgf: the title of a page whose whole text is the SGF (a <pre> or <nowiki>
--             around it is dropped). Best for long records: the text is read raw, no wikitext rules.
--   game      which game of a collection, default 1.
--   move      the position shown first: a move number, 0 (before the first move) or "end".
--             Default 0 with controls, "end" without.
--   controls  yes/no: the buttons. Default yes when the record has moves.
--   numbers   yes/no. With controls: whether move numbers start shown (the # button switches them).
--             Without: a numbered figure, as in books: the position before move `from`, then every move
--             up to `move` with its number; a move on a point already used is listed under the board
--             ("12 at 7").
--   from      first numbered move of a figure, default 1.
--   coords    yes/no: coordinates (A–T, 1–19) on the left and bottom. Default no.
--   region    part of the board, as two corners: "A19:K10" (board coordinates) or "aa:jj" (SGF points).
--             Default: the record's VW property, else the whole board.
--   width     the size of the viewer: e.g. 30em, 420px (or just 420) or 100%. Default: 2.1em per
--             intersection. Never wider than the column. size is the same parameter.
--   align     none (default), left, right or center.
--   download  yes/no: the record as given is kept in the page (data-record) and, with the optional script goban-keys.js, a button saves it as a .sgf file. Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script goban-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   toolbar   yes/no: the second row of buttons, under those that step: the # button (move numbers), and with the optional script goban-keys.js the Pass button and the loop arrow back to the record. Needs the buttons. Default yes.
--   frame     yes/no: a frame like an image thumbnail's (border, padding, background) around the board and its caption. Default no.
--   sound     yes/no: a short sound for each move (a lower one when stones are taken), made by the optional script board-animate.js. Default no.
--   jump      how many moves « and » skip, default 10; no: no « ». The buttons ⏮ ⏭ (first and last
--             move) and « » cost bytes on every move, ⏮ ⏭ more as the game goes on: a board gets
--             both when it stays within 200,000 bytes, else only « », else neither (see Docs.md).
--             A number given here keeps « » whatever their size.
--   comments  yes/no: the record's comments (C) under the board, default yes.
--   play      play=no leaves out what the optional script goban-keys.js needs to let the reader play on from the board
--             (the size of the board and who plays next).
--   autoplay  a number of times, 1 to 9: with the optional script goban-keys.js the game plays by itself from the first
--             move to the last, so many times, and stops with a button to play it again (nothing plays for readers
--             who prefer reduced motion, who get the button). Only with the buttons. Default: no.
--   delay     milliseconds between the moves of autoplay, 200 to 5000, default 700.
--   info      yes/no: the players line above the board, default yes.
--   title, black, white, date, result   wikitext that replaces what the record says (GN or EV+RO,
--             PB+BR, PW+WR, DT, RE): e.g. black=[[Honinbo Shusaku]].
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local SGF = require( 'Module:SGF' )

local p = {}

local STYLES = 'Module:GobanViewer/styles.css'
local LETTERS = 'ABCDEFGHJKLMNOPQRSTUVWXYZ' -- board coordinates skip I
local TILE = 2.1 -- default size of an intersection, in em of the viewer's text
-- the wood around the grid, in intersections: past the tiles of the outer lines, and on a cut side
-- (region), where the lines run on to the edge of their tiles
local PAD, CUT = 0.125, 0.625
local JUMP = 10 -- moves skipped by « and »
local BUDGET = 200000 -- bytes of a board with ⏮ ⏭ and « »: past that, they are left out
local NEVER = math.huge

-- Every text the reader sees, for translation.
local MSG = {
	name = 'GobanViewer',
	black = 'Black', white = 'White',
	moves = '%d moves', move = '1 move',
	first = 'First move', last = 'Last move',
	prev = 'Previous move', next = 'Next move',
	back = 'Back %d moves', forward = 'Forward %d moves',
	numbers = 'Show or hide the move numbers',
	captures = 'Captures',
	toPlay = '%s to play', passes = '%s passes', played = '%s %s',
	komi = 'Komi %s', handicap = 'Handicap %s',
	wonBy = '%s won by %s', won = '%s won',
	resign = 'resignation', time = 'time', forfeit = 'forfeit', point = '%s point', points = '%s points',
	draw = 'Draw', void = 'No result', unknown = 'Result unknown',
	at = '%s at %s', pass = '%s pass',
	board = 'Go board, %d×%d',
	stones = '%s: %s.', none = 'none',
}

---------------------------------------------------------------- helpers

local function trim( s )
	if s == nil then return nil end
	s = tostring( s ):match( '^%s*(.-)%s*$' )
	if s == '' then return nil end
	return s
end

-- Arguments of the #invoke, overridden by the template's (when called through {{Goban viewer}}).
local function getArgs( frame )
	local args = {}
	for k, v in pairs( frame.args ) do args[ k ] = v end
	local parent = frame:getParent()
	if parent then
		for k, v in pairs( parent.args ) do
			if trim( v ) then args[ k ] = v end
		end
	end
	return args
end

local YES = { yes = true, y = true, ['true'] = true, ['1'] = true, on = true }
local NO = { no = true, n = true, ['false'] = true, ['0'] = true, off = true }
local function flag( v, default )
	v = trim( v )
	if not v then return default end
	v = v:lower()
	if YES[ v ] then return true end
	if NO[ v ] then return false end
	return default
end

-- Text from the record, made inert both as HTML and as wikitext.
local function esc( s )
	return mw.text.nowiki( s )
end

-- A number for CSS: no trailing zeros.
local function num( x )
	if x == math.floor( x ) then return string.format( '%d', x ) end
	local s = string.format( '%.4f', x ):gsub( '0+$', '' ):gsub( '%.$', '' )
	return s
end

local function other( color ) return color == 'B' and 'W' or 'B' end

local function colorName( color ) return color == 'B' and MSG.black or MSG.white end

---------------------------------------------------------------- rules and replay

-- Points are indexed r * cols + c.
local function neighbours( g, idx )
	local c, r = idx % g.cols, math.floor( idx / g.cols )
	local out = {}
	if c > 0 then out[ #out + 1 ] = idx - 1 end
	if c < g.cols - 1 then out[ #out + 1 ] = idx + 1 end
	if r > 0 then out[ #out + 1 ] = idx - g.cols end
	if r < g.rows - 1 then out[ #out + 1 ] = idx + g.cols end
	return out
end

-- The group of the stone at idx: its points, and whether it has a liberty.
local function group( g, board, idx )
	local color = board[ idx ].color
	local seen, stack, points, free = { [ idx ] = true }, { idx }, {}, false
	while #stack > 0 do
		local cur = table.remove( stack )
		points[ #points + 1 ] = cur
		for _, n in ipairs( neighbours( g, cur ) ) do
			local s = board[ n ]
			if not s then free = true
			elseif s.color == color and not seen[ n ] then
				seen[ n ] = true
				stack[ #stack + 1 ] = n
			end
		end
	end
	return points, free
end

-- Plays the main line of a game. Returns
--   { cols, rows, last = index of the last state, stones = { ... }, states = { [0] = ..., ... } }
-- State s is the position after node s of the main line (state 0: after the root).
-- A stone is { color, c, r, born = state, died = state or nil, number = move number or nil }: it is on
-- the board in the states born <= s < died. A state is { move = { color, c, r } or { color, pass = true },
-- number = moves played so far, caps = { B, W }, marks = { ... }, comment, toPlay }.
-- Moves are not checked for legality: a stone on an occupied point replaces it, and a move that leaves
-- its own group without liberties removes that group (suicide), as most viewers do.
function p._replay( root, cols, rows )
	local g = { cols = cols, rows = rows }
	local nodes = SGF.mainLine( root )
	local board, stones, states = {}, {}, {}
	local number, caps = 0, { B = 0, W = 0 }

	local function points( node, id )
		local list, err = SGF.points( node.props[ id ], cols, rows )
		if not list then error( { viewer = true, msg = id .. ': ' .. err }, 0 ) end
		return list
	end

	for i, node in ipairs( nodes ) do
		local s = i - 1
		local st = { caps = {} }
		local function remove( idx )
			local stone = board[ idx ]
			if stone then stone.died = s; board[ idx ] = nil end
		end
		local function put( color, c, r, n )
			local idx = r * cols + c
			remove( idx )
			local stone = { color = color, c = c, r = r, born = s, number = n }
			stones[ #stones + 1 ] = stone
			board[ idx ] = stone
			return idx
		end

		-- setup first (a node should not mix setup and a move, but if it does)
		for _, pt in ipairs( points( node, 'AE' ) ) do remove( pt[ 2 ] * cols + pt[ 1 ] ) end
		for _, pt in ipairs( points( node, 'AB' ) ) do put( 'B', pt[ 1 ], pt[ 2 ] ) end
		for _, pt in ipairs( points( node, 'AW' ) ) do put( 'W', pt[ 1 ], pt[ 2 ] ) end

		local color = node.props.B and 'B' or ( node.props.W and 'W' )
		if color then
			number = tonumber( SGF.value( node, 'MN' ) or '' ) or ( number + 1 )
			local v = SGF.value( node, color )
			local c, r = SGF.point( v, cols, rows )
			if not c and r then error( { viewer = true, msg = 'move ' .. number .. ': ' .. r }, 0 ) end
			if not c then
				st.move = { color = color, pass = true }
			else
				st.move = { color = color, c = c, r = r }
				local idx = put( color, c, r, number )
				for _, n in ipairs( neighbours( g, idx ) ) do
					if board[ n ] and board[ n ].color ~= color then
						local pts, free = group( g, board, n )
						if not free then
							for _, q in ipairs( pts ) do remove( q ) end
							caps[ color ] = caps[ color ] + #pts
						end
					end
				end
				local pts, free = group( g, board, idx )
				if not free then
					for _, q in ipairs( pts ) do remove( q ) end
					caps[ other( color ) ] = caps[ other( color ) ] + #pts
				end
			end
		end
		st.number = number
		st.caps.B, st.caps.W = caps.B, caps.W
		local pl = SGF.value( node, 'PL' )
		if pl and pl:upper():match( '^[BW]' ) then st.toPlay = pl:upper():sub( 1, 1 ) end

		-- markup, with what lies under each mark (b, w or e for empty), for its colour
		local marks = {}
		local function under( c, r )
			local stone = board[ r * cols + c ]
			return stone and stone.color:lower() or 'e'
		end
		for _, kind in ipairs( { 'TR', 'SQ', 'CR', 'MA' } ) do
			for _, pt in ipairs( points( node, kind ) ) do
				marks[ #marks + 1 ] = { kind = kind:lower(), c = pt[ 1 ], r = pt[ 2 ], on = under( pt[ 1 ], pt[ 2 ] ) }
			end
		end
		for _, v in ipairs( node.props.LB or {} ) do
			local at, text = v:match( '^(..):(.*)$' )
			local c, r = SGF.point( at or '', cols, rows )
			text = SGF.simpleText( text or '' )
			if c and text ~= '' then
				marks[ #marks + 1 ] = { kind = 'lb', c = c, r = r, text = text, on = under( c, r ) }
			end
		end
		st.marks = marks
		st.comment = SGF.text( SGF.value( node, 'C' ) )
		if st.comment == '' then st.comment = nil end
		states[ s ] = st
	end
	return { cols = cols, rows = rows, last = #nodes - 1, stones = stones, states = states }
end

---------------------------------------------------------------- coordinates and regions

local function pointName( g, c, r )
	if g.cols <= #LETTERS then return LETTERS:sub( c + 1, c + 1 ) .. ( g.rows - r ) end
	return ( c + 1 ) .. '-' .. ( r + 1 )
end

-- "A19:K10", "a19-k10" (board coordinates) or "aa:jj" (SGF points) -> { c0, c1, r0, r1 }
function p._region( spec, cols, rows )
	local function human( s )
		local letter, n = s:match( '^(%a)(%d+)$' )
		local c = LETTERS:find( letter:upper(), 1, true )
		n = tonumber( n )
		if not c or c > cols or n < 1 or n > rows then return nil end
		return c - 1, rows - n
	end
	local a, b = spec:match( '^%s*(%a%d+)%s*[:%-]%s*(%a%d+)%s*$' )
	local c1, r1, c2, r2
	if a then
		c1, r1 = human( a )
		c2, r2 = human( b )
	else
		a, b = spec:match( '^%s*(%a%a)%s*:%s*(%a%a)%s*$' )
		if a then
			c1, r1 = SGF.point( a, cols, rows )
			c2, r2 = SGF.point( b, cols, rows )
		end
	end
	if not c1 or not c2 then
		return nil, 'region "' .. spec .. '" is not two corners on the board, like A19:K10'
	end
	return { c0 = math.min( c1, c2 ), c1 = math.max( c1, c2 ), r0 = math.min( r1, r2 ), r1 = math.max( r1, r2 ) }
end

local function viewRegion( root, cols, rows )
	local pts = SGF.points( root.props.VW, cols, rows )
	if not pts or #pts == 0 then return nil end
	local rg = { c0 = cols, c1 = -1, r0 = rows, r1 = -1 }
	for _, pt in ipairs( pts ) do
		rg.c0, rg.c1 = math.min( rg.c0, pt[ 1 ] ), math.max( rg.c1, pt[ 1 ] )
		rg.r0, rg.r1 = math.min( rg.r0, pt[ 2 ] ), math.max( rg.r1, pt[ 2 ] )
	end
	return rg
end

---------------------------------------------------------------- drawing

-- Geometry, in intersections ("tiles"; 1em inside the board): the tile of point (c, r) has its top
-- left corner at (x(c), y(r)), whole numbers; the coordinate margin, one tile, is on the left and at
-- the bottom. The board's wood adds PAD around the grid, or CUT on a cut side.
local function geometry( cols, rows, rg, coords )
	local g = { cols = cols, rows = rows, c0 = rg.c0, c1 = rg.c1, r0 = rg.r0, r1 = rg.r1 }
	g.m = ( coords and cols <= #LETTERS ) and 1 or 0
	g.w = rg.c1 - rg.c0 + 1 + g.m
	g.h = rg.r1 - rg.r0 + 1 + g.m
	g.cut = { l = rg.c0 > 0, r = rg.c1 < cols - 1, t = rg.r0 > 0, b = rg.r1 < rows - 1 }
	g.wood = g.w + ( g.cut.l and CUT or PAD ) + ( g.cut.r and CUT or PAD )
	-- One tile, as the custom property --t of the viewer, which is a size container: so many cqw that
	-- the wood fills the viewer's width, rounded down to whole pixels, so that every line, star point
	-- and stone falls on the same pixels, and an odd number of them, so that the middle of a line is the
	-- middle of its tile and the grid is centred in the wood (with an even tile it is half a pixel off). The board and the marks drawn from the captions take it as
	-- their font size. Inline, because TemplateStyles rejects container-type, cqw, custom properties
	-- and var() in font-size (the wikitext sanitizer, which checks style attributes, allows them).
	g.size = 'container-type:inline-size;--t:calc(2*round(down,(' .. num( math.floor( 1e6 / g.wood ) / 1e4 ) .. 'cqw - 1px)/2,1px) + 1px)'
	-- With frame=yes the frame (3 px of padding and 1 px of border on each side) is inside the viewer's width, so
	-- the room for the board is the width less 8 px.
	g.sizeBoxed = 'container-type:inline-size;--t:calc(2*round(down,(' .. num( math.floor( 1e6 / g.wood ) / 1e4 ) .. 'cqw - '
		.. num( math.ceil( ( 1 + 8 / g.wood ) * 1e4 ) / 1e4 ) .. 'px)/2,1px) + 1px)'
	g.font = 'font-size:var(--t)'
	function g.x( c ) return g.m + c - g.c0 end
	function g.y( r ) return r - g.r0 end
	function g.inside( c, r ) return c >= g.c0 and c <= g.c1 and r >= g.r0 and r <= g.r1 end
	return g
end

local function at( g, c, r )
	return 'left:' .. num( g.x( c ) ) .. 'em;top:' .. num( g.y( r ) ) .. 'em'
end

-- Star points of a square board: the four 4-4 points (3-3 below 11), the centre of an odd board, and
-- the side points from 13 up.
function p._hoshi( size )
	if size < 7 then return {} end
	local a = size >= 11 and 3 or 2
	local b, mid = size - 1 - a, ( size - 1 ) / 2
	local pts = { { a, a }, { b, a }, { a, b }, { b, b } }
	if size % 2 == 1 then
		pts[ #pts + 1 ] = { mid, mid }
		if size >= 13 then
			pts[ #pts + 1 ] = { mid, a }; pts[ #pts + 1 ] = { a, mid }
			pts[ #pts + 1 ] = { b, mid }; pts[ #pts + 1 ] = { mid, b }
		end
	end
	return pts
end

-- Lines, star points and coordinates. A line is given only its tile; the stylesheet draws it through
-- the middle of its tiles, from end to end of the grid, stopping at the outer intersections where the
-- board has an edge (the board's classes gbv-cutl, gbv-cutr, gbv-cutt, gbv-cutb mark the cut sides). The
-- lines of the edge (gbv-e) are thicker, and come last, to be drawn over the others; gbv-et, gbv-eb,
-- gbv-el and gbv-er tell which side they are, as they grow outwards.
local function drawGrid( g )
	local out, edges = {}, {}
	for r = g.r0, g.r1 do
		local line = '" style="top:' .. num( g.y( r ) ) .. 'em"></span>'
		if r == 0 or r == g.rows - 1 then edges[ #edges + 1 ] = '<span class="gbv-h gbv-e gbv-e' .. ( r == 0 and 't' or 'b' ) .. line
		else out[ #out + 1 ] = '<span class="gbv-h' .. line end
	end
	for c = g.c0, g.c1 do
		local line = '" style="left:' .. num( g.x( c ) ) .. 'em"></span>'
		if c == 0 or c == g.cols - 1 then edges[ #edges + 1 ] = '<span class="gbv-v gbv-e gbv-e' .. ( c == 0 and 'l' or 'r' ) .. line
		else out[ #out + 1 ] = '<span class="gbv-v' .. line end
	end
	out[ #out + 1 ] = table.concat( edges )
	if g.cols == g.rows then
		for _, pt in ipairs( p._hoshi( g.cols ) ) do
			local c, r = pt[ 1 ], pt[ 2 ]
			if g.inside( c, r ) then
				out[ #out + 1 ] = '<span class="gbv-o" style="' .. at( g, c, r ) .. '"></span>'
			end
		end
	end
	if g.m > 0 then
		local cs, rs = {}, {}
		for c = g.c0, g.c1 do cs[ #cs + 1 ] = '<span>' .. LETTERS:sub( c + 1, c + 1 ) .. '</span>' end
		for r = g.r0, g.r1 do rs[ #rs + 1 ] = '<span>' .. ( g.rows - r ) .. '</span>' end
		out[ #out + 1 ] = '<span class="gbv-cx">' .. table.concat( cs ) .. '</span><span class="gbv-cy">' ..
			table.concat( rs ) .. '</span>'
	end
	return table.concat( out )
end

-- A stone; classes are more class names (with a leading space), id an element id. A move number of
-- three digits or more gets a smaller type.
local function drawStone( g, color, c, r, number, classes, id )
	local n = ''
	if number then n = ( number >= 100 and '<span class="gbv-n3">' or '<span>' ) .. number .. '</span>' end
	return '<span class="gbv-' .. color:lower() .. ( classes or '' ) .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) ..
		' style="' .. at( g, c, r ) .. '">' .. n .. '</span>'
end

local GLYPH = { tr = '△' }

-- The marks of a state: the last move (gbv-lmb, gbv-lmw) and the record's markup (gbv-k: labels,
-- triangles, ...). Positioned in intersections, like the stones; outside the board (in the captions)
-- they need the board's font size too: style is then g.font (the stylesheet moves them by the wood).
local function drawMarks( g, st, lastMove, skip, style )
	style = style and ( ';' .. style ) or ''
	local out = {}
	local m = st.move
	-- a mark of the record on the last move takes the place of the ring
	for _, k in ipairs( st.marks ) do
		if m and k.c == m.c and k.r == m.r then lastMove = false end
	end
	if lastMove and m and not m.pass and g.inside( m.c, m.r ) then
		out[ #out + 1 ] = '<span class="gbv-lm' .. m.color:lower() .. '" style="' .. at( g, m.c, m.r ) .. style .. '"></span>'
	end
	for _, k in ipairs( st.marks ) do
		if g.inside( k.c, k.r ) and not ( skip and skip[ k.r * g.cols + k.c ] ) then
			local text = k.text and esc( k.text ) or GLYPH[ k.kind ]
			local cls = 'gbv-k gbv-' .. k.kind .. ' gbv-on-' .. k.on
			if k.text and mw.ustring.len( k.text ) > 2 then cls = cls .. ' gbv-long' end
			if k.text == '1' then cls = cls .. ' gbv-one' end
			out[ #out + 1 ] = '<span class="' .. cls .. '"' .. ( text and ' aria-hidden="true"' or '' ) .. ' style="' ..
				at( g, k.c, k.r ) .. style .. '">' .. ( text and ( '<span>' .. text .. '</span>' ) or '' ) .. '</span>'
		end
	end
	return table.concat( out )
end

-- Who has the stones, for screen readers.
local function describe( g, stones, s )
	local list = { B = {}, W = {} }
	for _, st in ipairs( stones ) do
		if st.born <= s and s < ( st.died or NEVER ) and g.inside( st.c, st.r ) then
			list[ st.color ][ #list[ st.color ] + 1 ] = pointName( g, st.c, st.r )
		end
	end
	local function line( color )
		local l = #list[ color ] > 0 and table.concat( list[ color ], ', ' ) or MSG.none
		return string.format( MSG.stones, colorName( color ), l )
	end
	return '<div class="gbv-sr">' .. line( 'B' ) .. ' ' .. line( 'W' ) .. '</div>'
end

---------------------------------------------------------------- the players line

local function resultText( re )
	local s = trim( re )
	if not s then return nil end
	local u = s:upper()
	if u == '0' or u == 'DRAW' or u == 'JIGO' then return MSG.draw end
	if u == 'VOID' then return MSG.void end
	if u == '?' then return MSG.unknown end
	local who, how = u:match( '^([BW])%+(.*)$' )
	if who then
		local name = colorName( who )
		if how == '' then return string.format( MSG.won, name ) end
		local by = ( how == 'R' or how == 'RESIGN' ) and MSG.resign or ( how == 'T' or how == 'TIME' ) and MSG.time
			or ( how == 'F' or how == 'FORFEIT' ) and MSG.forfeit
		if not by and tonumber( how ) then
			by = string.format( tonumber( how ) == 1 and MSG.point or MSG.points, how )
		end
		if by then return string.format( MSG.wonBy, name, by ) end
	end
	return esc( s )
end

-- The title, the players and a line of facts (date, komi, result, and moves: the length of the game,
-- given in a viewer).
local function header( root, args, moves )
	local function rec( id ) return SGF.simpleText( SGF.value( root, id ) ) end
	local function player( color )
		local given = trim( args[ color == 'B' and 'black' or 'white' ] )
		if given then return given end
		local name, rank = rec( color == 'B' and 'PB' or 'PW' ), rec( color == 'B' and 'BR' or 'WR' )
		if not name or name == '' then return nil end
		return esc( name ) .. ( ( rank and rank ~= '' ) and ( ' ' .. esc( rank ) ) or '' )
	end
	local title = trim( args.title )
	if not title then
		local gn, ev, ro = rec( 'GN' ), rec( 'EV' ), rec( 'RO' )
		if gn and gn ~= '' then title = esc( gn )
		elseif ev and ev ~= '' then title = esc( ev ) .. ( ( ro and ro ~= '' ) and ( ', ' .. esc( ro ) ) or '' ) end
	end
	local b, w = player( 'B' ), player( 'W' )
	local meta = {}
	local date = trim( args.date ) or ( rec( 'DT' ) and rec( 'DT' ) ~= '' and esc( rec( 'DT' ) ) )
	if date then meta[ #meta + 1 ] = date end
	local ha = rec( 'HA' )
	if ha and tonumber( ha ) and tonumber( ha ) > 1 then meta[ #meta + 1 ] = string.format( MSG.handicap, esc( ha ) ) end
	local km = rec( 'KM' )
	if km and tonumber( km ) then meta[ #meta + 1 ] = string.format( MSG.komi, esc( km ) ) end
	local result = trim( args.result ) or resultText( rec( 'RE' ) )
	if result then meta[ #meta + 1 ] = result end

	-- the length of the game, in a viewer, but not as the only line
	if moves and ( title or b or w or #meta > 0 ) then
		meta[ #meta + 1 ] = moves == 1 and MSG.move or string.format( MSG.moves, moves )
	end

	local out = {}
	if title then out[ #out + 1 ] = '<div class="gbv-title">' .. title .. '</div>' end
	if b or w then
		-- a grid of two columns, so that the stones line up whatever the length of the names
		local function row( color, name )
			return '<span class="gbv-dot gbv-dot-' .. color:lower() .. '" role="img" aria-label="' .. colorName( color ) ..
				'"></span><b>' .. ( name or colorName( color ) ) .. '</b>'
		end
		out[ #out + 1 ] = '<div class="gbv-players">' .. row( 'B', b ) .. row( 'W', w ) .. '</div>'
	end
	if #meta > 0 then out[ #out + 1 ] = '<div class="gbv-meta">' .. table.concat( meta, ' · ' ) .. '</div>' end
	if #out == 0 then return '' end
	return '<div class="gbv-head">' .. table.concat( out ) .. '</div>'
end

---------------------------------------------------------------- the viewer

-- The state to open on: a move number, 0 or "end".
local function findState( game, spec )
	if spec == 'end' or spec == 'last' then return game.last end
	local n = tonumber( spec )
	if not n or n < 0 or n ~= math.floor( n ) then return nil, 'move=' .. spec .. ' is not a move number or "end"' end
	if n == 0 then return 0 end
	for s = 0, game.last do
		local st = game.states[ s ]
		if st.number == n and st.move then return s end
	end
	return nil, 'move=' .. spec .. ': the record has ' .. game.states[ game.last ].number .. ' moves'
end

local function statusText( g, st )
	local what
	if st.move then
		what = st.move.pass and string.format( MSG.passes, colorName( st.move.color ) )
			or string.format( MSG.played, colorName( st.move.color ), pointName( g, st.move.c, st.move.r ) )
	elseif st.toPlay then
		what = string.format( MSG.toPlay, colorName( st.toPlay ) )
	end
	return '<div class="gbv-status"><span>' .. ( what or '' ) .. '</span><span class="gbv-caps">' .. MSG.captures ..
		' <b>' .. st.caps.B .. '</b> <b>' .. st.caps.W .. '</b></span></div>'
end

local function commentHtml( text )
	return '<div class="gbv-comment">' .. ( text and esc( text ):gsub( '\n', '<br>' ) or '' ) .. '</div>'
end

-- The interactive parts. Every stone that is not on the board from the first state to the last, and
-- every state's caption (buttons, status, comment, and the state's marks, drawn over the board), is a
-- custom collapsible; the buttons of a caption are custom togglers. Returns the stones, the captions,
-- the numbers flag (an empty collapsible that the # button toggles; the stylesheet reads its state
-- with "~") and the # button. The captions take no box of their own (display: contents): their bar
-- of buttons, status and comment are rows of the frame, ordered around the # button.
-- Who plays after state s, for the script that lets the reader play: the one the record names (PL), else the other
-- of the last move, else White after a handicap (Black's stones and no White's), else Black. A caption says it
-- (data-pl) only where the ring of its last move does not: the script takes the other of the ring's colour.
local function nextPlayer( game, s )
	for k = s, 0, -1 do
		local st = game.states[ k ]
		if st.toPlay then return st.toPlay end
		if st.move then return other( st.move.color ) end
	end
	local b, w = false, false
	for _, stone in ipairs( game.stones ) do
		if stone.born == 0 then
			if stone.color == 'B' then b = true else w = true end
		end
	end
	return ( b and not w ) and 'W' or 'B'
end

local function drawInteractive( g, game, s0, opts )
	local idp = 'mw-customcollapsible-' .. opts.gid .. '-'
	local tgp = 'mw-customtoggle-' .. opts.gid .. '-'
	local last = game.last
	local stones, events = {}, {}
	local function collapsible( visible ) return ' mw-collapsible' .. ( visible and '' or ' mw-collapsed' ) end

	for n, st in ipairs( game.stones ) do
		local died = st.died or NEVER
		if st.born < died and g.inside( st.c, st.r ) then
			if st.born == 0 and died > last then
				stones[ #stones + 1 ] = drawStone( g, st.color, st.c, st.r, st.number )
			else
				local el = { tag = 's' .. n, born = st.born, died = died }
				for _, s in ipairs( { st.born, st.died } ) do
					events[ s ] = events[ s ] or {}
					table.insert( events[ s ], el )
				end
				stones[ #stones + 1 ] = drawStone( g, st.color, st.c, st.r, st.number,
					collapsible( st.born <= s0 and s0 < died ), idp .. el.tag )
			end
		end
	end

	-- the togglers between states a < b: both captions, and every stone shown in one and not the other
	local function toggles( a, b )
		local t, seen = { tgp .. 'n' .. a, tgp .. 'n' .. b }, {}
		for s = a + 1, b do
			for _, el in ipairs( events[ s ] or {} ) do
				if not seen[ el ] then
					seen[ el ] = true
					if ( el.born <= a and a < el.died ) ~= ( el.born <= b and b < el.died ) then t[ #t + 1 ] = tgp .. el.tag end
				end
			end
		end
		return table.concat( t, ' ' )
	end
	-- A button: its kind (first, back, prev, next, fwd, last: the stylesheet draws its icon) and its
	-- togglers, or none when it is off. The title is its name for screen readers.
	local function button( kind, title, classes )
		if not classes then return '<span class="gbv-btn gbv-' .. kind .. ' gbv-off"></span>' end
		return '<span class="gbv-btn gbv-' .. kind .. ' ' .. classes .. '" role="button" title="' .. title .. '"></span>'
	end

	-- every caption without ⏮ « » ⏭: its buttons ‹ and › (with the move number between them, in a
	-- plain <b>, which is shorter than a class: there is one per move), and the rest
	local prevs, nexts, rests, size = {}, {}, {}, 0
	for _, s in ipairs( stones ) do size = size + #s end
	for s = 0, last do
		local st = game.states[ s ]
		prevs[ s ] = button( 'prev', MSG.prev, s > 0 and toggles( s - 1, s ) )
		nexts[ s ] = '<b>' .. st.number .. '</b>' ..
			button( 'next', MSG.next, s < last and toggles( s, s + 1 ) )
		rests[ s ] = statusText( g, st ) .. ( opts.comments and commentHtml( st.comment ) or '' ) ..
			( s == s0 and describe( g, game.stones, s ) or '' ) .. drawMarks( g, st, true, nil, g.font )
		size = size + #prevs[ s ] + #nexts[ s ] + #rests[ s ] + 100 -- and the caption's own tags
	end

	-- The buttons ⏮ « of every caption, and » ⏭, with « » for a step of jump moves (if given) and
	-- ⏮ ⏭ if ends; or nil once they pass room bytes. ⏮ ⏭ list every stone that differs from the
	-- first or last position, so their size grows with the square of the game's length.
	local function extraButtons( jump, ends, room )
		local before, after = {}, {}
		for s = 0, last do
			local b, a = '', ''
			if ends then b = button( 'first', MSG.first, s > 0 and toggles( 0, s ) ) end
			if jump then
				b = b .. button( 'back', string.format( MSG.back, jump ), s > 0 and toggles( math.max( 0, s - jump ), s ) )
				a = button( 'fwd', string.format( MSG.forward, jump ), s < last and toggles( s, math.min( last, s + jump ) ) )
			end
			if ends then a = a .. button( 'last', MSG.last, s < last and toggles( s, last ) ) end
			before[ s ], after[ s ] = b, a
			room = room - #b - #a
			if room < 0 then return nil end
		end
		return before, after
	end
	local step = opts.jump or JUMP
	local jump = opts.jump ~= false and step >= 2 and step < last and step
	local room = BUDGET - size
	local before, after = extraButtons( jump, true, room )
	if not before and jump then before, after = extraButtons( jump, false, opts.jump and NEVER or room ) end

	local navs = {}
	for s = 0, last do
		-- who plays next, where the ring of the last move does not say it (the other of its colour)
		local pl, st, ring = opts.play and nextPlayer( game, s ), game.states[ s ], nil
		if st.move and not st.move.pass and g.inside( st.move.c, st.move.r ) then
			ring = st.move.color
			for _, k in ipairs( st.marks ) do
				if k.c == st.move.c and k.r == st.move.r then ring = nil end
			end
		end
		navs[ #navs + 1 ] = '<div class="gbv-nav' .. collapsible( s == s0 ) .. '" id="' .. idp .. 'n' .. s .. '"' ..
			( pl and ( not ring or pl ~= other( ring ) ) and ( ' data-pl="' .. pl .. '"' ) or '' ) .. '><div class="gbv-bar">' .. ( before and before[ s ] or '' ) .. prevs[ s ] .. nexts[ s ] ..
			( after and after[ s ] or '' ) .. '</div>' .. rests[ s ] .. '</div>'
	end
	local numbersFlag = '<span class="gbv-flag' .. collapsible( opts.numbers ) .. '" id="' .. idp .. 'num"></span>'
	local numbersButton = '<span class="gbv-btn gbv-numbtn ' .. tgp .. 'num" role="button" title="' .. MSG.numbers ..
		'">#</span>'
	return table.concat( stones ), table.concat( navs ), numbersFlag, numbersButton
end

-- A fixed board: the position at state s (numbers off), or a numbered figure from move `from` to s.
-- Returns the stones and marks, and what goes under the board.
local function drawStatic( g, game, s, opts )
	local out = {}
	if not opts.numbers then
		for _, st in ipairs( game.stones ) do
			if st.born <= s and s < ( st.died or NEVER ) and g.inside( st.c, st.r ) then
				out[ #out + 1 ] = drawStone( g, st.color, st.c, st.r )
			end
		end
		return table.concat( out ) .. drawMarks( g, game.states[ s ], true ), describe( g, game.stones, s )
	end

	-- the figure starts from the last state before move `from`
	local f0 = s
	for t = 0, s do
		local st = game.states[ t ]
		if st.move and st.number >= opts.from then f0 = t - 1; break end
	end
	if f0 < 0 then f0 = 0 end
	local fig, notes = {}, {}
	local function key( c, r ) return r * g.cols + c end
	for _, st in ipairs( game.stones ) do
		if st.born <= f0 and f0 < ( st.died or NEVER ) then fig[ key( st.c, st.r ) ] = { color = st.color } end
	end
	for _, st in ipairs( game.stones ) do
		if st.born > f0 and st.born <= s then
			local k, number = key( st.c, st.r ), st.number
			local here = fig[ k ]
			if not here then
				fig[ k ] = { color = st.color, number = number }
			elseif number then
				local where = here.number and tostring( here.number ) or pointName( g, st.c, st.r )
				notes[ #notes + 1 ] = string.format( MSG.at, number, where )
			end
		end
	end
	for t = f0 + 1, s do
		local m = game.states[ t ].move
		if m and m.pass then notes[ #notes + 1 ] = string.format( MSG.pass, game.states[ t ].number ) end
	end
	local keys, numbered = {}, {}
	for k, stone in pairs( fig ) do
		keys[ #keys + 1 ] = k
		numbered[ k ] = stone.number ~= nil
	end
	table.sort( keys )
	for _, k in ipairs( keys ) do
		local c, r = k % g.cols, math.floor( k / g.cols )
		if g.inside( c, r ) then out[ #out + 1 ] = drawStone( g, fig[ k ].color, c, r, fig[ k ].number ) end
	end
	local notesHtml = #notes > 0 and ( '<div class="gbv-notes">' .. table.concat( notes, ', ' ) .. '</div>' ) or ''
	-- the record's marks, but not over a number
	return table.concat( out ) .. drawMarks( g, game.states[ s ], false, numbered ), notesHtml
end

local function readPage( name )
	local title = mw.title.new( name )
	local text = title and title:getContent()
	if not text then return nil, 'page "' .. name .. '" does not exist' end
	text = text:gsub( '^%s*<pre>(.-)</pre>%s*$', '%1' ):gsub( '^%s*<nowiki>(.-)</nowiki>%s*$', '%1' )
	return text
end

-- The id prefix: from the arguments, so that two different boards on one page do not share ids.
local function makeId( args )
	local keys = {}
	for k in pairs( args ) do keys[ #keys + 1 ] = tostring( k ) end
	table.sort( keys )
	local parts = {}
	for _, k in ipairs( keys ) do parts[ #parts + 1 ] = k .. '=' .. tostring( args[ k ] ) end
	return 'g' .. mw.hash.hashValue( 'fnv132', table.concat( parts, '|' ) ):sub( 1, 4 )
end

local function fail( msg )
	error( { viewer = true, msg = msg }, 0 )
end

-- Builds the viewer from the arguments. Raises { viewer = true, msg } on bad input.
-- download=yes: the record as given, in the attribute data-record (data-ext="sgf"), for the optional script
-- goban-keys.js to save as a file. Characters the parser or the attribute could take for markup are written as
-- character references. Go keeps its own copy of what Module:BoardCommon does for the other games.
local MAXREC = 60000
local function downloadAttrs( args, text )
	if not flag( args.download, false ) then return '' end
	if #text > MAXREC then fail( 'download=yes: the record is longer than ' .. MAXREC .. ' characters' ) end
	text = text:gsub( '\r\n?', '\n' ):gsub( '[&<>"\'%[%]{}|~_\n]', function( c ) return '&#' .. c:byte() .. ';' end )
	return ' data-record="' .. text .. '" data-ext="sgf"'
end

-- history=yes: the moves as a column of nodes (a tree, in one line) beside the board: a dot in the colour of the stone played and its
-- point (or "pass"); the node of the position shown is marked. With the optional script goban-keys.js a node
-- is a button that goes to its position; without it the row is the list of moves. Go keeps its own copy of
-- what Module:BoardCommon does for the other games.
local MAXHIST = 400
local function historyHtml( args, g, game, s0, interactive )
	if not flag( args.history, false ) or not interactive then return '' end
	if game.last > MAXHIST then fail( 'history=yes: the game has more than ' .. MAXHIST .. ' positions' ) end
	local hs = trim( args.treesize )
	if hs then
		hs = tonumber( hs )
		-- written so that nan (tonumber reads it) fails too
		if not ( hs and hs >= 0.5 and hs <= 3 ) then fail( 'treesize=' .. tostring( args.treesize ) .. ': a number from 0.5 to 3' ) end
	end
	local out = { '<div class="gbv-hist"', hs and ( ' data-hs="' .. num( hs ) .. '"' ) or '', ' role="group" aria-label="Moves">' }
	for s = 0, game.last do
		local st, text, side = game.states[ s ], 'start', ''
		if s > 0 then
			local m = st.move
			text = m and ( m.pass and 'pass' or pointName( g, m.c, m.r ) ) or tostring( s )
			side = m and ( m.color == 'W' and ' gbv-hl' or ' gbv-hd' ) or ''
			text = ( st.number and m and ( st.number .. '. ' ) or '' ) .. text
		end
		out[ #out + 1 ] = '<span class="gbv-hn' .. ( s == 0 and ' gbv-hroot' or side ) .. ( s == s0 and ' gbv-hcur' or '' ) .. '" data-s="' .. s .. '" role="button" tabindex="0">' .. text .. '</span>'
	end
	out[ #out + 1 ] = '</div>'
	return table.concat( out )
end

local function build( args )
	local text = trim( args.sgf ) or trim( args[ 1 ] )
	if text then
		if text:find( '\127', 1, true ) then text = mw.text.decode( mw.text.unstripNoWiki( text ) ) end
	elseif trim( args.page ) then
		local err
		text, err = readPage( trim( args.page ) )
		if not text then fail( err ) end
	else
		fail( 'no SGF: give sgf= or page=' )
	end
	local games, err = SGF.parse( text )
	if not games then fail( 'SGF: ' .. err ) end
	local gi = tonumber( trim( args.game ) or '1' )
	local root = gi and games[ gi ]
	if not root then fail( 'game=' .. tostring( args.game ) .. ': the record has ' .. #games .. ' game(s)' ) end
	local cols, rows = SGF.size( root )
	if not cols then fail( rows ) end
	local game = p._replay( root, cols, rows )

	local interactive = flag( args.controls, game.last > 0 ) and game.last > 0
	local s0, serr = findState( game, trim( args.move ) or ( interactive and '0' or 'end' ) )
	if not s0 then fail( serr ) end

	local rg = { c0 = 0, c1 = cols - 1, r0 = 0, r1 = rows - 1 }
	if trim( args.region ) then
		local rerr
		rg, rerr = p._region( trim( args.region ), cols, rows )
		if not rg then fail( rerr ) end
	else
		rg = viewRegion( root, cols, rows ) or rg
	end
	local g = geometry( cols, rows, rg, flag( args.coords, false ) )

	local width, wname = trim( args.width ), 'width'
	if not width then width, wname = trim( args.size ), 'size' end
	if width then
		if width:match( '^%d+$' ) then width = width .. 'px' end
		if not ( width:match( '^%d+%.?%d*em$' ) or width:match( '^%d+px$' ) or width:match( '^%d+%%$' ) ) then
			fail( wname .. '=' .. width .. ': use em, px or %' )
		end
		-- In pixels the width is a most: the viewer is as wide as its board (whole pixels, an odd tile, see
		-- geometry) plus 2 px, the room the stylesheet leaves on each side, so that a frame drawn around it
		-- fits the board and a wider width only shows when the board can grow by a whole step.
		local px = width:match( '^(%d+)px$' )
		if px then
			local tile = math.max( 1, 2 * math.floor( ( tonumber( px ) / g.wood - 1 ) / 2 ) + 1 )
			local pad = math.floor( tile * ( g.cut.l and CUT or PAD ) ) + math.floor( tile * ( g.cut.r and CUT or PAD ) )
			width = ( g.w * tile + pad + 2 ) .. 'px'
		end
	else
		width = num( g.wood * TILE ) .. 'em'
	end
	local boxed = flag( args.frame, false )
	-- A frame (3 px of padding and 1 px of border on each side) is inside the viewer's width, as the board is
	-- only what is left: the width given is that of the board and its frame is 8 px wider, as around a picture.
	if boxed then
		local n = width:match( '^(%d+%.?%d*)px$' )
		if n then width = ( tonumber( n ) + 8 ) .. 'px' end
		g.size = g.sizeBoxed
	end
	local align = trim( args.align ) or 'none'
	if not ( { none = true, left = true, right = true, center = true } )[ align ] then
		fail( 'align=' .. align .. ': none, left, right or center' )
	end
	local id = trim( args.id )
	if id and not id:match( '^%w+$' ) then fail( 'id=' .. id .. ': letters and digits only' ) end
	-- nil: the default step, within the budget; false: no « »; a number: that step, whatever the size
	local jump = trim( args.jump )
	if jump then
		if NO[ jump:lower() ] then
			jump = false
		else
			jump = tonumber( jump )
			if not jump or jump < 0 or jump ~= math.floor( jump ) then fail( 'jump=' .. args.jump .. ': a number of moves, or no' ) end
		end
	end

	-- comment boxes keep one height so the page does not jump: only when the record has comments
	local hasComments = false
	for s = 0, game.last do
		if game.states[ s ].comment then hasComments = true; break end
	end
	local opts = {
		gid = id or makeId( args ),
		numbers = flag( args.numbers, false ),
		from = tonumber( trim( args.from ) or '1' ) or 1,
		comments = hasComments and flag( args.comments, true ),
		jump = jump,
		play = flag( args.play, true ),
	}

	local layers, below, numbersFlag, numbersButton
	if interactive then
		layers, below, numbersFlag, numbersButton = drawInteractive( g, game, s0, opts )
	else
		layers, below = drawStatic( g, game, s0, opts )
	end

	-- the board's classes: coordinates, and the cut sides
	-- autoplay: a number of runs and the pause between moves, validated, for the script (data-autoplay, data-delay)
	local autoplay = ''
	local runs = trim( args.autoplay )
	if runs and not NO[ runs:lower() ] then
		runs = tonumber( runs )
		if not runs or runs < 1 or runs > 9 or runs ~= math.floor( runs ) then fail( 'autoplay=' .. args.autoplay .. ': a number from 1 to 9, or no' ) end
		local delay = tonumber( trim( args.delay ) or '700' )
		if not delay or delay < 200 or delay > 5000 or delay ~= math.floor( delay ) then fail( 'delay=' .. tostring( args.delay ) .. ': milliseconds, 200 to 5000' ) end
		if interactive then autoplay = ' data-autoplay="' .. runs .. '" data-delay="' .. delay .. '"' end
	end
	local boardClass = 'gbv-board' .. ( g.m > 0 and ' gbv-xy' or '' )
	for _, side in ipairs( { 'l', 'r', 't', 'b' } ) do
		if g.cut[ side ] then boardClass = boardClass .. ' gbv-cut' .. side end
	end
	local caption = trim( args.caption )
	local hist = historyHtml( args, g, game, s0, interactive )
	local html = {
		'<div class="gbv', align ~= 'none' and ( ' gbv-' .. align ) or '', boxed and ' gbv-boxed' or '', hist ~= '' and ' gbv-tree' or '', '"', flag( args.sound, false ) and ' data-sound="yes"' or '', autoplay, downloadAttrs( args, text ), ' style="width:', width, ';', g.size, hist:match( 'data%-hs="([%d.]+)"' ) and ( ';--hs:' .. hist:match( 'data%-hs="([%d.]+)"' ) ) or '', '">',
		boxed and '<div class="gbv-box">' or '',
		flag( args.info, true ) and header( root, args, interactive and game.states[ game.last ].number ) or '',
		'<div class="gbv-frame">',
		numbersFlag or '',
		'<div class="', boardClass, '" style="', g.font, '"><div class="gbv-grid" role="img" aria-label="',
		string.format( MSG.board, cols, rows ), '" style="width:', num( g.w ), 'em;height:', num( g.h ), 'em"',
		-- for the script that lets the reader play: the size of the board, the first point drawn (a part of the
		-- board can be shown), the coordinates' margin; and on a fixed board who plays next (else on each caption)
		opts.play and ( ' data-go="' .. cols .. ' ' .. rows .. ' ' .. g.c0 .. ' ' .. g.r0 .. ' ' .. g.m .. '"' ..
			( interactive and '' or ( ' data-pl="' .. nextPlayer( game, s0 ) .. '"' ) ) ) or '', '>',
		drawGrid( g ), layers, '</div></div>',
		interactive and ( ( flag( args.toolbar, true ) and ( '<div class="gbv-tools">' .. numbersButton .. '</div>' ) or '' ) .. below ) or '',
		hist,
		'</div>',
		interactive and '' or below,
		caption and ( '<div class="gbv-caption">' .. caption .. '</div>' ) or '',
		boxed and '</div>' or '',
		'</div>',
	}
	return table.concat( html )
end

-- For tests: the HTML without the TemplateStyles tag, or nil and the error message.
function p._build( args )
	local ok, res = pcall( build, args )
	if ok then return res end
	if type( res ) == 'table' and res.viewer then return nil, res.msg end
	error( res, 0 )
end

function p.main( frame )
	local html, err = p._build( getArgs( frame ) )
	if not html then return '<strong class="error">' .. MSG.name .. ': ' .. esc( err ) .. '</strong>' end
	return frame:extensionTag( 'templatestyles', '', { src = STYLES } ) .. html
end

return p
