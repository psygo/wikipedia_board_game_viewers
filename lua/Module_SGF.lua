-- Module:SGF
-- A parser for SGF (Smart Game Format, FF[4]) game records, for other modules to require:
--
--   local SGF = require( 'Module:SGF' )
--   local games, err = SGF.parse( text )      -- nil and a message (with a line number) on bad input
--   local root = games[ 1 ]                    -- a collection can hold several games
--   local cols, rows = SGF.size( root )        -- SZ[19] or SZ[19:13]; 19 x 19 when absent
--   for _, node in ipairs( SGF.mainLine( root ) ) do
--       local v = SGF.value( node, 'B' )       -- first value of a property, or nil
--   end
--
-- A node is { props = { [ 'B' ] = { 'pd' }, [ 'AB' ] = { 'aa', 'bb' }, ... }, children = { node, ... } }.
-- Values have their escapes resolved (a backslash keeps the next character, a backslash before a line
-- break removes both) and line breaks normalized to "\n"; nothing else is changed. SGF.text and
-- SGF.simpleText format a value of the Text and SimpleText types for display.
--
-- Points are 0-based (col, row) from the top left; 'a'..'z' are 0..25 and 'A'..'Z' 26..51, so boards up
-- to 52 x 52. An empty move value, or 'tt' on a board of at most 19 x 19 (FF[3]), is a pass.
--
-- Not handled: the CA (charset) property (the text is taken as UTF-8, as on a wiki), game types other
-- than Go for points (GM[1]), and the FF[1]-FF[3] quirks beyond lowercase letters in property names.

local p = {}

local byte, sub, find = string.byte, string.sub, string.find

local LPAREN, RPAREN, SEMI, LBRACKET, RBRACKET, BACKSLASH = 40, 41, 59, 91, 93, 92

-- The line of position i in s, for error messages.
local function lineOf( s, i )
	local n = 1
	for _ in sub( s, 1, i - 1 ):gmatch( '\n' ) do n = n + 1 end
	return n
end

local function fail( s, i, msg )
	error( { sgf = true, msg = msg .. ' (line ' .. lineOf( s, i ) .. ')' }, 0 )
end

local function skipSpace( s, i )
	return find( s, '[^%s]', i ) or #s + 1
end

-- One value, s[i] == '['. Returns the value and the position after its ']'.
local function parseValue( s, i )
	local out, start = {}, i
	i = i + 1
	while true do
		local j = find( s, '[\\%]]', i )
		if not j then fail( s, start, 'unclosed property value' ) end
		out[ #out + 1 ] = sub( s, i, j - 1 )
		if byte( s, j ) == RBRACKET then return table.concat( out ), j + 1 end
		-- a backslash: a soft line break disappears, any other character is kept as it is
		local nxt = sub( s, j + 1, j + 1 )
		if nxt == '' then fail( s, start, 'unclosed property value' ) end
		if nxt ~= '\n' then out[ #out + 1 ] = nxt end
		i = j + 2
	end
end

-- One node, s[i] just after its ';'. Returns the node and the position after it.
local function parseNode( s, i )
	local props, node = {}, nil
	node = { props = props, children = {} }
	i = skipSpace( s, i )
	while true do
		local a, b = find( s, '^[%a]+', i )
		if not a then return node, i end
		-- FF[3] allowed lowercase letters in names (AddBlack = AB); only the capitals count
		local id = sub( s, a, b ):gsub( '%l', '' )
		if id == '' then fail( s, a, 'property name without capital letters' ) end
		i = skipSpace( s, b + 1 )
		if byte( s, i ) ~= LBRACKET then fail( s, i, 'property ' .. id .. ' without a value' ) end
		local values = props[ id ] or {}
		props[ id ] = values
		while byte( s, i ) == LBRACKET do
			local v
			v, i = parseValue( s, i )
			values[ #values + 1 ] = v
			i = skipSpace( s, i )
		end
	end
end

-- One game tree, s[i] == '('. Returns its first node and the position after its ')'.
-- A sequence of nodes becomes a chain (each node the only child of the one before); the tree's
-- variations become the children of the last node of the sequence.
local function parseTree( s, i )
	local start = i
	i = skipSpace( s, i + 1 )
	local first, last
	while byte( s, i ) == SEMI do
		local node
		node, i = parseNode( s, i + 1 )
		if last then last.children[ #last.children + 1 ] = node else first = node end
		last = node
		i = skipSpace( s, i )
	end
	if not first then fail( s, i, 'game tree without a node (";" expected)' ) end
	while byte( s, i ) == LPAREN do
		local child
		child, i = parseTree( s, i )
		last.children[ #last.children + 1 ] = child
		i = skipSpace( s, i )
	end
	if i > #s then fail( s, start, 'unclosed game tree ("(" without ")")' ) end
	if byte( s, i ) ~= RPAREN then fail( s, i, 'unexpected "' .. sub( s, i, i ) .. '"' ) end
	return first, i + 1
end

-- Parses SGF text. Returns a list of game trees (each its root node), or nil and a message.
-- Text before the first "(" and after the last game is ignored, as the specification allows.
function p.parse( text )
	if type( text ) ~= 'string' then return nil, 'no SGF text' end
	local s = text:gsub( '\r\n?', '\n' )
	local games = {}
	local ok, err = pcall( function ()
		local i = find( s, '(', 1, true )
		while i do
			local root
			root, i = parseTree( s, i )
			games[ #games + 1 ] = root
			i = skipSpace( s, i )
			if byte( s, i ) ~= LPAREN then break end
		end
	end )
	if not ok then
		if type( err ) == 'table' and err.sgf then return nil, err.msg end
		error( err, 0 )
	end
	if #games == 0 then return nil, 'no game found (an SGF record starts with "(;")' end
	return games
end

-- The first value of a property, or nil.
function p.value( node, id )
	local v = node.props[ id ]
	return v and v[ 1 ]
end

-- The nodes of the main line: the root and then always the first variation.
function p.mainLine( root )
	local line, node = {}, root
	while node do
		line[ #line + 1 ] = node
		node = node.children[ 1 ]
	end
	return line
end

-- Board size from SZ: "19" or "19:13" (columns:rows). Returns cols, rows, or nil and a message.
function p.size( root )
	local v = p.value( root, 'SZ' )
	if not v then return 19, 19 end
	local c, r = v:match( '^%s*(%d+)%s*:%s*(%d+)%s*$' )
	if not c then c = v:match( '^%s*(%d+)%s*$' ); r = c end
	c, r = tonumber( c ), tonumber( r )
	if not c or c < 1 or c > 52 or r < 1 or r > 52 then
		return nil, 'bad board size SZ[' .. v .. '] (1 to 52)'
	end
	return c, r
end

local function coord( b )
	if b >= 97 and b <= 122 then return b - 97 end -- a..z
	if b >= 65 and b <= 90 then return b - 39 end  -- A..Z = 26..51
end

-- A point value ("pd") as col, row. Returns nil for a pass ("" or "tt" on a board up to 19 x 19),
-- or nil and a message for a value that is not a point on this board.
function p.point( v, cols, rows )
	if v == '' or ( v == 'tt' and cols <= 19 and rows <= 19 ) then return nil end
	local c, r = coord( byte( v, 1 ) or 0 ), coord( byte( v, 2 ) or 0 )
	if #v ~= 2 or not c or not r then return nil, 'bad point "' .. v .. '"' end
	if c >= cols or r >= rows then return nil, 'point "' .. v .. '" is off the board' end
	return c, r
end

-- A list of point values, where "aa:cc" is the rectangle from aa to cc (a "compressed" list), as a
-- list of { col, row }. Returns nil and a message on a bad point.
function p.points( values, cols, rows )
	local out = {}
	for _, v in ipairs( values or {} ) do
		local a, b = v:match( '^(..):(..)$' )
		if a then
			local c1, r1 = p.point( a, cols, rows )
			local c2, r2 = p.point( b, cols, rows )
			if not c1 or not c2 then return nil, 'bad point list "' .. v .. '"' end
			for r = math.min( r1, r2 ), math.max( r1, r2 ) do
				for c = math.min( c1, c2 ), math.max( c1, c2 ) do out[ #out + 1 ] = { c, r } end
			end
		elseif v ~= '' then
			local c, r = p.point( v, cols, rows )
			if not c then return nil, r or ( 'bad point "' .. v .. '"' ) end
			out[ #out + 1 ] = { c, r }
		end
	end
	return out
end

-- A value of type Text (C, GC): line breaks kept, other white space as spaces, trimmed.
function p.text( v )
	if not v then return nil end
	return ( v:gsub( '[\t\v\f]', ' ' ):match( '^%s*(.-)%s*$' ) )
end

-- A value of type SimpleText (PB, EV, ...): all white space as single spaces, trimmed.
function p.simpleText( v )
	if not v then return nil end
	return ( v:gsub( '%s+', ' ' ):match( '^ ?(.-) ?$' ) )
end

return p
