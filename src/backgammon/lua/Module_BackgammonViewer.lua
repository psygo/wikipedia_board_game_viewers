-- Module:BackgammonViewer
-- A backgammon board for Wikipedia, drawn from a game written as a list of turns (the dice and the moves, as in
-- books and match files) or from a position: a viewer that steps through the turns checker by checker, or a fixed diagram. HTML and
-- TemplateStyles only: no image, no SVG and no script of its own (an optional gadget adds the arrow keys). The
-- stepping, the buttons and the box around the board come from Module:BoardCommon.
--
--   {{#invoke:BackgammonViewer|main |moves=1) 31: 8/5 6/5   52: 24/22 13/8 2) 43: 24/20 13/10 … }}
--   {{#invoke:BackgammonViewer|main |position=W 6:2 5:3 bar:1 off:9 / B 19:3 22:2 off:10 |controls=no }}
--
-- A turn is the two dice and the moves of the player who rolled them: "31: 8/5 6/5". A move is "from/to", the
-- points counted from the mover's side, 24 being the farthest point and 1 the one before the edge; "bar" is the
-- bar (where a hit checker enters, "bar/22") and "off" is bearing off ("3/off"); a "*" after a move marks a hit
-- ("13/11*"), "(2)" repeats a move ("13/11(2)": two checkers), and a chain "24/18/15" is one checker making
-- two steps. White moves first (from the right half, downwards: 24 → 1, the way a book draws it), then the
-- players alternate; a turn that cannot move is written without moves ("64: -"). The numbers "1)" are ignored.
-- Each step is checked as it is read: the mover has a checker there, nothing waits on the bar before it enters,
-- the step is one of the dice (or two dice, for doubles, up to four), the point is not held by two or more of
-- the other side's checkers, a checker hit is sent to the bar, and bearing off needs every checker in the home
-- board. The doubling cube: "double", "take" and "drop" (before the dice of the one who rolls next, or at the
-- end), checked (the cube starts in the middle, goes to the one who takes, only its owner can double again, up to
-- 64) and drawn (64 in the middle of its column, at the left, while nobody owns it, then on its owner's side; ringed,
-- with the value offered, between a double and the take or drop). A point shows five checkers at most, the fifth
-- with the number on the point when there are more. That the dice must be played in full when they can be is not checked.
--
-- Parameters (all optional but one of moves, page, position):
--   moves     the turns. A "|" inside must be written {{!}}; <nowiki>...</nowiki> around it is fine.
--   page      instead of moves: the title of a page whose whole text is the turns.
--   position  the position the turns start from: the side, W or B, then its checkers as "point:count" in its own
--             numbers, "bar:n" and "off:n"; then "/" and the other side. Default: the start.
--   turn      who rolls first: white (default) or black.
--   cube      the cube at the start: its value, 1 2 4 ... 64, and white or black if a side owns it ("2 black"). Default 1, in the middle.
--   move      the position shown first: after this many turns, 0 or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes when there are turns.
--   coords    yes/no: the numbers of the points, in White's numbering. Default no.
--   flip      yes/no: the board turned around, as Black sees it. Default no.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 2.4em per point.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.txt). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many checker moves « and » skip, default 10; no: no « ».
--   animation how long a piece takes to slide to its square with the optional script board-animate.js: 300, 300ms, 0.3s or no. Default 300 ms.
--   sound     yes/no: a short sound for each move (a lower one when a piece is taken), made by the optional script board-animate.js. Default no.
--   play      play=no leaves out what the optional script board-drag.js needs to let the reader play on from the board
--             (rolling the dice; the rules are in the script).
--   info      yes/no: the lines above the board, default yes.
--   title, white, black, date, result   wikitext for the lines above the board (a list of turns has none).
--   caption   wikitext under the board.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:BackgammonViewer/styles.css' }
local TILE = 2.4 -- default width of a point, in em of the viewer's text
local PAD = 0.5 -- the wood around the points, in tiles
local COLS, ROWS, STACK = 15, 12, 5 -- the grid: the cube's column, 6 points, the bar, 6 points and the tray; 5 checkers a stack
local START = 'W 24:2 13:5 8:3 6:5 / B 24:2 13:5 8:3 6:5'
local MSG = {
	name = 'BackgammonViewer',
	white = 'White', black = 'Black',
	whiteToMove = 'White to roll', blackToMove = 'Black to roll',
	board = 'Backgammon board',
	pips = '%s %d · %s %d pips',
	dance = '–',
}

---------------------------------------------------------------- the position

-- A position: pts[ 1..24 ] in White's numbering, + for a White checker and - for a Black one (Black's own
-- point p is 25 - p); bar and off count by side, 'w' or 'b'; turn is the side to roll.
local function other( side ) return side == 'w' and 'b' or 'w' end
local function absolute( side, p ) return side == 'w' and p or 25 - p end -- from the mover's numbering

local function parsePosition( text )
	local st = { pts = {}, bar = { w = 0, b = 0 }, off = { w = 0, b = 0 }, cube = { value = 1 } }
	for i = 1, 24 do st.pts[ i ] = 0 end
	local seen = {}
	for part in ( text .. '/' ):gmatch( '([^/]*)/' ) do
		local words = {}
		for w in part:gmatch( '%S+' ) do words[ #words + 1 ] = w end
		if #words > 0 then
			local side = words[ 1 ]:lower():match( '^([wb])' )
			if not side or not words[ 1 ]:lower():match( '^[wb]%a*$' ) then return nil, 'position: "' .. words[ 1 ]:sub( 1, 20 ) .. '" is not a side (W or B)' end
			if seen[ side ] then return nil, 'position: ' .. side:upper() .. ' twice' end
			seen[ side ] = true
			local total = 0
			for k = 2, #words do
				local where, n = words[ k ]:lower():match( '^(%w+):(%d+)$' )
				n = tonumber( n )
				if not where or n > 15 then return nil, 'position: "' .. words[ k ]:sub( 1, 20 ) .. '" is not point:count' end
				total = total + n
				if where == 'bar' then st.bar[ side ] = st.bar[ side ] + n
				elseif where == 'off' then st.off[ side ] = st.off[ side ] + n
				else
					local p = tonumber( where )
					if not p or p < 1 or p > 24 then return nil, 'position: "' .. words[ k ]:sub( 1, 20 ) .. '" is not a point' end
					local a = absolute( side, p )
					local v = side == 'w' and n or -n
					if st.pts[ a ] ~= 0 and ( st.pts[ a ] > 0 ) ~= ( v > 0 ) then return nil, 'position: both sides on one point' end
					st.pts[ a ] = st.pts[ a ] + v
				end
			end
			if total > 15 then return nil, 'position: more than 15 checkers for ' .. side:upper() end
		end
	end
	if not seen.w or not seen.b then return nil, 'position: give both sides, W … / B …' end
	-- the same point counted twice from the two sides would have mixed colours: caught above
	return st
end

local function copy( st )
	local n = { pts = {}, bar = { w = st.bar.w, b = st.bar.b }, off = { w = st.off.w, b = st.off.b }, cube = st.cube }
	for i = 1, 24 do n.pts[ i ] = st.pts[ i ] end
	return n
end

-- how many checkers a side has on the absolute point a (0 when the other side holds it)
local function held( st, side, a )
	local v = st.pts[ a ]
	if side == 'b' then v = -v end
	return v > 0 and v or 0
end

local function pips( st, side )
	local n = st.bar[ side ] * 25
	for p = 1, 24 do n = n + held( st, side, absolute( side, p ) ) * p end
	return n
end

local function allHome( st, side )
	if st.bar[ side ] > 0 then return false end
	for p = 7, 24 do
		if held( st, side, absolute( side, p ) ) > 0 then return false end
	end
	return true
end

-- one step of a checker from -> to ( mover's numbers; 25 is the bar, 0 is off ), with the dice left
local function step( st, side, from, to, dice, hit )
	if st.bar[ side ] > 0 and from ~= 25 then return nil, 'a checker waits on the bar' end
	if from == 25 then
		if st.bar[ side ] == 0 then return nil, 'nothing on the bar' end
	elseif from < 1 or from > 24 or held( st, side, absolute( side, from ) ) == 0 then
		return nil, 'no checker on ' .. from
	end
	if to > from or to == from then return nil, 'a checker moves toward its home, not ' .. from .. '/' .. ( to == 0 and 'off' or to ) end
	local dist, used = from - to, nil
	if to == 0 then
		if not allHome( st, side ) then return nil, 'cannot bear off before every checker is home' end
		for i, d in ipairs( dice ) do if d == from then used = i; break end end
		if not used then
			for p = from + 1, 6 do
				if held( st, side, absolute( side, p ) ) > 0 then return nil, 'a checker is farther back than ' .. from end
			end
			local best
			for i, d in ipairs( dice ) do if d > from and ( not best or d < dice[ best ] ) then best = i end end
			used = best
		end
	else
		for i, d in ipairs( dice ) do if d == dist then used = i; break end end
	end
	if not used then return nil, 'no die for ' .. from .. '/' .. ( to == 0 and 'off' or to ) end
	local nxt = copy( st )
	if from == 25 then nxt.bar[ side ] = nxt.bar[ side ] - 1
	else local a = absolute( side, from ); nxt.pts[ a ] = nxt.pts[ a ] + ( side == 'w' and -1 or 1 ) end
	local hitNow = false
	if to == 0 then nxt.off[ side ] = nxt.off[ side ] + 1
	else
		local a = absolute( side, to )
		local foe = held( st, other( side ), a )
		if foe >= 2 then return nil, 'the point ' .. to .. ' is blocked' end
		if foe == 1 then
			hitNow = true
			nxt.pts[ a ] = 0
			nxt.bar[ other( side ) ] = nxt.bar[ other( side ) ] + 1
		end
		nxt.pts[ a ] = nxt.pts[ a ] + ( side == 'w' and 1 or -1 )
	end
	if hit ~= nil and hit ~= hitNow then return nil, hit and 'no hit on ' .. to or 'this step hits' end
	local rest = {}
	for i, d in ipairs( dice ) do if i ~= used then rest[ #rest + 1 ] = d end end
	return nxt, rest, hitNow
end

-- The cube's words in a record: "double" ("redouble" and "doubles" too), "take", "drop".
local CUBE = { double = 'double', doubles = 'double', redouble = 'double', redoubles = 'double',
	take = 'take', takes = 'take', drop = 'drop', drops = 'drop' }

-- the turns of a record: { dice = { a, b }, text = '31: 8/5 6/5', steps = { { from, to, hit }, ... },
-- events = { 'double', 'take', ... } }. The cube's words that come after a turn's moves belong to the next
-- turn, which rolls after them; those at the end of the record make a turn of their own, without dice.
local function parseTurns( text )
	local turns = {}
	text = ( ' ' .. text ):gsub( '%s%d+%)', ' ' ) -- the numbers of the turns, "12)"
	local marks = {}
	local pos = 1
	while true do
		local s, e, a, b = text:find( '%f[%d]([1-6])%-?([1-6]):', pos )
		if not s then break end
		marks[ #marks + 1 ] = { s = s, e = e, a = tonumber( a ), b = tonumber( b ) }
		pos = e + 1
	end
	-- the words of a stretch of text: the moves, then the cube's events
	local function words( chunk, where )
		local moves, events = {}, {}
		for word in chunk:gmatch( '%S+' ) do
			local cube = CUBE[ word:lower():gsub( ',', '' ) ]
			if cube then
				events[ #events + 1 ] = cube
			elseif #events > 0 then
				return nil, nil, 'unexpected "' .. word:sub( 1, 20 ) .. '" after the cube ' .. where
			else
				moves[ #moves + 1 ] = word
			end
		end
		return moves, events
	end
	local lead = text:sub( 1, marks[ 1 ] and marks[ 1 ].s - 1 or #text )
	local moves0, pending, err = words( lead, 'before the first turn' )
	if err then return nil, err end
	if #marks == 0 and #moves0 > 0 then return nil, 'no turn like "31: 8/5 6/5" found' end
	if #moves0 > 0 then return nil, 'unexpected "' .. moves0[ 1 ]:sub( 1, 30 ) .. '" before the first turn' end
	for i, m in ipairs( marks ) do
		local body = text:sub( m.e + 1, marks[ i + 1 ] and marks[ i + 1 ].s - 1 or #text )
		local moves, events, err2 = words( body, 'in turn ' .. i )
		if err2 then return nil, err2 end
		local turn = { dice = { m.a, m.b }, steps = {}, events = pending, text = m.a .. m.b .. ':' .. ( #moves > 0 and ( ' ' .. table.concat( moves, ' ' ) ) or '' ) }
		pending = events
		for _, word in ipairs( moves ) do
			local w = word:gsub( ',', '' )
			if w ~= '-' and w:lower() ~= 'dance' and w ~= '–' and w ~= '' then
				local count = 1
				local c = w:match( '%((%d)%)%*?$' )
				if c then count = tonumber( c ); w = w:gsub( '%(%d%)', '' ) end
				local hit = nil
				if w:sub( -1 ) == '*' then hit = true; w = w:sub( 1, -2 ) end
				local pts = {}
				for part in ( w .. '/' ):gmatch( '([^/]*)/' ) do
					local lower = part:lower()
					local v = lower == 'bar' and 25 or ( lower == 'off' and 0 ) or ( part:match( '^%d+$' ) and tonumber( part ) )
					if not v then return nil, 'turn ' .. #turns + 1 .. ': "' .. word:sub( 1, 20 ) .. '" is not a move like 8/5' end
					pts[ #pts + 1 ] = v
				end
				if #pts < 2 then return nil, 'turn ' .. #turns + 1 .. ': "' .. word:sub( 1, 20 ) .. '" is not a move like 8/5' end
				for _ = 1, count do
					for k = 1, #pts - 1 do
						turn.steps[ #turn.steps + 1 ] = { pts[ k ], pts[ k + 1 ], k == #pts - 1 and hit or nil }
					end
				end
			end
		end
		turns[ #turns + 1 ] = turn
	end
	if #pending > 0 then turns[ #turns + 1 ] = { steps = {}, events = pending, text = '' } end
	return turns
end

local function sideName( side ) return side == 'w' and MSG.white or MSG.black end

-- play a record from a position, one state for each checker moved and each action on the cube (a turn that
-- cannot move is one state): the states 0 to #states, each with the move so far in its turn, the points it
-- touched, the dice of its turn and those left to play (left, while the turn goes on) and a label for the counter between the buttons, the number of turns done (1.5 when the second
-- checker of a turn of two has moved, so that the counter goes 1, 1.5, 2); ends[ i ], the last state of
-- turn i; and diceAt[ i ], the state where its dice appear (after the cube's actions before them).
local function replay( start, turns, first )
	local states = { [ 0 ] = { pos = start, turn = first, label = '0' } }
	local ends, diceAt = { [ 0 ] = 0 }, {}
	local st, side = start, first
	local played, over = 0, false -- the turns with dice so far; a dropped double
	for i, t in ipairs( turns ) do
		if over then fail( string.format( 'turn %d: the game is over, a double was dropped', i ) ) end
		local head = ( math.floor( ( played + ( first == 'b' and 1 or 0 ) ) / 2 ) + 1 ) .. ( side == 'w' and '.' or '…' )
		local words = {}
		local n = #t.events + #t.steps + ( t.dice and #t.steps == 0 and 1 or 0 )
		local k = 0
		local function push( fields )
			k = k + 1
			fields.pos, fields.by, fields.touched = st, side, fields.touched or {}
			fields.label = k == n and tostring( i ) or num( math.floor( ( i - 1 + k / n ) * 100 + 0.5 ) / 100 )
			fields.text = fields.text or ( head .. ' ' .. table.concat( words, ' ' ) )
			states[ #states + 1 ] = fields
		end
		for _, e in ipairs( t.events ) do
			local cube = st.cube
			local nxt = copy( st )
			if e == 'double' then
				if cube.offer then fail( string.format( 'turn %d: a double is already offered', i ) ) end
				if cube.owner and cube.owner ~= side then fail( string.format( 'turn %d: %s cannot double, the cube is on the other side', i, sideName( side ) ) ) end
				if cube.value >= 64 then fail( string.format( 'turn %d: the cube is at 64', i ) ) end
				nxt.cube = { value = cube.value, owner = cube.owner, offer = cube.value * 2 }
				words[ #words + 1 ] = 'double ' .. cube.value * 2
			elseif e == 'take' then
				if not cube.offer then fail( string.format( 'turn %d: take, but no double was offered', i ) ) end
				nxt.cube = { value = cube.offer, owner = other( side ) } -- the cube goes to the one who took it
				words[ #words + 1 ] = 'take'
			else
				if not cube.offer then fail( string.format( 'turn %d: drop, but no double was offered', i ) ) end
				nxt.cube = { value = cube.value, owner = cube.owner }
				words[ #words + 1 ] = 'drop · ' .. sideName( side ) .. ' wins ' .. cube.value .. ( cube.value == 1 and ' point' or ' points' )
				over = true
			end
			st = nxt
			push( { turn = side } )
		end
		if over and t.dice then fail( string.format( 'turn %d: the game is over, a double was dropped', i ) ) end
		if t.dice then
			diceAt[ i ] = #states + 1
			words[ #words + 1 ] = t.dice[ 1 ] .. t.dice[ 2 ] .. ':'
			if st.cube.offer then fail( string.format( 'turn %d: rolling with a double still offered', i ) ) end
			local dice = { t.dice[ 1 ], t.dice[ 2 ] }
			if dice[ 1 ] == dice[ 2 ] then dice = { dice[ 1 ], dice[ 1 ], dice[ 1 ], dice[ 1 ] } end
			local m = #t.steps
			for j, s in ipairs( t.steps ) do
				local nxt, rest, hit = step( st, side, s[ 1 ], s[ 2 ], dice, s[ 3 ] )
				if not nxt then fail( string.format( 'turn %d (%s): %s', i, t.text:sub( 1, 40 ), rest ) ) end
				st, dice = nxt, rest
				local touched = {}
				for _, p in ipairs( { s[ 1 ], s[ 2 ] } ) do
					if p >= 1 and p <= 24 then touched[ #touched + 1 ] = absolute( side, p ) end
				end
				words[ #words + 1 ] = ( s[ 1 ] == 25 and 'bar' or s[ 1 ] ) .. '/' .. ( s[ 2 ] == 0 and 'off' or s[ 2 ] ) .. ( hit and '*' or '' )
				push( { turn = j == m and other( side ) or side, dice = t.dice, touched = touched, left = j < m and rest or nil } )
			end
			if m == 0 then
				push( { turn = other( side ), dice = t.dice, text = head .. ' ' .. table.concat( words, ' ' ) .. ' ' .. MSG.dance } )
			end
			side = other( side )
			played = played + 1
		end
		ends[ i ] = #states
	end
	return states, #states, ends, diceAt
end

local function describe( st )
	local out = {}
	for _, side in ipairs( { 'w', 'b' } ) do
		local list = {}
		for p = 24, 1, -1 do
			local n = held( st, side, absolute( side, p ) )
			if n > 0 then list[ #list + 1 ] = p .. ( n > 1 and ( '×' .. n ) or '' ) end
		end
		if st.bar[ side ] > 0 then list[ #list + 1 ] = 'bar×' .. st.bar[ side ] end
		if st.off[ side ] > 0 then list[ #list + 1 ] = 'off×' .. st.off[ side ] end
		out[ #out + 1 ] = ( side == 'w' and MSG.white or MSG.black ) .. ': ' .. table.concat( list, ', ' ) .. '.'
	end
	local cube = st.cube
	out[ #out + 1 ] = 'Cube: ' .. cube.value .. ( cube.owner and ( ', ' .. ( cube.owner == 'w' and MSG.white or MSG.black ) .. ' owns it' ) or ', in the middle' ) ..
		( cube.offer and ( '; a double to ' .. cube.offer .. ' is offered' ) or '' ) .. '.'
	return table.concat( out, ' ' )
end

---------------------------------------------------------------- drawing

local function build( args )
	local record
	if trim( args.moves ) or trim( args[ 1 ] ) or trim( args.page ) then record = C.record( args, 'moves' ) end
	if not record and not trim( args.position ) then fail( 'no record: give moves=, page= or position=' ) end
	local start, err = parsePosition( trim( args.position ) or START )
	if not start then fail( err ) end
	local cubeArg = trim( args.cube )
	if cubeArg then
		local v, who = cubeArg:lower():match( '^(%d+)%s*(%a*)$' )
		v = tonumber( v )
		local okValue = v and ( { [ 1 ] = true, [ 2 ] = true, [ 4 ] = true, [ 8 ] = true, [ 16 ] = true, [ 32 ] = true, [ 64 ] = true } )[ v ]
		who = who or ''
		local owner = who:match( '^w' ) and 'w' or ( who:match( '^b' ) and 'b' ) or nil
		if not okValue or ( who ~= '' and not owner ) then fail( 'cube=' .. cubeArg:sub( 1, 20 ) .. ': 1, 2, 4 ... 64, then white or black if the cube is on a side' ) end
		start.cube = { value = v, owner = owner }
	end
	local first = ( trim( args.turn ) or 'white' ):lower():match( '^b' ) and 'b' or 'w'
	local turns = {}
	if record then
		turns, err = parseTurns( record )
		if not turns then fail( err ) end
	end
	local states, last, ends, diceAt = replay( start, turns, first )
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = ends[ C.findState( args.move, #turns, interactive and '0' or 'end' ) ] -- move= counts turns
	local flip = C.flag( args.flip, false )
	local coords = C.flag( args.coords, false )
	local gid = C.makeId( args )

	-- cells: x 0..14 (the cube's column is 0, the bar 7, the tray of the checkers borne off 14), y 0..11, from the
	-- top left of White's view; the board turned around for flip. A point's column and half, and its triangle:
	local function xy( x, y ) if flip then return COLS - 1 - x, ROWS - 1 - y end return x, y end
	local function pointCell( p ) -- the column and the half ( 'top' or 'bottom' ) of the point in White's view
		if p >= 13 then local c = p - 13; return c < 6 and c + 1 or c + 2, 'top' end
		local c = 12 - p; return c < 6 and c + 1 or c + 2, 'bottom'
	end
	local function style( x, y )
		local X, Y = xy( x, y )
		return 'left:' .. num( X ) .. 'em;top:' .. num( Y ) .. 'em'
	end
	local function attr( classes, id ) return classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) end

	-- where each checker stands: a key for every place that can hold one, its column, its half of the board (in
	-- White's view) and its place in the stack, from the edge of the board
	local cellOf, squares = {}, {}
	for p = 1, 24 do
		local x, half = pointCell( p )
		for level = 1, STACK do
			local key = 'p' .. p .. '_' .. level
			cellOf[ key ] = { x, half, level }
			squares[ #squares + 1 ] = key
		end
	end
	for _, side in ipairs( { 'b', 'w' } ) do
		for level = 1, STACK do
			local key = 'r' .. side .. level
			cellOf[ key ] = { 7, side == 'b' and 'top' or 'bottom', level }
			squares[ #squares + 1 ] = key
		end
	end
	cellOf.ob, cellOf.ow = { 14, 'top', 1 }, { 14, 'bottom', 1 }
	squares[ #squares + 1 ] = 'ob'
	squares[ #squares + 1 ] = 'ow'
	squares[ #squares + 1 ] = 'cube'

	local boards = {}
	local function stack( b, keyOf, side, n )
		for level = 1, math.min( n, STACK ) do
			b[ keyOf( level ) ] = side .. ( level == STACK and n > STACK and n or '' )
		end
	end
	for s = 0, last do
		local st, b = states[ s ].pos, {}
		for p = 1, 24 do
			local v = st.pts[ p ]
			if v ~= 0 then stack( b, function( l ) return 'p' .. p .. '_' .. l end, v > 0 and 'w' or 'b', math.abs( v ) ) end
		end
		for _, side in ipairs( { 'w', 'b' } ) do
			stack( b, function( l ) return 'r' .. side .. l end, side, st.bar[ side ] )
			if st.off[ side ] > 0 then b[ 'o' .. side ] = side .. st.off[ side ] end
		end
		local cube = st.cube
		b.cube = cube.value .. ',' .. ( cube.owner or '-' ) .. ',' .. ( cube.offer or '' )
		boards[ s ] = b
	end

	-- the doubling cube, in its column at the left (the bar is for the checkers that were hit, the tray at the right
	-- for those borne off): in the middle, with 64 on its face, while nobody owns it; on its owner's side once
	-- taken; showing the value offered (with a ring) from the double to the take
	local function drawCube( v, classes, id )
		local value, owner, offer = v:match( '^(%d+),([w%-b]),(%d*)$' )
		value = tonumber( value )
		local x, y, face = 0, 5.5, value == 1 and 64 or value
		if offer ~= '' then face = tonumber( offer )
		elseif owner == 'w' then y = ROWS - 2
		elseif owner == 'b' then y = 1 end
		return '<span class="gv-q' .. ( offer ~= '' and ' gv-qo' or '' ) .. attr( classes, id ) .. ' style="' .. style( x, y ) ..
			'"><i>' .. face .. '</i></span>'
	end

	-- a checker: in the cell at the edge of the board (top or bottom on the screen), moved into its stack by the
	-- class of its level (gv-a from the top, gv-u from the bottom)
	local function checkerHTML( side, x, half, level, off, n, classes, id )
		local top = ( half == 'top' ) ~= flip
		return '<span class="gv-c ' .. ( side == 'w' and 'gv-w' or 'gv-b' ) .. ( off and ' gv-o' or '' ) .. ( top and ' gv-a' or ' gv-u' ) .. level ..
			attr( classes, id ) .. ' style="' .. style( x, half == 'top' and 0 or ROWS - 1 ) .. '">' .. ( n and n ~= '' and ( '<i>' .. n .. '</i>' ) or '' ) .. '</span>'
	end
	local function drawChecker( key, v, classes, id )
		if key == 'cube' then return drawCube( v, classes, id ) end
		local side, n = v:match( '^(%a)(%d*)$' )
		local c = cellOf[ key ]
		return checkerHTML( side, c[ 1 ], c[ 2 ], c[ 3 ], key:sub( 1, 1 ) == 'o', n, classes, id )
	end

	local items = {}
	for s = 1, last do
		local st = states[ s ]
		local done = {}
		for _, a in ipairs( st.touched ) do
			if not done[ a ] then
				done[ a ] = true
				local x, half = pointCell( a )
				local X = xy( x, 0 )
				local top = ( half == 'top' ) ~= flip
				local Y = top and 0 or ROWS - STACK
				items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
					return '<span class="gv-h ' .. ( top and 'gv-tt' or 'gv-tb' ) .. attr( classes, id ) ..
						' style="left:' .. num( X ) .. 'em;top:' .. num( Y ) .. 'em"></span>'
				end }
			end
		end
	end
	-- the dice that were rolled stay on the board during the whole turn, in the half of the one who rolled them
	for i = 1, #turns do
		if turns[ i ].dice then
			local st = states[ diceAt[ i ] ]
			local dx = st.by == 'w' and 9.5 or 3.5
			for k = 1, 2 do
				local X, Y = xy( dx + ( k - 1 ) * 1.5, 5.5 )
				items[ #items + 1 ] = { born = diceAt[ i ], died = ends[ i ] + 1 <= last and ends[ i ] + 1 or nil, draw = function( classes, id )
					return '<span class="gv-d ' .. ( st.by == 'w' and 'gv-w' or 'gv-b' ) .. attr( classes, id ) ..
						' style="left:' .. num( X ) .. 'em;top:' .. num( Y ) .. 'em"><i>' .. st.dice[ k ] .. '</i></span>'
				end }
			end
		end
	end
	for _, it in ipairs( C.itemsFromBoards( boards, last, squares, drawChecker ) ) do items[ #items + 1 ] = it end

	-- the positions and the pieces for the script that lets the reader play (board-drag.js): play=no leaves them out.
	-- A position is "turn, the 24 points in White's numbering (+ White, - Black), bar W,B, off W,B, the dice rolled,
	-- the dice left to play", separated by spaces, the dice "-" when the one to move has not rolled yet. The palette: a checker of
	-- each side for each level of a stack at the top and at the bottom of the screen (wt1 ... bb5), the two that
	-- have borne off (wo, bo), a die of each side (dw, db) and the mark of a point of the last move (ht, hb).
	local pal = ''
	if C.flag( args.play, true ) then
		local payloads = {}
		for s = 0, last do
			local st = states[ s ]
			local pos = st.pos
			local left = st.left and table.concat( st.left ) or ''
			payloads[ s ] = st.turn .. ' ' .. table.concat( pos.pts, ',' ) .. ' ' .. pos.bar.w .. ',' .. pos.bar.b .. ' ' ..
				pos.off.w .. ',' .. pos.off.b .. ' ' .. ( left ~= '' and st.dice and ( st.dice[ 1 ] .. st.dice[ 2 ] ) or '-' ) .. ' ' .. ( left ~= '' and left or '-' )
		end
		for _, it in ipairs( C.playItems( payloads, last ) ) do items[ #items + 1 ] = it end
		local entries = {}
		for _, side in ipairs( { 'w', 'b' } ) do
			for _, half in ipairs( { 't', 'b' } ) do
				for level = 1, STACK do
					-- the half on the screen: checkerHTML turns White's half for flip, so it is given the other one
					local white = ( ( half == 't' ) ~= flip ) and 'top' or 'bottom'
					entries[ #entries + 1 ] = { side .. half .. level, checkerHTML( side, 0, white, level, false, nil, '', nil ) }
				end
			end
			entries[ #entries + 1 ] = { side .. 'o', checkerHTML( side, 0, side == 'w' and 'bottom' or 'top', 1, true, nil, '', nil ) }
			entries[ #entries + 1 ] = { 'd' .. side, '<span class="gv-d ' .. ( side == 'w' and 'gv-w' or 'gv-b' ) .. '"><i></i></span>' }
		end
		entries[ #entries + 1 ] = { 'ht', '<span class="gv-h gv-tt"></span>' }
		entries[ #entries + 1 ] = { 'hb', '<span class="gv-h gv-tb"></span>' }
		pal = C.palette( flip, entries )
	end

	-- the points, the bar and the trays; the numbers of the points with coords
	local grid = { '<span class="gv-fr"></span>' }
	for p = 1, 24 do
		local x, half = pointCell( p )
		local X = xy( x, 0 )
		local top = ( half == 'top' ) ~= flip
		local Y = top and 0 or ROWS - STACK
		grid[ #grid + 1 ] = '<span class="gv-t ' .. ( top and 'gv-tt' or 'gv-tb' ) .. ' gv-t' .. p % 2 ..
			'" style="left:' .. num( X ) .. 'em;top:' .. num( Y ) .. 'em"></span>'
	end
	local bx = xy( 7, 0 )
	grid[ #grid + 1 ] = '<span class="gv-bar" style="left:' .. num( bx ) .. 'em"></span>'
	local tx = xy( 14, 0 )
	grid[ #grid + 1 ] = '<span class="gv-tray" style="left:' .. num( tx ) .. 'em"></span>'
	local qx = xy( 0, 0 )
	grid[ #grid + 1 ] = '<span class="gv-tray" style="left:' .. num( qx ) .. 'em"></span>' -- the cube's column
	if coords then
		for p = 1, 24 do
			local x, half = pointCell( p )
			local X, Y = xy( x, half == 'top' and -1 or ROWS )
			grid[ #grid + 1 ] = '<span class="gv-n" style="left:' .. num( X ) .. 'em;top:' .. num( Y ) .. 'em"><i>' .. p .. '</i></span>'
		end
	end
	local function rest( s )
		local st = states[ s ]
		local left = st.text or ( st.turn == 'w' and MSG.whiteToMove or MSG.blackToMove )
		return C.status( left, string.format( MSG.pips, MSG.white, pips( st.pos, 'w' ), MSG.black, pips( st.pos, 'b' ) ) ) ..
			( s == s0 and C.screenReader( describe( st.pos ) ) or '' )
	end

	local navs, below, layers
	local all = items
	if interactive then
		layers, navs = C.stepper( { gid = gid, last = last, start = s0, items = all, rest = rest, jump = C.jump( args ),
			label = function( n ) return states[ n ].label end } )
	else
		layers, below = C.fixed( all, s0 ), ''
	end

	local head = ''
	if C.flag( args.info, true ) then
		local meta = {}
		if trim( args.date ) then meta[ #meta + 1 ] = trim( args.date ) end
		if trim( args.result ) then meta[ #meta + 1 ] = trim( args.result ) end
		head = C.header( trim( args.title ), {
			{ dot = 'light', name = trim( args.white ), label = MSG.white },
			{ dot = 'dark', name = trim( args.black ), label = MSG.black },
		}, meta, interactive and #turns or nil )
	end
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive } ),
		download = C.download( args, record or trim( args.position ), 'txt' ),
		game = 'gv', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( ( COLS - 1 ) * TILE ) .. 'em' ), align = C.align( args ),
		wood = COLS + 2 * PAD, boardClass = coords and 'gv-xy' or nil,
		head = head, label = MSG.board, w = COLS, h = ROWS, grid = table.concat( grid ) .. layers .. pal,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._parsePosition, p._parseTurns, p._replay, p._step, p._START, p._pips = parsePosition, parseTurns, replay, step, START, pips
return p
