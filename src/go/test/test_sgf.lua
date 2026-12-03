-- Tests of Module:SGF. Run through src/go/test/test.lua.
local h = require( 'harness' )
local SGF = require( 'Module:SGF' )
local eq, check = h.eq, h.check

---------------------------------------------------------------- structure
local games = assert( SGF.parse( '(;GM[1]FF[4]SZ[19];B[pd];W[dp])' ) )
eq( 'one game', #games, 1 )
local line = SGF.mainLine( games[ 1 ] )
eq( 'main line has root and two moves', #line, 3 )
eq( 'root property', SGF.value( line[ 1 ], 'SZ' ), '19' )
eq( 'first move', SGF.value( line[ 2 ], 'B' ), 'pd' )
eq( 'second move', SGF.value( line[ 3 ], 'W' ), 'dp' )
eq( 'missing property', SGF.value( line[ 3 ], 'B' ), nil )

-- variations: the main line follows the first one
games = assert( SGF.parse( '(;SZ[9];B[ee](;W[cc];B[gg])(;W[gc]))' ) )
line = SGF.mainLine( games[ 1 ] )
eq( 'variation main line length', #line, 4 )
eq( 'variation main line', SGF.value( line[ 3 ], 'W' ) .. SGF.value( line[ 4 ], 'B' ), 'ccgg' )
eq( 'second variation kept', SGF.value( line[ 2 ].children[ 2 ], 'W' ), 'gc' )

-- a main line written as nested trees, as some programs do
local nested = '(;SZ[19]'
for i = 1, 300 do nested = nested .. '(;B[aa]' end
nested = nested .. string.rep( ')', 301 )
games = assert( SGF.parse( nested ) )
eq( 'deeply nested main line', #SGF.mainLine( games[ 1 ] ), 301 )

-- a collection, junk around it, white space everywhere
games = assert( SGF.parse( 'header junk\n( ;SZ[9] ; B [ee] )\n\n(;SZ[13];W[aa])trailing' ) )
eq( 'collection of two', #games, 2 )
eq( 'second game', SGF.value( games[ 2 ], 'SZ' ), '13' )
eq( 'white space between name and value', SGF.value( SGF.mainLine( games[ 1 ] )[ 2 ], 'B' ), 'ee' )

---------------------------------------------------------------- values
games = assert( SGF.parse( '(;C[a \\] b \\\\ c\\:d]GN[soft\\\nbreak]PB[x\r\ny])' ) )
local root = games[ 1 ]
eq( 'escaped bracket and backslash', SGF.value( root, 'C' ), 'a ] b \\ c:d' )
eq( 'soft line break removed', SGF.value( root, 'GN' ), 'softbreak' )
eq( 'CRLF normalized', SGF.value( root, 'PB' ), 'x\ny' )
eq( 'simple text joins lines', SGF.simpleText( SGF.value( root, 'PB' ) ), 'x y' )
eq( 'text keeps lines', SGF.text( 'one\n\ttwo  ' ), 'one\n two' )
eq( 'simple text squeezes', SGF.simpleText( '  a \n\n b  ' ), 'a b' )

games = assert( SGF.parse( '(;AB[aa][bb]\n  [cc]AW[dd])' ) )
eq( 'several values', #games[ 1 ].props.AB, 3 )
games = assert( SGF.parse( '(;C[one]C[two])' ) )
eq( 'repeated property appends', table.concat( games[ 1 ].props.C, '+' ), 'one+two' )
games = assert( SGF.parse( '(;AddBlack[aa]GaMe[1])' ) )
eq( 'FF[3] lowercase letters in names', SGF.value( games[ 1 ], 'AB' ), 'aa' )
eq( 'FF[3] GaMe', SGF.value( games[ 1 ], 'GM' ), '1' )
games = assert( SGF.parse( '(;C[])' ) )
eq( 'empty value', SGF.value( games[ 1 ], 'C' ), '' )
games = assert( SGF.parse( '(;PB[李昌鎬]C[(;B[aa\\]) inside a value])' ) )
eq( 'UTF-8 value', SGF.value( games[ 1 ], 'PB' ), '李昌鎬' )
eq( 'brackets and parentheses inside a value', SGF.value( games[ 1 ], 'C' ), '(;B[aa]) inside a value' )

---------------------------------------------------------------- sizes and points
local function size( sz ) return SGF.size( assert( SGF.parse( '(;' .. sz .. ')' ) )[ 1 ] ) end
local c, r = size( '' )
eq( 'default size', c .. 'x' .. r, '19x19' )
c, r = size( 'SZ[9]' )
eq( 'square size', c .. 'x' .. r, '9x9' )
c, r = size( 'SZ[19:13]' )
eq( 'rectangular size', c .. 'x' .. r, '19x13' )
c, r = size( 'SZ[53]' )
eq( 'too big', c, nil )
check( 'too big says why', r:find( '1 to 52', 1, true ) ~= nil, r )
c = size( 'SZ[x]' )
eq( 'not a size', c, nil )

c, r = SGF.point( 'pd', 19, 19 )
eq( 'point col', c, 15 ); eq( 'point row', r, 3 )
c, r = SGF.point( 'aa', 19, 19 )
eq( 'corner', c .. ',' .. r, '0,0' )
c, r = SGF.point( 'Aa', 52, 52 )
eq( 'capital letters are 26 and up', c, 26 )
eq( 'empty is a pass', SGF.point( '', 19, 19 ), nil )
c, r = SGF.point( 'tt', 19, 19 )
check( 'tt is a pass on 19x19', c == nil and r == nil )
c, r = SGF.point( 'tt', 21, 21 )
eq( 'tt is a point on 21x21', c, 19 )
c, r = SGF.point( 'ss', 9, 9 )
check( 'off the board', c == nil and r ~= nil and r:find( 'off the board', 1, true ) ~= nil, tostring( r ) )
c, r = SGF.point( 'a', 19, 19 )
check( 'one letter is bad', c == nil and r ~= nil, tostring( r ) )

local pts = assert( SGF.points( { 'aa:cb', 'ee' }, 19, 19 ) )
eq( 'compressed list expands', #pts, 7 )
eq( 'compressed list order', pts[ 4 ][ 1 ] .. pts[ 4 ][ 2 ], '01' )
pts = assert( SGF.points( { 'cb:aa' }, 19, 19 ) )
eq( 'reversed rectangle', #pts, 6 )
local bad, err = SGF.points( { 'aa:zz' }, 19, 19 )
check( 'bad rectangle', bad == nil and err ~= nil )
eq( 'empty list', #assert( SGF.points( nil, 19, 19 ) ), 0 )

---------------------------------------------------------------- errors (a message with a line, never a crash)
local function bad( name, text, needle )
	local res, msg = SGF.parse( text )
	check( name .. ' fails', res == nil, 'parsed' )
	check( name .. ' says why', type( msg ) == 'string' and msg:find( needle, 1, true ) ~= nil, tostring( msg ) )
end
bad( 'nothing', '', 'no game found' )
bad( 'not a string', nil, 'no SGF text' )
bad( 'no node', '()', 'without a node' )
bad( 'unclosed value', '(;C[abc', 'unclosed property value (line 1)' )
bad( 'unclosed tree', '(;B[aa]\n;W[bb]', 'unclosed game tree' )
bad( 'value without name', '(;[aa])', 'unexpected "["' )
bad( 'name without value', '(;B\n\n;W[aa])', 'property B without a value (line 3)' )
bad( 'lowercase name', '(;add[aa])', 'without capital letters' )
bad( 'trailing backslash', '(;C[a\\', 'unclosed property value' )

---------------------------------------------------------------- the demo records
for _, name in ipairs( { 'kisei_1983_game7', 'tsumego', 'kim_eunji_vs_lee_jihyeon', 'honinbo_81_game4' } ) do
	local g, e = SGF.parse( h.read( 'src/go/data/' .. name .. '.sgf' ) )
	check( 'parses src/go/data/' .. name .. '.sgf', g ~= nil, e )
end
line = SGF.mainLine( SGF.parse( h.read( 'src/go/data/kisei_1983_game7.sgf' ) )[ 1 ] )
eq( 'Kisei 1983: root and 268 moves', #line, 269 )
eq( 'Kisei 1983: player', SGF.value( line[ 1 ], 'PW' ), 'Cho Chikun' )
eq( 'Kisei 1983: last move', SGF.value( line[ 269 ], 'W' ), 'ff' )
