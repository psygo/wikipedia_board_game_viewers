-- Run: luajit src/mahjong/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf
local p = assert( loadfile( 'src/mahjong/lua/Module_MahjongViewer.lua' ) )()

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local function fails( name, args, needle )
	local html, err = p._build( args )
	check( name, html == nil and err and err:find( needle, 1, true ), tostring( err ) )
end
local EXAMPLE = h.read( 'src/mahjong/data/example_round.json' )

-- a log of one round from its parts: the hands, draws and discards of the four players, and the dora indicators
local function json( v )
	if type( v ) == 'table' then
		local out = {}
		for i = 1, #v do out[ i ] = json( v[ i ] ) end
		return '[' .. table.concat( out, ',' ) .. ']'
	elseif type( v ) == 'string' then return '"' .. v .. '"' end
	return tostring( v )
end
local function round( players, dora, result )
	local r = { { 0, 0, 0 }, { 25000, 25000, 25000, 25000 }, dora or { 41 }, {} }
	for _, pl in ipairs( players ) do r[ #r + 1 ] = pl[ 1 ]; r[ #r + 1 ] = pl[ 2 ]; r[ #r + 1 ] = pl[ 3 ] end
	if result then r[ #r + 1 ] = result end
	return '{"name":["A","B","C","D"],"log":[' .. json( r ) .. ']}'
end
local function texts( log )
	local _, r = p._roundOf( log, 1 )
	local states, last = p._replay( r )
	local out = {}
	for s = 1, last do out[ s ] = states[ s ].text end
	return out, states, last
end

---------------------------------------------------------------- the notation
do
	local m = p._parseMeld( 'c275226' )
	eq( 'chi: letter', m.letter, 'c' ); eq( 'chi: tile taken', m.tile, 27 ); eq( 'chi: tiles', #m.tiles, 3 ); eq( 'chi: place', m.at, 0 )
	m = p._parseMeld( '4141p41' )
	eq( 'pon from the right: place', m.at, 4 ); eq( 'pon: tile', m.tile, 41 )
	m = p._parseMeld( '19m191919' )
	eq( 'kan from across: place', m.at, 2 ); eq( 'kan: tiles', #m.tiles, 4 )
	check( 'not a call: a number', p._parseMeld( 15 ) == nil )
	check( 'not a call: a tile that is not one', p._parseMeld( 'p101010' ) == nil )
	eq( 'tile names', p._tileName( 15 ) .. ' ' .. p._tileName( 52 ) .. ' ' .. p._tileName( 46 ), '5m red 5p Green dragon' )
	eq( 'points: ron', p._points( '30符1飜1000点' ), '30 fu 1 han, 1,000 points' )
	eq( 'points: tsumo', p._points( '30符2飜500-1000点' ), '30 fu 2 han, 500–1,000 points' )
	eq( "points: the dealer's tsumo", p._points( '40符3飜2600点∀' ), '40 fu 3 han, 2,600 points from each' )
	eq( 'points: a limit', p._points( '満貫2000-4000点' ), 'Mangan, 2,000–4,000 points' )
	eq( 'yaku', p._yaku( '立直(1飜)' ), 'Riichi 1 han' )
	eq( 'yaku in two words', p._yaku( '役牌 中(1飜)' ), 'Yakuhai: Red dragon 1 han' )
	eq( 'yakuman', p._yaku( '国士無双(役満)' ), 'Kokushi musou (yakuman)' )
	eq( 'a yaku not known is kept', p._yaku( 'ABC(2飜)' ), 'ABC 2 han' )
end

---------------------------------------------------------------- the example round
do
	local t, states, last = texts( EXAMPLE )
	eq( 'example: steps', last, 63 )
	eq( 'example: the first draw', t[ 1 ], 'East draws East wind' )
	eq( 'example: a discard', t[ 2 ], 'East discards North wind' )
	eq( 'example: a pon', t[ 19 ], 'North calls pon on East wind from East' )
	eq( 'example: a chi', t[ 43 ], 'North calls chi on 4m from West' )
	eq( 'example: a tsumogiri', t[ 28 ], 'North discards Green dragon, the tile drawn' )
	eq( 'example: riichi', t[ 58 ], 'West declares riichi and discards 2s' )
	eq( 'example: the win', t[ 63 ], 'West wins by ron from East' )
	eq( 'example: tiles left at the end', states[ 63 ].snap.left, 41 )
	eq( 'example: the riichi stick, after the next draw', states[ 58 ].snap.sticks .. ' ' .. states[ 59 ].snap.sticks, '0 1' )
	eq( "example: West's score after riichi", states[ 59 ].snap.players[ 2 ].score, 24000 )
	eq( 'example: the scores after the round', states[ 63 ].snap.players[ 0 ].score .. ' ' .. states[ 63 ].snap.players[ 2 ].score, '22400 27600' )
	has( 'example: the result', states[ 63 ].comment, '40 fu 2 han, 2,600 points. Riichi 1 han, Tanyao 1 han.' )
	has( 'example: the score changes', states[ 63 ].comment, 'East −2,600, West +2,600.' )
	has( 'example: the ura dora', states[ 63 ].comment, 'Ura dora indicators: 7p.' )
	-- the pon: the tile taken lies on its side, last (it came from the right), and leaves East's discards
	local north = states[ 19 ].snap.players[ 3 ]
	eq( 'pon: one set', #north.melds, 1 )
	eq( 'pon: the tile taken last, on its side', north.melds[ 1 ].places[ 3 ][ 3 ], 'y' )
	eq( "pon: gone from East's discards", #states[ 19 ].snap.players[ 0 ].pond, #states[ 18 ].snap.players[ 0 ].pond - 1 )
	eq( 'chi: the tile taken first, on its side', states[ 43 ].snap.players[ 3 ].melds[ 2 ].places[ 1 ][ 3 ], 'y' )
	eq( 'riichi: the discard on its side', states[ 58 ].snap.players[ 2 ].pond[ #states[ 58 ].snap.players[ 2 ].pond ][ 2 ], 'y' )
	eq( 'tsumogiri: marked', states[ 28 ].snap.players[ 3 ].pond[ #states[ 28 ].snap.players[ 3 ].pond ][ 3 ], 'g' )
end

---------------------------------------------------------------- kans
local FILL = { 12, 13, 14, 15, 16, 17, 18, 19, 32, 33, 34, 35, 36 }
do
	-- an open kan: South takes East's 9m and draws from the dead wall
	local log = round( {
		{ { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, { 19 }, { 60 } },
		{ { 19, 19, 19, 31, 32, 33, 34, 35, 36, 37, 38, 39, 41 }, { 'm19191919', 39 }, { 0, 41 } },
		{ { 26, 27, 28, 29, 42, 43, 44, 45, 46, 47, 31, 32, 33 }, {}, {} },
		{ { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, {}, {} },
	}, { 41, 42 } )
	local t, states, last = texts( log )
	eq( 'open kan: steps', last, 5 )
	eq( 'open kan: the call', t[ 3 ], 'South calls kan on 9m from East' )
	eq( 'open kan: the replacement', t[ 4 ], 'South draws 9s from the dead wall' )
	eq( 'open kan: four tiles, the one taken first', #states[ 3 ].snap.players[ 1 ].melds[ 1 ].places .. ' ' .. states[ 3 ].snap.players[ 1 ].melds[ 1 ].places[ 1 ][ 3 ], '4 y' )
	eq( 'open kan: a dora more after the discard', states[ 4 ].snap.dora .. ' ' .. states[ 5 ].snap.dora, '1 2' )
end
do
	-- a closed kan, then a pon and a tile added to it
	local log = round( {
		{ { 11, 11, 11, 41, 41, 21, 22, 23, 24, 25, 26, 27, 28 }, { 11, 29, '4141p41', 41, 31 }, { '111111a11', 60, 28, '414141k41', 60 } },
		{ FILL, { 41, 37 }, { 60, 60 } },
		{ FILL, { 38 }, { 60 } },
		{ FILL, { 39 }, { 60 } },
	}, { 44, 45, 46 } )
	local t, states, last = texts( log )
	eq( 'closed kan', t[ 2 ], 'East declares a closed kan of 1m' )
	eq( 'closed kan: the replacement', t[ 3 ], 'East draws 9p from the dead wall' )
	eq( 'closed kan: the outer tiles face down', states[ 2 ].snap.players[ 0 ].melds[ 1 ].places[ 1 ][ 3 ] .. states[ 2 ].snap.players[ 0 ].melds[ 1 ].places[ 2 ][ 3 ], 'x' )
	eq( 'closed kan: its dora at once', states[ 2 ].snap.dora, 2 )
	eq( 'pon from the right', t[ 7 ], 'East calls pon on East wind from South' )
	eq( 'added kan', t[ last - 2 ], 'East adds East wind to a pon: kan' )
	local m = states[ last - 2 ].snap.players[ 0 ].melds[ 2 ]
	eq( 'added kan: the tile above the one taken', m.kind .. ' ' .. m.places[ 4 ][ 3 ] .. ' ' .. m.places[ 4 ][ 1 ], 'kakan k ' .. m.places[ 3 ][ 1 ] )
	eq( 'added kan: its dora after the discard', states[ last ].snap.dora, 3 )
	has( 'added kan: drawn', build( { log = log } ), 'mj-hd' )
end

---------------------------------------------------------------- checks
do
	local players = {
		{ { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, { 19 }, { 29 } },
		{ FILL, {}, {} }, { FILL, {}, {} }, { FILL, {}, {} },
	}
	fails( 'a discard not in the hand', { log = round( players ) }, 'player 1, discard 1: 9p is not in the hand' )
	players[ 1 ][ 1 ] = { 11, 11, 11, 11, 11, 16, 17, 18, 21, 22, 23, 24, 25 }
	fails( 'a fifth tile', { log = round( players ) }, 'a fifth 1m' )
	players[ 1 ][ 1 ] = { 51, 51, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }
	fails( 'a second red five', { log = round( players ) }, 'a second red 5m' )
	players[ 1 ][ 1 ] = { 11, 12, 13 }
	fails( 'a short hand', { log = round( players ) }, 'player 1: a hand of 13 tiles is needed' )
	players[ 1 ] = { { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, { 19, 29 }, { 60 } }
	fails( 'a draw after the round', { log = round( players ) }, 'comes after the round is over' )
	-- East throws the 7p it draws; South's call on it
	players[ 1 ] = { { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, { 27 }, { 60 } }
	players[ 2 ] = { { 27, 27, 21, 22, 23, 24, 25, 26, 28, 29, 31, 41, 42 }, { 'c272721' }, { 41 } }
	fails( 'a chi that is no run', { log = round( players ) }, 'not a chi' )
	-- a pon written as from across (North), on the tile East threw
	players[ 2 ] = { { 27, 27, 21, 22, 23, 24, 25, 26, 28, 29, 31, 41, 42 }, { '27p2727' }, { 41 } }
	fails( 'a call on a tile from another seat', { log = round( players ) }, 'a tile is drawn here, not a call' )
	fails( 'not JSON', { log = '{"log": [[' }, 'log: not JSON' )
	fails( 'no rounds', { log = '{"name": []}' }, 'no "log" list of rounds' )
	fails( 'a round that is not there', { log = EXAMPLE, round = '2' }, 'round=2: the log has 1 round' )
	fails( 'round= not a number', { log = EXAMPLE, round = 'x' }, 'round=x' )
	fails( 'no record', {}, 'no record' )
	-- one round alone, without the object around it
	local _, r = p._roundOf( EXAMPLE, 1 )
	check( 'a round alone', p._build( { log = json( r ):gsub( '"和了"', '"x"' ) } ) ~= nil )
	-- the page's message: escaped once, by main
	local page = p.main( mw.frame( { log = round( { { { 11, 12, 13, 14, 15, 16, 17, 18, 21, 22, 23, 24, 25 }, { 19 }, { '<b>' } }, { FILL, {}, {} }, { FILL, {}, {} }, { FILL, {}, {} } } ) } ) )
	has( 'an error is escaped once', page, '(&#60;b&#62;)' )
	hasNot( 'and not twice', page, '&#38;#' )
end

---------------------------------------------------------------- the output
do
	local html = build( { log = EXAMPLE } )
	has( 'the box', html, '<div class="bv mj' )
	has( 'the hands, one element each', html, 'class="mj-hd' )
	has( 'a tile on its side', html, 'mj-y' )
	has( 'a red five', html, 'mj-p5 mj-0' )
	has( 'a tsumogiri', html, 'mj-g' )
	has( 'the characters', html, '<i>五</i>' )
	has( 'the honours', html, '<i>中</i>' )
	has( 'the dora label', html, '>Dora</i>' )
	has( 'the dealer', html, 'mj-wd mj-dl' )
	has( 'the riichi stick', html, 'class="mj-rs' )
	has( 'the ring of the step', html, 'class="mj-h' )
	has( '« and »', html, 'bv-btn bv-fwd' )
	has( 'the round', html, 'East 1 · 0 honba' )
	has( "the log's names", html, '<b>Aki</b>' )
	has( "the log's title", html, '<div class="bv-title">An example round</div>' )
	has( 'the status', html, '>The deal</span><span>70 tiles left</span>' )
	eq( 'one caption per step', countOf( html, 'class="bv-nav' ), 64 )
	check( 'within the budget (with the data for the play)', #html < 380000, #html )
	check( 'play=no stays small', #build( { log = EXAMPLE, play = 'no' } ) < 200000 )
	has( 'the data of every step', html, 'class="bv-pos' )
	eq( 'a position for every step', countOf( html, 'class="bv-pos' ), 64 )
	-- a name from the log is text, a name given is wikitext
	local evil = EXAMPLE:gsub( '"Aki"', '"<script>x</script>"' ):gsub( '"An example round"', '"[[Link]]"' )
	local out = build( { log = evil } )
	hasNot( "the log's names are escaped", out, '<script>' )
	has( 'escaped', out, '&#60;script&#62;' )
	hasNot( "the log's title is escaped", out, '[[Link]]' )
	has( 'a name given is wikitext', build( { log = EXAMPLE, player1 = "[[Aki]] ''(dealer)''" } ), "<b>[[Aki]] ''(dealer)''</b>" )
	-- a fixed board
	local fixed = build( { log = EXAMPLE, controls = 'no', move = '58', info = 'no' } )
	hasNot( 'fixed: no buttons', fixed, 'bv-nav' )
	hasNot( 'fixed: no head', fixed, 'bv-head' )
	has( 'fixed: the riichi discard', fixed, 'mj-s2 mj-y' )
	eq( 'fixed: no element is collapsible', countOf( fixed, 'mw-collapsible' ), 0 )
	-- the log inside <nowiki>, as a template call passes it
	mw_mock_nowiki[ '00000001' ] = EXAMPLE
	check( 'a log in <nowiki>', p._build( { log = '\127\'"`UNIQ--nowiki-00000001-QINU`"\'\127' } ) ~= nil )
	check( 'a Tenhou link', p._build( { log = 'https://tenhou.net/6/#json=' .. EXAMPLE } ) ~= nil )
end

print( 'mahjong: ' .. h.count .. ' checks' )
print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
