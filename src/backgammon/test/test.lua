-- Run: luajit src/backgammon/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/backgammon/lua/Module_BackgammonViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local GAME = h.read( 'src/backgammon/data/opening_game.txt' )
local START = assert( p._parsePosition( p._START ) )
local function pos( text ) return assert( p._parsePosition( text ) ) end

---------------------------------------------------------------- the position
do
	eq( 'start: White has 2 on point 24', START.pts[ 24 ], 2 )
	eq( 'start: White has 5 on point 13', START.pts[ 13 ], 5 )
	eq( 'start: Black\'s 24 is White\'s 1', START.pts[ 1 ], -2 )
	eq( 'start: Black\'s 13 is White\'s 12', START.pts[ 12 ], -5 )
	eq( 'start: pips', p._pips( START, 'w' ), 167 )
	eq( 'start: Black\'s pips', p._pips( START, 'b' ), 167 )
	local st = pos( 'W 6:2 bar:1 off:12 / B 1:3 off:12' )
	eq( 'bar', st.bar.w, 1 )
	eq( 'off', st.off.w, 12 )
	eq( 'Black\'s 1 is White\'s 24', st.pts[ 24 ], -3 )
	eq( 'pips with the bar', p._pips( st, 'w' ), 25 + 12 )
	check( 'both sides on one point', not p._parsePosition( 'W 6:2 / B 19:1' ) ) -- Black's 19 is White's 6
	check( 'not a side', not p._parsePosition( 'X 6:2 / B 19:1' ) )
	check( 'a point out of range', not p._parsePosition( 'W 25:2 / B 1:1' ) )
	check( 'more than 15', not p._parsePosition( 'W 6:10 5:6 / B 1:1' ) )
	check( 'one side only', not p._parsePosition( 'W 6:2' ) )
end

---------------------------------------------------------------- the turns
do
	local t = assert( p._parseTurns( '1) 31: 8/5 6/5   41: 24/23 13/9 2) 64: 24/18/14' ) )
	eq( 'three turns', #t, 3 )
	eq( 'the dice', t[ 1 ].dice[ 1 ] * 10 + t[ 1 ].dice[ 2 ], 31 )
	eq( 'two steps', #t[ 1 ].steps, 2 )
	eq( 'a chain is two steps', #t[ 3 ].steps, 2 )
	eq( 'a chain: the middle point', t[ 3 ].steps[ 1 ][ 2 ], 18 )
	local m = assert( p._parseTurns( '66: 24/18(2) 13/7(2)' ) )
	eq( 'a repeated move', #m[ 1 ].steps, 4 )
	local x = assert( p._parseTurns( '53: bar/22* 6/off' ) )
	eq( 'bar is 25', x[ 1 ].steps[ 1 ][ 1 ], 25 )
	eq( 'a hit is marked', x[ 1 ].steps[ 1 ][ 3 ], true )
	eq( 'off is 0', x[ 1 ].steps[ 2 ][ 2 ], 0 )
	eq( 'a dance', #assert( p._parseTurns( '64: -' ) )[ 1 ].steps, 0 )
	eq( 'dice with a dash', assert( p._parseTurns( '6-4: 24/18' ) )[ 1 ].dice[ 1 ], 6 )
	check( 'no turn', not p._parseTurns( 'hello' ) )
	check( 'not a move', not p._parseTurns( '31: 8-5' ) )
	check( 'text before the first turn', not p._parseTurns( 'x 31: 8/5' ) )
end

---------------------------------------------------------------- the rules
do
	local function ok( name, st, side, from, to, dice, hit )
		local nxt, rest, h2 = p._step( st, side, from, to, dice, hit )
		check( name, nxt ~= nil, tostring( rest ) )
		return nxt, rest, h2
	end
	local function no( name, st, side, from, to, dice, needle )
		local nxt, why = p._step( st, side, from, to, dice, nil )
		check( name, nxt == nil and ( not needle or tostring( why ):find( needle, 1, true ) ), tostring( why ) )
	end
	local n, rest = ok( 'a step', START, 'w', 8, 5, { 3, 1 } )
	eq( 'it moves a checker', n.pts[ 5 ], 1 )
	eq( 'it leaves the point', n.pts[ 8 ], 2 )
	eq( 'it uses the die', #rest, 1 )
	eq( 'the die left is the other', rest[ 1 ], 1 )
	no( 'a point held by two', START, 'w', 13, 12, { 1, 2 }, 'blocked' ) -- Black's 13 is White's 12
	no( 'no die for it', START, 'w', 8, 5, { 4, 1 }, 'no die' )
	no( 'no checker there', START, 'w', 7, 5, { 2, 1 }, 'no checker' )
	no( 'backward', START, 'w', 8, 9, { 1, 2 }, 'toward' )
	local hn, _, hit = ok( 'a hit', pos( 'W 8:1 6:1 / B 20:1 5:1' ), 'w', 8, 5, { 3 }, true )
	check( 'a hit is reported', hit == true )
	eq( 'the hit checker is on the bar', hn.bar.b, 1 )
	eq( 'the hitter holds the point', hn.pts[ 5 ] ~= 0 and hn.pts[ 5 ] > 0 and 1, 1 )
	local nh = p._step( pos( 'W 8:1 / B 24:1' ), 'w', 8, 5, { 3 }, true )
	check( 'a star without a hit', nh == nil )
	-- the bar
	local barPos = pos( 'W 8:1 bar:1 / B 24:1' )
	no( 'the bar comes first', barPos, 'w', 8, 5, { 3 }, 'bar' )
	local en = ok( 'entering from the bar', barPos, 'w', 25, 22, { 3 } )
	eq( 'bar is empty after', en.bar.w, 0 )
	no( 'entering on a blocked point', pos( 'W bar:1 / B 3:2' ), 'w', 25, 22, { 3 }, 'blocked' ) -- Black's 3 is White's 22
	no( 'nothing on the bar', START, 'w', 25, 22, { 3 }, 'bar' )
	-- bearing off
	local home = pos( 'W 6:2 3:1 / B 24:1' )
	ok( 'bearing off with the exact die', home, 'w', 6, 0, { 6 } )
	no( 'not all at home', START, 'w', 6, 0, { 6 }, 'home' )
	ok( 'a larger die bears off the farthest', pos( 'W 3:1 2:1 / B 24:1' ), 'w', 3, 0, { 5 } )
	no( 'a larger die with a farther checker', pos( 'W 5:1 2:1 / B 24:1' ), 'w', 2, 0, { 3 }, 'farther' )
	no( 'a smaller die does not bear off', home, 'w', 6, 0, { 5 }, 'no die' )
	-- Black moves the other way
	local bn = ok( 'a Black step', START, 'b', 13, 9, { 4 } )
	eq( 'Black\'s 13 is White\'s 12, 9 is 16', bn.pts[ 16 ], -1 )
	eq( 'and it left White\'s 12', bn.pts[ 12 ], -4 )
end

---------------------------------------------------------------- the game
do
	local turns = assert( p._parseTurns( GAME ) )
	eq( 'the game has 7 turns', #turns, 7 )
	local states, last, ends = p._replay( START, turns, 'w' )
	eq( 'replay: a state for each checker moved', last, 14 )
	eq( 'replay: turn 7 ends at the last state', ends[ 7 ], 14 )
	eq( 'replay: the first checker', states[ 1 ].text, '1. 31: 8/5' )
	eq( 'replay: the second checker', states[ 2 ].text, '1. 31: 8/5 6/5' )
	eq( 'replay: a Black turn', states[ 4 ].text, '1… 41: 24/23 13/9' )
	eq( 'replay: a chain is two checker moves', states[ 6 ].text, '2. 64: 24/18 18/14' )
	eq( 'replay: the counter in a turn', states[ 1 ].label, '0.5' )
	eq( 'replay: the counter at a turn\'s end', states[ 2 ].label, '1' )
	eq( 'replay: the counter in the next turn', states[ 3 ].label, '1.5' )
	eq( 'replay: the hit is marked', states[ 9 ].text, '3. 43: 24/21*' )
	eq( 'the hit sent a checker to the bar', states[ 9 ].pos.bar.b, 1 )
	eq( 'Black entered', states[ 11 ].pos.bar.b, 0 )
	eq( 'sides alternate', states[ 13 ].by, 'w' )
	eq( 'the turn to roll mid-turn is the same side', states[ 1 ].turn, 'w' )
	eq( 'and after the turn the other', states[ 2 ].turn, 'b' )
	for s = 0, last do
		local n = { w = states[ s ].pos.bar.w + states[ s ].pos.off.w, b = states[ s ].pos.bar.b + states[ s ].pos.off.b }
		for i = 1, 24 do
			local v = states[ s ].pos.pts[ i ]
			if v > 0 then n.w = n.w + v elseif v < 0 then n.b = n.b - v end
		end
		if n.w ~= 15 or n.b ~= 15 then error( 'checkers lost at state ' .. s ) end
	end
	check( 'every state has 15 checkers a side', true )

	local html = build( { moves = GAME } )
	local ok, why = h.balanced( html )
	check( 'balanced HTML', ok, why )
	has( 'first caption', html, 'White to roll' )
	has( 'the pips', html, 'White 167 · Black 167 pips' )
	eq( 'every state has a caption', countOf( html, 'class="bv-nav' ), 15 )
	has( 'the counter goes 1, 1.5, 2', html, '<b>1.5</b>' )
	eq( 'the points', countOf( html, 'class="gv-t ' ), 24 )

	local function expected( st )
		local n = { w = 0, b = 0 }
		for i = 1, 24 do
			local v = st.pts[ i ]
			if v ~= 0 then n[ v > 0 and 'w' or 'b' ] = n[ v > 0 and 'w' or 'b' ] + math.min( math.abs( v ), 5 ) end
		end
		for _, side in ipairs( { 'w', 'b' } ) do
			n[ side ] = n[ side ] + math.min( st.bar[ side ], 5 ) + ( st.off[ side ] > 0 and 1 or 0 )
		end
		return n
	end
	local function shown( sim )
		local n, dice = { w = 0, b = 0 }, {}
		for _, sp in ipairs( sim:spans( 'gv%-c ' ) ) do
			if sp.visible then
				local side = sp.class:find( 'gv-w', 1, true ) and 'w' or 'b'
				n[ side ] = n[ side ] + 1
			end
		end
		for _, sp in ipairs( sim:spans( 'gv%-d ' ) ) do
			if sp.visible then dice[ #dice + 1 ] = sp.text end
		end
		return n, table.concat( dice, ',' )
	end
	local function matches( sim, s )
		local n, dice = shown( sim )
		local e = expected( states[ s ].pos )
		local want = s == 0 and '' or ( states[ s ].dice[ 1 ] .. ',' .. states[ s ].dice[ 2 ] )
		return n.w == e.w and n.b == e.b and dice == want, string.format( 'state %d: %d/%d checkers, dice "%s"', s, n.w, n.b, dice )
	end
	local sim = h.sim( html )
	check( 'state 0', matches( sim, 0 ) )
	local ok2, bad = true, nil
	for s = 0, last - 1 do
		sim:click( sim:buttons( s ).next )
		local same, msg = matches( sim, s + 1 )
		if sim:shown() ~= s + 1 or not same then ok2, bad = false, msg; break end
	end
	check( 'clicking › through the game shows each position', ok2, bad )
	ok2, bad = true, nil
	for s = last, 1, -1 do
		sim:click( sim:buttons( s ).prev )
		local same, msg = matches( sim, s - 1 )
		if sim:shown() ~= s - 1 or not same then ok2, bad = false, msg; break end
	end
	check( 'clicking ‹ back through the game', ok2, bad )
	sim = h.sim( html )
	sim:click( sim:buttons( 0 ).last )
	check( '⏭ shows the last position', sim:shown() == last and matches( sim, last ) )
	sim:click( sim:buttons( last ).first )
	check( '⏮ shows the start', sim:shown() == 0 and matches( sim, 0 ) )
end

---------------------------------------------------------------- parameters and errors
do
	local fixed = build( { position = 'W 6:2 bar:1 off:12 / B 1:3 off:12', controls = 'no', coords = 'yes' } )
	hasNot( 'a diagram has no buttons', fixed, 'bv-btn' )
	eq( 'a diagram: checkers', countOf( fixed, 'class="gv-c ' ), 2 + 1 + 1 + 3 + 1 )
	has( 'the numbers of the points', fixed, '<span class="gv-n" style="left:0em;top:-1em"><i>13</i></span>' )
	has( 'the coordinates class', fixed, 'gv-board gv-xy' )
	has( 'the number on a tray', fixed, '<i>12</i>' )
	has( 'the default width', build( { moves = GAME } ), 'style="width:31.2em;' )
	has( 'players', build( { moves = GAME, white = 'Ann', black = 'Bo' } ), '<b>Ann</b>' )
	has( 'turns with a position', build( { position = 'W 6:2 / B 1:2', moves = '31: 6/3 3/2' } ), '1. 31: 6/3 3/2' )
	has( 'Black rolls first', build( { moves = '31: 8/5 6/5', turn = 'black' } ), '1… 31: 8/5 6/5' )
	has( 'a caption', build( { moves = GAME, caption = 'x' } ), '<div class="bv-caption">x</div>' )
	-- a stack of more than five shows its number
	has( 'a tall stack shows its count', build( { position = 'W 6:8 / B 1:1', controls = 'no' } ), '<i>8</i>' )
	-- flipped: the tray moves to the left
	has( 'flipped: the tray', build( { position = 'W 6:1 off:3 / B 1:1', controls = 'no', flip = 'yes' } ), 'class="gv-tray" style="left:0em"' )
	-- a dance
	has( 'a dance is shown', build( { position = 'W bar:1 / B 6:2 5:2 4:2 3:2 2:2 1:2', moves = '64: -' } ), '1. 64: –' )

	local function fails( name, args, needle )
		local html, err = p._build( args )
		check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
	end
	fails( 'no record', {}, 'no record' )
	fails( 'an illegal step', { moves = '31: 8/4' }, 'turn 1' )
	fails( 'a bad position', { position = 'nonsense' }, 'position' )
	fails( 'a bad width', { moves = GAME, width = 'wide' }, 'width=wide' )
	fails( 'a bad move=', { moves = GAME, move = '99' }, 'move=99' )
	local out = p.main( mw.frame( { moves = GAME } ) )
	has( 'main: two stylesheets', out, '<templatestyles src="Module:BoardCommon/styles.css" /><templatestyles src="Module:BackgammonViewer/styles.css" />' )
	has( 'main: an error is shown', p.main( mw.frame( { moves = 'zz' } ) ), '<strong class="error">BackgammonViewer:' )
	hasNot( 'XSS: the record is escaped', p.main( mw.frame( { moves = '<script>' } ) ), '<script>' )
	hasNot( 'XSS: a move is escaped', p.main( mw.frame( { moves = '31: <script>' } ) ), '<script>' )
end

---------------------------------------------------------------- animation=
do
	local function anim( v ) return build( { moves = GAME, animation = v } ) end
	has( 'animation: milliseconds', anim( '300' ), 'data-anim="300"' )
	has( 'animation: ms', anim( '150ms' ), 'data-anim="150"' )
	has( 'animation: seconds', anim( '0.4s' ), 'data-anim="400"' )
	has( 'animation: no', anim( 'no' ), 'data-anim="0"' )
	hasNot( 'animation: not given', build( { moves = GAME } ), 'data-anim' )
	local html, err = p._build( { moves = GAME, animation = 'fast' } )
	check( 'animation: not a time', html == nil and err and err:find( 'animation=fast', 1, true ), tostring( err ) )
	html, err = p._build( { moves = GAME, animation = '9s' } )
	check( 'animation: too long', html == nil and err and err:find( 'at most 3 seconds', 1, true ), tostring( err ) )
end

print( 'backgammon: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
