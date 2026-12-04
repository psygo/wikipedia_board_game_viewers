-- Module:BoardCommon
-- What the board viewers of src/ (chess, shogi, xiangqi, checkers) share: the arguments, the size of the
-- viewer, the title and players above the board, the stepping through the positions, and the box that holds
-- it all. A game's module only knows its own rules and how a piece and a board look. Not used by the Go
-- viewer, which keeps its own copy of the same ideas (each game is its own project).
--
-- Stepping uses MediaWiki's own collapsible elements (jquery.makeCollapsible, which core loads on any page
-- with the class mw-collapsible), with no script of ours: every piece that is not on the same square from the
-- first position to the last, and every position's caption, is a "custom collapsible"; the buttons ⏮ « ‹ n ›
-- » ⏭ of a caption are "custom togglers" that list exactly the elements that change between two positions.
-- Without JavaScript the reader sees the starting position and no buttons.
--
-- A position is a state 0 .. last (0: before the first move). The game gives the pieces as items, each on
-- its square from state `born` up to, not including, `died` (nil: to the end), and a function that draws
-- it; and the caption of each state. See C.stepper.

local C = {}

local NEVER = math.huge
local JUMP = 10 -- moves skipped by « and »
local BUDGET = 200000 -- bytes of a board with ⏮ ⏭ and « »: past that, they are left out

C.MSG = {
	first = 'First move', last = 'Last move',
	prev = 'Previous move', next = 'Next move',
	back = 'Back %d moves', forward = 'Forward %d moves',
	moves = '%d moves', move = '1 move',
	draw = 'Draw',
}

---------------------------------------------------------------- arguments

function C.trim( s )
	if s == nil then return nil end
	s = tostring( s ):match( '^%s*(.-)%s*$' )
	if s == '' then return nil end
	return s
end
local trim = C.trim

-- Arguments of the #invoke, overridden by the template's (when called through a template).
function C.getArgs( frame )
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
function C.flag( v, default )
	v = trim( v )
	if not v then return default end
	v = v:lower()
	if YES[ v ] then return true end
	if NO[ v ] then return false end
	return default
end

-- Text from a record, made inert both as HTML and as wikitext.
function C.esc( s )
	return mw.text.nowiki( s )
end

-- A number for CSS: no trailing zeros.
function C.num( x )
	if x == math.floor( x ) then return string.format( '%d', x ) end
	local s = string.format( '%.4f', x ):gsub( '0+$', '' ):gsub( '%.$', '' )
	return s
end

function C.fail( msg )
	error( { viewer = true, msg = msg }, 0 )
end

-- The text of a page that holds a record (a <pre> or <nowiki> around it is dropped).
function C.readPage( name )
	local title = mw.title.new( name )
	local text = title and title:getContent()
	if not text then C.fail( 'page "' .. name .. '" does not exist' ) end
	text = text:gsub( '^%s*<pre>(.-)</pre>%s*$', '%1' ):gsub( '^%s*<nowiki>(.-)</nowiki>%s*$', '%1' )
	return text
end

-- The record's text: from the parameter `name`, or the first unnamed one, or the page named by `page`.
-- A "|" inside a record must be written {{!}}; <nowiki> around it is fine.
function C.record( args, name )
	local text = trim( args[ name ] ) or trim( args[ 1 ] )
	if text then
		if text:find( '\127', 1, true ) then text = mw.text.decode( mw.text.unstripNoWiki( text ) ) end
		return text
	end
	if trim( args.page ) then return C.readPage( trim( args.page ) ) end
	C.fail( 'no record: give ' .. name .. '= or page=' )
end

-- The id prefix: from the arguments, so that two different boards on one page do not share ids.
function C.makeId( args )
	local id = trim( args.id )
	if id then
		if not id:match( '^%w+$' ) then C.fail( 'id=' .. id .. ': letters and digits only' ) end
		return id
	end
	local keys = {}
	for k in pairs( args ) do keys[ #keys + 1 ] = tostring( k ) end
	table.sort( keys )
	local parts = {}
	for _, k in ipairs( keys ) do parts[ #parts + 1 ] = k .. '=' .. tostring( args[ k ] ) end
	return 'g' .. mw.hash.hashValue( 'fnv132', table.concat( parts, '|' ) ):sub( 1, 4 )
end

-- width= (or size=): em, px (a plain number is px) or %; nil if not given.
function C.width( args )
	local width, name = trim( args.width ), 'width'
	if not width then width, name = trim( args.size ), 'size' end
	if not width then return nil end
	if width:match( '^%d+$' ) then width = width .. 'px' end
	if not ( width:match( '^%d+%.?%d*em$' ) or width:match( '^%d+px$' ) or width:match( '^%d+%%$' ) ) then
		C.fail( name .. '=' .. width .. ': use em, px or %' )
	end
	return width
end

function C.align( args )
	local align = trim( args.align ) or 'none'
	if not ( { none = true, left = true, right = true, center = true } )[ align ] then
		C.fail( 'align=' .. align .. ': none, left, right or center' )
	end
	return align
end

-- animation= : how long a piece takes to slide to its square, for the optional script src/common/js/board-animate.js,
-- which reads it from the viewer's data-anim attribute: a number of milliseconds (300), "300ms", "0.3s", or no
-- (0, no slide). nil when not given: the script's own default. The slide is the script's, not the module's.
function C.animation( args )
	local v = trim( args.animation )
	if not v then return nil end
	if NO[ v:lower() ] then return 0 end
	local n, unit = v:lower():match( '^(%d*%.?%d+)%s*(m?s?)$' )
	n = tonumber( n )
	if not n then C.fail( 'animation=' .. v .. ': a time like 300, 300ms or 0.3s, or no' ) end
	if unit == 's' then n = n * 1000 end
	n = math.floor( n + 0.5 )
	if n > 3000 then C.fail( 'animation=' .. v .. ': at most 3 seconds' ) end
	return n
end

-- nil: the default step, within the budget; false: no « »; a number: that step, whatever the size.
function C.jump( args )
	local jump = trim( args.jump )
	if not jump then return nil end
	if NO[ jump:lower() ] then return false end
	local n = tonumber( jump )
	if not n or n < 0 or n ~= math.floor( n ) then C.fail( 'jump=' .. args.jump .. ': a number of moves, or no' ) end
	return n
end

-- The position shown first: a state number, or "end".
function C.findState( spec, last, default )
	spec = trim( spec ) or default
	if spec:lower() == 'end' then return last end
	local n = tonumber( spec )
	if not n or n ~= math.floor( n ) or n < 0 or n > last then
		C.fail( 'move=' .. spec .. ': a number from 0 to ' .. last .. ', or end' )
	end
	return n
end

---------------------------------------------------------------- above the board

-- The title, the players and a line of facts.
--   title: HTML or nil; sides: { { dot = 'light', name = HTML or nil, label = 'White' }, ... }, one per
--   player, the dot being the stylesheet's colour (dark, light or red); meta: a list of HTML.
-- The length of the game goes last in the facts when `moves` is given and something else is shown.
function C.header( title, sides, meta, moves )
	local named = false
	for _, s in ipairs( sides ) do named = named or s.name ~= nil end
	if moves and ( title or named or #meta > 0 ) then
		meta[ #meta + 1 ] = moves == 1 and C.MSG.move or string.format( C.MSG.moves, moves )
	end
	local out = {}
	if title then out[ #out + 1 ] = '<div class="bv-title">' .. title .. '</div>' end
	if named then
		-- a grid of two columns, so that the dots line up whatever the length of the names
		local rows = {}
		for _, s in ipairs( sides ) do
			rows[ #rows + 1 ] = '<span class="bv-dot bv-dot-' .. s.dot .. '" role="img" aria-label="' .. s.label ..
				'"></span><b>' .. ( s.name or s.label ) .. '</b>'
		end
		out[ #out + 1 ] = '<div class="bv-players">' .. table.concat( rows ) .. '</div>'
	end
	if #meta > 0 then out[ #out + 1 ] = '<div class="bv-meta">' .. table.concat( meta, ' · ' ) .. '</div>' end
	if #out == 0 then return '' end
	return '<div class="bv-head">' .. table.concat( out ) .. '</div>'
end

-- The text of a parameter that replaces what the record says, or the record's own, made inert.
function C.given( args, key, recorded )
	local v = trim( args[ key ] )
	if v then return v end
	if recorded and recorded ~= '' then return C.esc( recorded ) end
	return nil
end

---------------------------------------------------------------- under the board

function C.status( left, right )
	return '<div class="bv-status"><span>' .. ( left or '' ) .. '</span><span>' .. ( right or '' ) .. '</span></div>'
end

function C.comment( text )
	return '<div class="bv-comment">' .. ( text and C.esc( text ):gsub( '\n', '<br>' ) or '' ) .. '</div>'
end

function C.screenReader( text )
	return '<div class="bv-sr">' .. text .. '</div>'
end

---------------------------------------------------------------- stepping

-- Draws the pieces and the captions of a game that steps.
--   o.gid     the id prefix (C.makeId)
--   o.last    the last state; o.start the state shown first
--   o.items   { { born = n, died = n or nil, draw = function( classes, id ) return html end }, ... } in the
--             order of drawing. An item on the board from the first state to the last is drawn plain
--             (draw( '', nil )); the others are collapsible elements, shown at the states from born to
--             died - 1, and draw( ' mw-collapsible mw-collapsed', id ) must put those classes and that id
--             on the element.
--   o.rest    function( s ) the HTML of the caption of state s under its bar (status, comment...)
--   o.label   function( s ) the number between ‹ and ›, default s
--   o.jump    C.jump's answer
--   o.flank   function( s ) the captured pieces at state s, as two HTML strings (C.pill), shown left and right of the
--             buttons; nil: none
-- Returns the HTML of the pieces, and of the captions (one per state, only the first shown).
function C.stepper( o )
	local idp = 'mw-customcollapsible-' .. o.gid .. '-'
	local tgp = 'mw-customtoggle-' .. o.gid .. '-'
	local last, s0 = o.last, o.start
	local label = o.label or function( s ) return s end
	local pieces, events = {}, {}
	local function collapsible( visible ) return ' mw-collapsible' .. ( visible and '' or ' mw-collapsed' ) end

	for n, it in ipairs( o.items ) do
		local died = it.died or NEVER
		if it.born < died and it.born <= last then
			if it.born == 0 and died > last then
				pieces[ #pieces + 1 ] = it.draw( '', nil )
			else
				local el = { tag = 'p' .. n, born = it.born, died = died }
				events[ it.born ] = events[ it.born ] or {}
				table.insert( events[ it.born ], el )
				if died <= last then
					events[ died ] = events[ died ] or {}
					table.insert( events[ died ], el )
				end
				pieces[ #pieces + 1 ] = it.draw( collapsible( it.born <= s0 and s0 < died ), idp .. el.tag )
			end
		end
	end

	-- the togglers between states a < b: both captions, and every element shown in one and not the other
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
		if not classes then return '<span class="bv-btn bv-' .. kind .. ' bv-off"></span>' end
		return '<span class="bv-btn bv-' .. kind .. ' ' .. classes .. '" role="button" title="' .. title .. '"></span>'
	end

	local prevs, nexts, rests, flanksL, flanksR, size = {}, {}, {}, {}, {}, 0
	for _, s in ipairs( pieces ) do size = size + #s end
	for s = 0, last do
		prevs[ s ] = button( 'prev', C.MSG.prev, s > 0 and toggles( s - 1, s ) )
		nexts[ s ] = '<b>' .. label( s ) .. '</b>' .. button( 'next', C.MSG.next, s < last and toggles( s, s + 1 ) )
		rests[ s ] = o.rest( s )
		if o.flank then
			local a, b = o.flank( s )
			flanksL[ s ] = '<span class="bv-cp bv-cpl">' .. ( a or '' ) .. '</span>'
			flanksR[ s ] = '<span class="bv-cp bv-cpr">' .. ( b or '' ) .. '</span>'
			size = size + #flanksL[ s ] + #flanksR[ s ]
		end
		size = size + #prevs[ s ] + #nexts[ s ] + #rests[ s ] + 100 -- and the caption's own tags
	end

	-- The buttons ⏮ « of every caption, and » ⏭: « » for a step of `jump` moves (if given), ⏮ ⏭ if
	-- `ends`; or nil once they pass `room` bytes. ⏮ ⏭ list every element that differs from the first
	-- or last position, so their size grows with the length of the game.
	local function extraButtons( jump, ends, room )
		local before, after = {}, {}
		for s = 0, last do
			local b, a = '', ''
			if ends then b = button( 'first', C.MSG.first, s > 0 and toggles( 0, s ) ) end
			if jump then
				b = b .. button( 'back', string.format( C.MSG.back, jump ), s > 0 and toggles( math.max( 0, s - jump ), s ) )
				a = button( 'fwd', string.format( C.MSG.forward, jump ), s < last and toggles( s, math.min( last, s + jump ) ) )
			end
			if ends then a = a .. button( 'last', C.MSG.last, s < last and toggles( s, last ) ) end
			before[ s ], after[ s ] = b, a
			room = room - #b - #a
			if room < 0 then return nil end
		end
		return before, after
	end
	local step = o.jump or JUMP
	local jump = o.jump ~= false and step >= 2 and step < last and step
	local room = ( o.budget or BUDGET ) - size -- a game whose every position carries data for the play (mahjong) asks for more
	local before, after = extraButtons( jump, true, room )
	if not before and jump then before, after = extraButtons( jump, false, o.jump and NEVER or room ) end

	-- Room: the buttons (2 rem each, and the counter) and the pills of the widest position, with the loop arrow's place
	-- on either side. On a viewer narrower than that, both pills go to a row below the buttons: the class bv-lo of
	-- the viewer (C.viewer sets it when the width is known, the optional resizing script when it changes).
	local need
	if o.flank then
		local widest = 0
		for s = 0, last do
			for _, f in ipairs( { flanksL[ s ], flanksR[ s ] } ) do
				for w in f:gmatch( 'data%-w="([%d.]+)"' ) do widest = math.max( widest, tonumber( w ) ) end
			end
		end
		if widest > 0 then
			local nb = 2 + ( before and 4 or 0 )
			need = nb * 2.25 + 2 + 2 * widest + 4.5 + 1
		end
	end
	local navs = {}
	for s = 0, last do
		navs[ #navs + 1 ] = '<div class="bv-nav' .. collapsible( s == s0 ) .. '" id="' .. idp .. 'n' .. s ..
			'"><div class="bv-bar">' .. ( flanksL[ s ] or '' ) .. '<div class="bv-bc">' .. ( before and before[ s ] or '' ) ..
			prevs[ s ] .. nexts[ s ] .. ( after and after[ s ] or '' ) .. '</div>' .. ( flanksR[ s ] or '' ) .. '</div>' .. rests[ s ] .. '</div>'
	end
	return table.concat( pieces ), table.concat( navs ), need
end

-- The captured pieces, for o.flank: census( board, owner ) counts the pieces of a board by owner and kind (owner( piece )
-- and kind( piece ) give the two, the board maps a square to a piece or nil); lost( start, now, side, order ) is the
-- pieces of `side` that are missing at `now` from `start`, as { { kind, n }, ... } in the order of `order`;
-- pill( groups, draw ) the HTML of a row of them, draw( kind, n ) being one group (nothing when there is none).
function C.census( board, owner, kind )
	local n = {}
	for _, pc in pairs( board ) do
		local o, k = owner( pc ), kind( pc )
		n[ o ] = n[ o ] or {}
		n[ o ][ k ] = ( n[ o ][ k ] or 0 ) + 1
	end
	return n
end

function C.lost( start, now, side, order, spare )
	local out = {}
	local a, b = start[ side ] or {}, now[ side ] or {}
	for _, k in ipairs( order ) do
		local n = ( a[ k ] or 0 ) - ( b[ k ] or 0 ) - ( spare and spare[ k ] or 0 )
		if n > 0 then out[ #out + 1 ] = { k, n } end
	end
	return out
end

-- `cell` is the width in rem of one piece in the pill, from which the pill's own width is worked out (data-w, in rem):
-- the stepper moves the pills below the buttons when the board is too narrow for both beside them.
function C.pill( groups, draw, cell )
	if #groups == 0 then return '' end
	local out, n = {}, 0
	for _, g in ipairs( groups ) do
		out[ #out + 1 ] = draw( g[ 1 ], g[ 2 ] )
		n = n + g[ 2 ]
	end
	local w = 0.6 + n * ( cell or 1 ) + 0.2 * ( #groups - 1 )
	return '<span class="bv-cq" data-w="' .. string.format( '%.2f', w ) .. '">' .. table.concat( out ) .. '</span>'
end

-- A fixed board: the items on it at state s.
function C.fixed( items, s )
	local out = {}
	for _, it in ipairs( items ) do
		if it.born <= s and s < ( it.died or NEVER ) then out[ #out + 1 ] = it.draw( '', nil ) end
	end
	return table.concat( out )
end

-- Items from the boards of a game: boards[ s ] maps a square (any key) to what stands on it, a string
-- or nil; draw( square, piece ) draws it. Every run of one piece on one square is an item. Squares are
-- given in the order of drawing, so that the pieces are drawn in a fixed order.
function C.itemsFromBoards( boards, last, squares, draw )
	local items = {}
	for _, sq in ipairs( squares ) do
		local cur, since
		for s = 0, last + 1 do
			local pc = boards[ s ] and boards[ s ][ sq ] or nil
			if pc ~= cur then
				if cur then
					local piece, born = cur, since
					items[ #items + 1 ] = { born = born, died = s <= last and s or nil,
						draw = function( classes, id ) return draw( sq, piece, classes, id ) end }
				end
				cur, since = pc, s
			end
		end
	end
	return items
end

---------------------------------------------------------------- play

-- For the optional script board-drag.js, which lets the reader play from the position on the board, with the
-- rules of the game: what it needs from the page. Every position of the record is a hidden element
-- (class bv-pos, data-pos: the game's own notation of the position: FEN, SFEN...), shown with the state like
-- the pieces are; and one palette (bv-pal) holds a drawn copy of every kind of piece, without a place, which
-- the script clones, so that it knows nothing of how a game draws its pieces.
-- payloads[ s ] is the position after s moves, for s = 0 to last.
function C.playItems( payloads, last )
	local items = {}
	for s = 0, last do
		items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
			return '<span class="bv-pos' .. classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) ..
				' data-pos="' .. C.esc( payloads[ s ] ) .. '"></span>'
		end }
	end
	return items
end

-- entries: { { key, html }, ... }, the html of a piece (without style: left and top are the script's).
function C.palette( flip, entries )
	local out = { '<span class="bv-pal"', flip and ' data-flip="1"' or '', '>' }
	for _, e in ipairs( entries ) do
		out[ #out + 1 ] = ( e[ 2 ]:gsub( '^<span ', '<span data-k="' .. C.esc( e[ 1 ] ) .. '" ', 1 ):gsub( ' style="[^"]*"', '', 1 ) )
	end
	out[ #out + 1 ] = '</span>'
	return table.concat( out )
end

---------------------------------------------------------------- the viewer's box

-- The size of one tile, as the custom property --t of the viewer, which is a size container: so many cqw
-- that the board (wood: its width in tiles) fills the viewer's width, rounded down to whole pixels, so that
-- every line and piece falls on whole pixels. The board takes it as its font size. Inline, because
-- TemplateStyles rejects container-type, cqw, custom properties and var() in font-size (the wikitext
-- sanitizer, which checks style attributes, allows them).
function C.tileStyle( wood )
	return 'container-type:inline-size;--t:round(down,' .. C.num( math.floor( 1e6 / wood ) / 1e4 ) .. 'cqw,1px)'
end

-- The whole viewer.
--   o.game     the game's prefix, e.g. 'cv': its class on the box and its board
--   o.width    the width (a CSS length), o.align, o.wood (the board's width in tiles, padding included)
--   o.head     the title and players (C.header); o.label the board's description for screen readers
--   o.w, o.h   the size of the board's grid, in tiles; o.grid its HTML (squares, lines, pieces)
--   o.anim     the slide time in ms (C.animation), as the viewer's data-anim, or nil
--   o.sound    true: the viewer's data-sound="yes" (sound=yes of the viewer; the script makes the sound)
--   o.boardClass   more classes of the board (the game's, for its coordinates)
--   o.navs     the captions when stepping, o.below a fixed board's caption; o.caption wikitext
-- Is a viewer of this width (em, px or %) narrower than `need` rem? An em is taken as 0.85 rem (the viewer's text is 90% of the
-- page's); a percentage is not known.
function C.narrow( width, need )
	if not need then return false end
	local v = tonumber( width:match( '^([%d.]+)em$' ) or '' )
	if v then return v * 0.85 < need end
	v = tonumber( width:match( '^([%d.]+)px$' ) or '' )
	return v and v / 16 < need or false
end

-- download=yes: the record as the viewer was given it (or the position), as the attribute data-record with the
-- extension of the file in data-ext, for the optional script to save as a file (board-keys.js adds the button).
-- Characters the parser or the attribute could take for markup are written as character references. Returns
-- the attributes, or '' without download=yes.
local MAXREC = 60000
function C.download( args, text, ext )
	if not C.flag( args.download, false ) then return '' end
	if not text or text == '' then C.fail( 'download=yes: there is nothing to download' ) end
	if #text > MAXREC then C.fail( 'download=yes: the record is longer than ' .. MAXREC .. ' characters' ) end
	text = text:gsub( '\r\n?', '\n' ):gsub( '[&<>"\'%[%]{}|~_\n]', function( c ) return '&#' .. c:byte() .. ';' end )
	return ' data-record="' .. text .. '" data-ext="' .. ext .. '"'
end

-- history=yes: the moves of the game as a column of nodes beside the board: a dot (in the colour of the side that
-- moved, for the games with sides) and the move as the game writes it; the node of the position shown is marked.
-- With the optional script board-keys.js a node is a button that goes to its position; without it the row is
-- the list of moves. o: gid, last, start (the position shown first), states, interactive, first ('light' or
-- 'dark': the side of the odd plies; nil: no dots), label function( s ) -> HTML or nil (default: the state's
-- text). Needs the buttons (controls). Returns '' when not asked for.
local MAXHIST = 400
function C.history( args, o )
	if not C.flag( args.history, false ) or not o.interactive then return '' end
	if o.last > MAXHIST then C.fail( 'history=yes: the game has more than ' .. MAXHIST .. ' positions' ) end
	local hs = C.trim( args.treesize )
	if hs then
		hs = tonumber( hs )
		-- written so that nan (tonumber reads it) fails too
		if not ( hs and hs >= 0.5 and hs <= 3 ) then C.fail( 'treesize=' .. tostring( args.treesize ) .. ': a number from 0.5 to 3' ) end
	end
	local out = { '<div class="bv-hist"', hs and ( ' data-hs="' .. C.num( hs ) .. '"' ) or '', ' role="group" aria-label="Moves">' }
	for s = 0, o.last do
		local text = s == 0 and 'start' or ( o.label and o.label( s ) ) or ( o.states[ s ] and o.states[ s ].text ) or tostring( s )
		local side = ( s > 0 and o.first ) and ( ( s % 2 == 1 ) == ( o.first == 'light' ) and ' bv-hl' or ' bv-hd' ) or ''
		out[ #out + 1 ] = '<span class="bv-hn' .. ( s == 0 and ' bv-hroot' or side ) .. ( s == o.start and ' bv-hcur' or '' ) .. '" data-s="' .. s .. '" role="button" tabindex="0">' .. text .. '</span>'
	end
	out[ #out + 1 ] = '</div>'
	return table.concat( out )
end

-- toolbar=yes (the default): the second row of buttons, under those that step. Empty, for the optional script board-drag.js (or
-- mahjong-play.js) to put the loop arrow back to the record in; it is not drawn while it is empty. toolbar=no leaves it out.
function C.tools( args, interactive )
	if not interactive or not C.flag( args.toolbar, true ) then return '' end
	return '<div class="bv-tools"></div>'
end

function C.viewer( o )
	return table.concat( {
		'<div class="bv ', o.game, o.align ~= 'none' and ( ' bv-' .. o.align ) or '', C.narrow( o.width, o.need ) and ' bv-lo' or '', ( o.history or '' ) ~= '' and ' bv-tree' or '',
		'" style="width:', o.width, ';', C.tileStyle( o.wood ), ( o.history or '' ) ~= '' and o.history:match( 'data%-hs="([%d.]+)"' ) and ( ';--hs:' .. o.history:match( 'data%-hs="([%d.]+)"' ) ) or '', '"', o.need and ( ' data-need="' .. C.num( o.need ) .. '"' ) or '', o.anim and ( ' data-anim="' .. o.anim .. '"' ) or '', o.sound and ' data-sound="yes"' or '', o.download or '', '>',
		o.head or '',
		'<div class="bv-frame"><div class="bv-board ', o.game, '-board', o.boardClass and ( ' ' .. o.boardClass ) or '', '" style="font-size:var(--t)">',
		'<div class="bv-grid" role="img" aria-label="', o.label, '" style="width:', C.num( o.w ), 'em;height:', C.num( o.h ), 'em">',
		o.grid, '</div></div>',
		o.navs or '',
		o.tools or '',
		o.history or '',
		'</div>',
		o.below or '',
		o.caption and ( '<div class="bv-caption">' .. o.caption .. '</div>' ) or '',
		'</div>',
	} )
end

-- The module's entry points, for a game: name (in errors), the stylesheets, and build( args ), which
-- returns the HTML and raises C.fail( msg ) on bad input. Returns the module table with _build (for
-- tests: the HTML without the stylesheet tags, or nil and the message) and main.
function C.module( name, styles, build )
	local p = {}
	function p._build( args )
		local ok, res = pcall( build, args )
		if ok then return res end
		if type( res ) == 'table' and res.viewer then return nil, res.msg end
		error( res, 0 )
	end
	function p.main( frame )
		local html, err = p._build( C.getArgs( frame ) )
		if not html then return '<strong class="error">' .. name .. ': ' .. C.esc( err ) .. '</strong>' end
		local tags = {}
		for _, src in ipairs( styles ) do
			tags[ #tags + 1 ] = frame:extensionTag( 'templatestyles', '', { src = src } )
		end
		return table.concat( tags ) .. html
	end
	return p
end

return C
