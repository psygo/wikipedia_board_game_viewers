-- Module:GobanViewer
-- A Go board for Wikipedia, drawn from an SGF game record: a game viewer that steps through the moves,
-- or a fixed diagram. HTML and TemplateStyles only: no image, no SVG, and no script of its own.
--
--   {{#invoke:GobanViewer|main |sgf=(;SZ[19]PB[...];B[pd];W[dp]...) }}
--   {{#invoke:GobanViewer|main |page=Some page holding the SGF |move=end |controls=no |numbers=yes }}
--
-- Stepping through the moves uses MediaWiki's own collapsible elements (jquery.makeCollapsible, which
-- core loads on any page with the class mw-collapsible): every stone that comes or goes, and every
-- move's caption, is a "custom collapsible", and the next/previous buttons are "custom togglers" that
-- list exactly the elements that change between two positions. Without JavaScript the reader sees the
-- starting position and no buttons.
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
--   coords    yes/no: coordinates (A–T, 1–19) on the left and bottom. Default yes.
--   region    part of the board, as two corners: "A19:K10" (board coordinates) or "aa:jj" (SGF points).
--             Default: the record's VW property, else the whole board.
--   width     e.g. 30em or 420px. Default: 1.4em per intersection. Never wider than the column.
--   align     none (default), left, right or center.
--   jump      adds « » buttons that skip this many moves (e.g. 10). Off by default: they cost about
--             900 bytes per move, more than doubling the size of a long game (see Docs.md).
--   comments  yes/no: the record's comments (C) under the board, default yes.
--   info      yes/no: the players line above the board, default yes.
--   title, black, white, date, result   wikitext that replaces what the record says (GN or EV+RO,
--             PB+BR, PW+WR, DT, RE): e.g. black=[[Honinbo Shusaku]].
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local SGF = require( 'Module:SGF' )

local p = {}

local STYLES = 'Module:GobanViewer/styles.css'
local LETTERS = 'ABCDEFGHJKLMNOPQRSTUVWXYZ' -- board coordinates skip I
local COORD = 0.8 -- width of the coordinate margin, in intersections
local TILE = 1.4 -- default size of an intersection, in em of the viewer's text
local NEVER = math.huge

-- Every text the reader sees, for translation.
local MSG = {
	name = 'GobanViewer',
	black = 'Black', white = 'White', vs = 'vs',
	position = '%d / %d',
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
-- left corner at (x(c), y(r)); the coordinate margin is on the left and at the bottom.
local function geometry( cols, rows, rg, coords )
	local g = { cols = cols, rows = rows, c0 = rg.c0, c1 = rg.c1, r0 = rg.r0, r1 = rg.r1 }
	g.m = ( coords and cols <= #LETTERS ) and COORD or 0
	g.w = rg.c1 - rg.c0 + 1 + g.m
	g.h = rg.r1 - rg.r0 + 1 + g.m
	-- one intersection as a font size: the frame is a size container, so 100cqw is its width. Inline,
	-- because TemplateStyles rejects container queries, cqw and var() in font-size (the wikitext
	-- sanitizer, which checks style attributes, allows them)
	g.font = 'font-size:' .. num( 100 / g.w ) .. 'cqw'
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

-- Lines, star points and coordinates.
local function drawGrid( g )
	local out = {}
	local x0 = g.x( g.c0 ) + ( g.c0 > 0 and 0 or 0.5 )
	local x1 = g.x( g.c1 ) + ( g.c1 < g.cols - 1 and 1 or 0.5 )
	local y0 = g.y( g.r0 ) + ( g.r0 > 0 and 0 or 0.5 )
	local y1 = g.y( g.r1 ) + ( g.r1 < g.rows - 1 and 1 or 0.5 )
	for r = g.r0, g.r1 do
		local edge = ( r == 0 or r == g.rows - 1 ) and ' gbv-e' or ''
		out[ #out + 1 ] = '<span class="gbv-h' .. edge .. '" style="left:' .. num( x0 ) .. 'em;top:' ..
			num( g.y( r ) + 0.5 ) .. 'em;width:' .. num( x1 - x0 ) .. 'em"></span>'
	end
	for c = g.c0, g.c1 do
		local edge = ( c == 0 or c == g.cols - 1 ) and ' gbv-e' or ''
		out[ #out + 1 ] = '<span class="gbv-v' .. edge .. '" style="left:' .. num( g.x( c ) + 0.5 ) ..
			'em;top:' .. num( y0 ) .. 'em;height:' .. num( y1 - y0 ) .. 'em"></span>'
	end
	if g.cols == g.rows then
		for _, pt in ipairs( p._hoshi( g.cols ) ) do
			local c, r = pt[ 1 ], pt[ 2 ]
			if g.inside( c, r ) then
				out[ #out + 1 ] = '<span class="gbv-o" style="left:' .. num( g.x( c ) + 0.5 ) .. 'em;top:' ..
					num( g.y( r ) + 0.5 ) .. 'em"></span>'
			end
		end
	end
	if g.m > 0 then
		local cs, rs = {}, {}
		for c = g.c0, g.c1 do cs[ #cs + 1 ] = '<span>' .. LETTERS:sub( c + 1, c + 1 ) .. '</span>' end
		for r = g.r0, g.r1 do rs[ #rs + 1 ] = '<span>' .. ( g.rows - r ) .. '</span>' end
		out[ #out + 1 ] = '<span class="gbv-cx" style="left:' .. num( g.m ) .. 'em;top:' .. num( g.h - g.m ) ..
			'em;width:' .. num( g.w - g.m ) .. 'em">' .. table.concat( cs ) .. '</span>'
		out[ #out + 1 ] = '<span class="gbv-cy" style="height:' .. num( g.h - g.m ) .. 'em">' .. table.concat( rs ) .. '</span>'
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
-- they need the board's font size too: style is then g.font.
local function drawMarks( g, st, lastMove, skip, style )
	style = style and ( ';' .. style ) or ''
	local out = {}
	local m = st.move
	if lastMove and m and not m.pass and g.inside( m.c, m.r ) then
		out[ #out + 1 ] = '<span class="gbv-lm' .. m.color:lower() .. '" style="' .. at( g, m.c, m.r ) .. style .. '"></span>'
	end
	for _, k in ipairs( st.marks ) do
		if g.inside( k.c, k.r ) and not ( skip and skip[ k.r * g.cols + k.c ] ) then
			local text = k.text and esc( k.text ) or GLYPH[ k.kind ]
			local cls = 'gbv-k gbv-' .. k.kind .. ' gbv-on-' .. k.on
			if k.text and mw.ustring.len( k.text ) > 2 then cls = cls .. ' gbv-long' end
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

local function header( root, args )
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

	local out = {}
	if title then out[ #out + 1 ] = '<div class="gbv-title">' .. title .. '</div>' end
	if b or w then
		out[ #out + 1 ] = '<div class="gbv-players"><span class="gbv-p"><span class="gbv-dot gbv-dot-b"></span>' ..
			( b or MSG.black ) .. '</span> <span class="gbv-vs">' .. MSG.vs .. '</span> <span class="gbv-p">' ..
			'<span class="gbv-dot gbv-dot-w"></span>' .. ( w or MSG.white ) .. '</span></div>'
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
-- with "~") and the # button.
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
	local function button( label, title, classes )
		if not classes then return '<span class="gbv-btn gbv-off" aria-disabled="true">' .. label .. '</span>' end
		return '<span class="gbv-btn ' .. classes .. '" role="button" title="' .. title .. '">' .. label .. '</span>'
	end

	local total = game.states[ last ].number
	local jump = opts.jump
	local navs = {}
	for s = 0, last do
		local st = game.states[ s ]
		local bar = {}
		if jump then
			bar[ #bar + 1 ] = button( '«', string.format( MSG.back, jump ), s > 0 and toggles( math.max( 0, s - jump ), s ) )
		end
		bar[ #bar + 1 ] = button( '‹', MSG.prev, s > 0 and toggles( s - 1, s ) )
		bar[ #bar + 1 ] = '<span class="gbv-pos">' .. string.format( MSG.position, st.number, total ) .. '</span>'
		bar[ #bar + 1 ] = button( '›', MSG.next, s < last and toggles( s, s + 1 ) )
		if jump then
			bar[ #bar + 1 ] = button( '»', string.format( MSG.forward, jump ), s < last and toggles( s, math.min( last, s + jump ) ) )
		end
		navs[ #navs + 1 ] = '<div class="gbv-nav' .. collapsible( s == s0 ) .. '" id="' .. idp .. 'n' .. s .. '">' ..
			table.concat( bar ) .. statusText( g, st ) ..
			( opts.comments and commentHtml( st.comment ) or '' ) ..
			( s == s0 and describe( g, game.stones, s ) or '' ) .. drawMarks( g, st, true, nil, g.font ) .. '</div>'
	end
	local numbersFlag = '<span class="gbv-flag' .. collapsible( opts.numbers ) .. '" id="' .. idp .. 'num"></span>'
	local numbersButton = '<span class="gbv-btn gbv-numbtn ' .. tgp .. 'num" role="button" title="' .. MSG.numbers ..
		'" style="top:' .. num( g.h * 100 / g.w ) .. 'cqw">#</span>'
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
	local g = geometry( cols, rows, rg, flag( args.coords, true ) )

	local width = trim( args.width )
	if width then
		if not ( width:match( '^%d+%.?%d*em$' ) or width:match( '^%d+px$' ) or width:match( '^%d+%%$' ) ) then
			fail( 'width=' .. width .. ': use em, px or %' )
		end
	else
		width = num( g.w * TILE ) .. 'em'
	end
	local align = trim( args.align ) or 'none'
	if not ( { none = true, left = true, right = true, center = true } )[ align ] then
		fail( 'align=' .. align .. ': none, left, right or center' )
	end
	local id = trim( args.id )
	if id and not id:match( '^%w+$' ) then fail( 'id=' .. id .. ': letters and digits only' ) end
	local jump = trim( args.jump )
	jump = ( jump == nil and 0 ) or ( NO[ jump:lower() ] and 0 ) or tonumber( jump )
	if not jump or jump < 0 or jump ~= math.floor( jump ) then fail( 'jump=' .. args.jump .. ': a number of moves' ) end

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
		jump = ( jump >= 2 and jump < game.last ) and jump or nil,
	}

	local layers, below, numbersFlag, numbersButton
	if interactive then
		layers, below, numbersFlag, numbersButton = drawInteractive( g, game, s0, opts )
	else
		layers, below = drawStatic( g, game, s0, opts )
	end

	local caption = trim( args.caption )
	local html = {
		'<div class="gbv', align ~= 'none' and ( ' gbv-' .. align ) or '', '" style="width:', width, '">',
		flag( args.info, true ) and header( root, args ) or '',
		'<div class="gbv-frame" style="container-type:inline-size">',
		numbersFlag or '',
		'<div class="gbv-board" role="img" aria-label="', string.format( MSG.board, cols, rows ),
		'" style="width:', num( g.w ), 'em;height:', num( g.h ), 'em;', g.font, '">', drawGrid( g ), layers, '</div>',
		interactive and ( numbersButton .. below ) or '',
		'</div>',
		interactive and '' or below,
		caption and ( '<div class="gbv-caption">' .. caption .. '</div>' ) or '',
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
