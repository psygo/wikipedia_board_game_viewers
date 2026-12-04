-- Module:MahjongViewer
-- A round of riichi (Japanese) mahjong for Wikipedia, drawn from a game log in Tenhou's JSON format: a viewer
-- that steps through the draws, discards and calls of one round with every hand face up, as a replay shows them,
-- or a fixed picture of one moment. HTML and TemplateStyles only: the stylesheet draws the tiles (characters,
-- circles and bamboo made of gradients), no image, no SVG and no script of its own (an optional gadget adds the
-- arrow keys). The stepping, the buttons and the box around the table come from Module:BoardCommon.
--
--   {{#invoke:MahjongViewer|main |log=<nowiki>{"name":["A","B","C","D"],"log":[[[0,0,0],[25000,25000,25000,25000],[21],[],…]]}</nowiki> }}
--
-- The log is the JSON of tenhou.net/6 (Tenhou's replays, and the tools that convert other sites' records): an
-- object with "log", a list of rounds, and optionally "title" and "name" (the four players). A round is
--   [ [ round, honba, riichi sticks ], [ the four scores ], [ dora indicators ], [ ura dora indicators ],
--     hand, draws, discards   of the first player, then of the second, the third and the fourth,
--     [ the result ] ]
-- "round" counts from 0: 0 to 3 are East 1 to 4, 4 to 7 South 1 to 4; its dealer is the player round % 4 (the
-- first player is East in the first round). A tile is a number: 11 to 19 the characters (man) 1 to 9, 21 to 29
-- the circles (pin), 31 to 39 the bamboo (sou), 41 to 47 East, South, West, North, White, Green and Red (the
-- dragons), 51, 52 and 53 the red fives of each suit. Among the draws, a call is a string: "c" (chi), "p" (pon)
-- or "m" (open kan) before the tile taken, and the place of that letter says from whom: first, the player on the
-- left (who plays just before); after one tile, the player across; last, the player on the right. Among the
-- discards, 60 is the tile just drawn, "r" before a tile declares riichi, "a" is a closed kan and "k" a tile
-- added to a pon, and 0 follows an open kan. The result is ["和了", score changes, [winner, from, …, points,
-- yaku…]] for a win (one pair of lists per winner), or ["流局", score changes] and the like for a draw.
-- Every step is checked against the hands as it is read: a tile discarded or called is in the hand, a call takes
-- the tile just discarded by the player it names, and no tile is there more than four times (one red five per
-- suit). The scores, the yaku and the points of the result are shown as the log gives them, not computed.
--
-- Parameters (all optional but one of log, page):
--   log       the game log. Inside a template call, between <nowiki> and </nowiki>: it holds "}}" and "[[".
--   page      instead of log: the title of a page whose whole text is the log.
--   round     which round of the log, from 1. Default 1.
--   move      the step shown first: a number, 0 (the deal) or "end". Default 0 with controls, end without.
--   controls  yes/no: the buttons. Default yes.
--   width     the size of the viewer: em, px (or just a number) or %. Default: 1.5em per tile.
--   align     none (default), left, right or center.
--   download  yes/no: the record (or position) as given is kept in the page and, with the optional script board-keys.js, a button saves it as a file (.json). Default no.
--   history   yes/no: the moves as a column of nodes (a tree in one line) beside the board (with the optional script board-keys.js, buttons that go to their position). Needs the buttons. Default no.
--   toolbar   yes/no: the second row of buttons, under those that step: the loop arrow back to the record (with the optional script that lets the reader play). Needs the buttons. Default yes.
--   treesize  a number from 0.5 to 3: the scale of the tree of history. Default 1.
--   jump      how many steps « and » skip, default 10; no: no « ».
--   animation how long a tile takes to slide with the optional script board-animate.js: 300, 300ms, 0.3s or no.
--   sound     yes/no: a short sound for each step, made by the optional script board-animate.js. Default no.
--   info      yes/no: the lines above the table, default yes.
--   title     wikitext above the table; default: the log's title.
--   player1, player2, player3, player4   wikitext names of the players, in the log's order; default: the log's.
--   date, result   wikitext for the line of facts above the table.
--   caption   wikitext under the table.
--   play      yes/no: what the optional script mahjong-play.js needs to let the reader play on from any step (the hands, melds
--             and discards of every step as data, and a table with room for the discards to come). Default yes.
--   id        letters and digits, to tell apart two boards made from identical calls on one page.

local C = require( 'Module:BoardCommon' )
local trim, esc, num, fail = C.trim, C.esc, C.num, C.fail

local STYLES = { 'Module:BoardCommon/styles.css', 'Module:MahjongViewer/styles.css' }
local TILE = 1.5 -- default width of a tile, in em of the viewer's text
local PAD = 0.5 -- the felt around the tiles, in tiles (as in the stylesheet)
local TH = 1.4 -- the height of a tile, in tiles (the board's unit is a tile's width)
local SIDE = 1.4 -- the width of a tile laid on its side
local LW = 2.6 -- the column of the seats, the scores and the riichi sticks
local GAP = 0.3 -- before the tile just drawn
local MGAP = 0.2 -- between the called sets, and before them
local ROW = 12 -- discards in a row
local TOP = TH + 0.6 -- the strip of the dora indicators
local WALL = 70 -- tiles to draw after the deal: 136 less the 14 of the dead wall and the 13 of each hand

local SUIT = { 'm', 'p', 's', 'z' }
local NUMERAL = { '一', '二', '三', '四', '五', '六', '七', '八', '九' }
local HONOR = { '東', '南', '西', '北', '白', '發', '中' }
local HONORNAME = { 'East wind', 'South wind', 'West wind', 'North wind', 'White dragon', 'Green dragon', 'Red dragon' }
local WINDS = { 'East', 'South', 'West', 'North' }
local MSG = {
	name = 'MahjongViewer',
	board = 'Mahjong table',
	deal = 'The deal',
	draws = '%s draws %s', replacement = '%s draws %s from the dead wall',
	discards = '%s discards %s', tsumogiri = '%s discards %s, the tile drawn', riichi = '%s declares riichi and discards %s',
	chi = '%s calls chi on %s from %s', pon = '%s calls pon on %s from %s', kan = '%s calls kan on %s from %s',
	ankan = '%s declares a closed kan of %s', kakan = '%s adds %s to a pon: kan',
	tsumo = '%s wins by tsumo', ron = '%s wins by ron from %s',
	left = '%d tiles left', stick = '1 riichi stick', sticks = '%d riichi sticks',
	round = '%s %d', honba = '%d honba',
	dora = 'Dora', called = 'called', hand = 'hand',
}
-- the yaku and limits of Tenhou's logs, in the romaji of the English Wikipedia's articles
local YAKU = {
	['立直'] = 'Riichi', ['両立直'] = 'Double riichi', ['一発'] = 'Ippatsu', ['門前清自摸和'] = 'Menzen tsumo',
	['平和'] = 'Pinfu', ['断幺九'] = 'Tanyao', ['一盃口'] = 'Iipeikou', ['二盃口'] = 'Ryanpeikou',
	['役牌'] = 'Yakuhai', ['場風'] = 'Round wind', ['自風'] = 'Seat wind',
	['白'] = 'White dragon', ['發'] = 'Green dragon', ['中'] = 'Red dragon',
	['東'] = 'East', ['南'] = 'South', ['西'] = 'West', ['北'] = 'North',
	['海底摸月'] = 'Haitei', ['河底撈魚'] = 'Houtei', ['嶺上開花'] = 'Rinshan kaihou', ['槍槓'] = 'Chankan',
	['七対子'] = 'Chiitoitsu', ['混全帯幺九'] = 'Chanta', ['一気通貫'] = 'Ittsu', ['三色同順'] = 'Sanshoku',
	['三色同刻'] = 'Sanshoku doukou', ['三槓子'] = 'Sankantsu', ['対々和'] = 'Toitoi', ['三暗刻'] = 'Sanankou',
	['小三元'] = 'Shousangen', ['混老頭'] = 'Honroutou', ['純全帯幺九'] = 'Junchan', ['混一色'] = 'Honitsu',
	['清一色'] = 'Chinitsu', ['ドラ'] = 'Dora', ['赤ドラ'] = 'Red fives', ['裏ドラ'] = 'Ura dora',
	['国士無双'] = 'Kokushi musou', ['国士無双１３面'] = 'Kokushi musou, 13 waits', ['四暗刻'] = 'Suuankou',
	['四暗刻単騎'] = 'Suuankou tanki', ['大三元'] = 'Daisangen', ['小四喜'] = 'Shousuushii', ['大四喜'] = 'Daisuushii',
	['字一色'] = 'Tsuuiisou', ['清老頭'] = 'Chinroutou', ['緑一色'] = 'Ryuuiisou', ['九蓮宝燈'] = 'Chuuren poutou',
	['純正九蓮宝燈'] = 'Junsei chuuren poutou', ['四槓子'] = 'Suukantsu', ['天和'] = 'Tenhou', ['地和'] = 'Chiihou',
	['人和'] = 'Renhou', ['流し満貫'] = 'Nagashi mangan',
}
local LIMIT = { ['満貫'] = 'Mangan', ['跳満'] = 'Haneman', ['倍満'] = 'Baiman', ['三倍満'] = 'Sanbaiman',
	['役満'] = 'Yakuman', ['数え役満'] = 'Kazoe yakuman' }
local DRAW = {
	['流局'] = 'Exhaustive draw', ['全員聴牌'] = 'Exhaustive draw: all four players tenpai',
	['全員不聴'] = 'Exhaustive draw: no player tenpai', ['流し満貫'] = 'Nagashi mangan',
	['九種九牌'] = 'Abortive draw: nine terminals and honours', ['四風連打'] = 'Abortive draw: four winds',
	['四家立直'] = 'Abortive draw: four riichi', ['三家和了'] = 'Abortive draw: three wins',
	['四槓散了'] = 'Abortive draw: four kans',
}

---------------------------------------------------------------- tiles

local function valid( t )
	return type( t ) == 'number' and t == math.floor( t ) and ( ( t >= 11 and t <= 19 ) or ( t >= 21 and t <= 29 ) or
		( t >= 31 and t <= 39 ) or ( t >= 41 and t <= 47 ) or ( t >= 51 and t <= 53 ) )
end
local function kind( t ) return t > 50 and ( t - 50 ) * 10 + 5 or t end
local function sortKey( t ) return t > 50 and kind( t ) - 0.5 or t end
local function byKey( a, b ) return sortKey( a ) < sortKey( b ) end
local function tileName( t )
	local k = kind( t )
	local s, n = math.floor( k / 10 ), k % 10
	if s == 4 then return HONORNAME[ n ] end
	return ( t > 50 and 'red ' or '' ) .. n .. SUIT[ s ]
end
local function tileText( t ) return valid( t ) and tileName( t ) or tostring( t ) end

-- a call or a kan in the log's notation: its letter, its tiles, the tile after the letter and the place of the
-- letter (the characters before it)
local function parseMeld( s )
	if type( s ) ~= 'string' then return nil end
	local at = s:find( '%a' )
	if not at then return nil end
	local digits = s:sub( 1, at - 1 ) .. s:sub( at + 1 )
	if not digits:match( '^%d+$' ) or #digits % 2 == 1 then return nil end
	local tiles = {}
	for d in digits:gmatch( '%d%d' ) do
		local t = tonumber( d )
		if not valid( t ) then return nil end
		tiles[ #tiles + 1 ] = t
	end
	return { letter = s:sub( at, at ), tiles = tiles, tile = tonumber( s:sub( at + 1, at + 2 ) ), at = at - 1 }
end

local function remove( list, t )
	for i, v in ipairs( list ) do
		if v == t then table.remove( list, i ); return true end
	end
	return false
end

---------------------------------------------------------------- the result

local function thousands( n )
	local s = tostring( math.abs( n ) ):reverse():gsub( '(%d%d%d)', '%1,' ):reverse():gsub( '^,', '' )
	return ( n < 0 and '−' or '' ) .. s
end
local function signed( n ) return ( n > 0 and '+' or '' ) .. thousands( n ) end

local function yakuName( s )
	local parts = {}
	for w in s:gmatch( '%S+' ) do parts[ #parts + 1 ] = YAKU[ w ] or w end
	return table.concat( parts, ': ' )
end

-- "立直(1飜)" → "Riichi 1 han"; "国士無双(役満)" → "Kokushi musou (yakuman)"
local function yaku( s )
	if type( s ) ~= 'string' then return nil end
	local name, han = s:match( '^(.-)%((%d+)飜%)$' )
	if name then return yakuName( name ) .. ' ' .. han .. ' han' end
	name = s:match( '^(.-)%(役満%)$' )
	if name then return yakuName( name ) .. ' (yakuman)' end
	return yakuName( s )
end

-- "30符1飜1000点", "30符2飜500-1000点" (a tsumo: what the others pay, and the dealer), "40符3飜2600点∀" (the dealer's
-- tsumo: what each pays), "満貫8000点" → "30 fu 1 han, 1,000 points", "30 fu 2 han, 500–1,000 points",
-- "40 fu 3 han, 2,600 points from each", "Mangan, 8,000 points"
local function points( s )
	if type( s ) ~= 'string' then return nil end
	local fu, han = s:match( '^(%d+)符(%d+)飜' )
	local head = fu and ( fu .. ' fu ' .. han .. ' han' )
	if not head then
		local limit = s:match( '^(%D+)%d' )
		head = limit and ( LIMIT[ limit ] or limit ) or ''
	end
	local a, b = s:match( '(%d+)%-(%d+)点' )
	local pts
	if a then pts = thousands( tonumber( a ) ) .. '–' .. thousands( tonumber( b ) ) .. ' points'
	else
		local n = s:match( '(%d+)点' )
		pts = n and ( thousands( tonumber( n ) ) .. ' points' .. ( s:find( '∀', 1, true ) and ' from each' or '' ) )
	end
	if not pts then return head end
	return ( head ~= '' and head .. ', ' or '' ) .. pts
end

---------------------------------------------------------------- the round

-- The log of one round, replayed: states[ 0 .. last ], each { snap, text, focus }, and what is known of it.
local function replay( round )
	if type( round ) ~= 'table' then fail( 'the round is not a list' ) end
	local head, scores = round[ 1 ], round[ 2 ]
	if type( head ) ~= 'table' or type( head[ 1 ] ) ~= 'number' then fail( 'the round does not start with [round, honba, riichi sticks]' ) end
	if type( scores ) ~= 'table' or #scores ~= 4 then fail( 'the round has no four scores' ) end
	for i = 1, 4 do
		if type( scores[ i ] ) ~= 'number' then fail( 'the round has no four scores' ) end
	end
	local kyoku, honba, sticks = head[ 1 ], tonumber( head[ 2 ] ) or 0, tonumber( head[ 3 ] ) or 0
	local dealer = kyoku % 4
	local dora, ura = round[ 3 ], round[ 4 ] or {}
	if type( dora ) ~= 'table' or #dora == 0 then fail( 'the round has no dora indicator' ) end
	if type( ura ) ~= 'table' then fail( 'the ura dora indicators are not a list' ) end
	local census = {}
	local function count( t, where )
		if not valid( t ) then fail( where .. ': ' .. tostring( t ) .. ' is not a tile' ) end
		local k = kind( t )
		census[ k ] = ( census[ k ] or 0 ) + 1
		if census[ k ] > 4 then fail( where .. ': a fifth ' .. tileName( t ) ) end
		if t > 50 then
			census[ t ] = ( census[ t ] or 0 ) + 1
			if census[ t ] > 1 then fail( where .. ': a second ' .. tileName( t ) ) end
		end
	end
	for i, t in ipairs( dora ) do count( t, 'dora indicator ' .. i ) end
	for i, t in ipairs( ura ) do count( t, 'ura dora indicator ' .. i ) end

	local P = {}
	local function seat( p ) return WINDS[ ( p - dealer ) % 4 + 1 ] end
	for p = 0, 3 do
		local hand, takes, discs = round[ 5 + 3 * p ], round[ 6 + 3 * p ], round[ 7 + 3 * p ]
		local who = 'player ' .. ( p + 1 )
		if type( hand ) ~= 'table' or #hand ~= 13 then fail( who .. ': a hand of 13 tiles is needed' ) end
		if type( takes ) ~= 'table' or type( discs ) ~= 'table' then fail( who .. ': no lists of draws and discards' ) end
		local h = {}
		for i, t in ipairs( hand ) do count( t, who .. "'s hand" ); h[ i ] = t end
		for i, t in ipairs( takes ) do
			if type( t ) == 'number' then count( t, who .. ', draw ' .. i ) end
		end
		P[ p ] = { hand = h, takes = takes, discs = discs, ti = 1, di = 1, melds = {}, pond = {}, score = scores[ p + 1 ],
			edge = 0, who = who }
	end

	local states, left, shown, pendingDora, pending = {}, WALL, 1, 0, nil
	local function snapshot()
		local snap = { left = left, sticks = sticks, dora = math.min( shown, #dora ), players = {} }
		for p = 0, 3 do
			local pl = P[ p ]
			local hand, melds, pond = {}, {}, {}
			for i, t in ipairs( pl.hand ) do hand[ i ] = t end
			table.sort( hand, byKey )
			for i, m in ipairs( pl.melds ) do melds[ i ] = m end
			for i, d in ipairs( pl.pond ) do pond[ i ] = d end
			snap.players[ p ] = { hand = hand, drawn = pl.drawn, melds = melds, pond = pond, score = pl.score, riichi = pl.riichi }
		end
		return snap
	end
	local function push( text, focus ) states[ #states + 1 ] = { snap = snapshot(), text = text, focus = focus } end
	states[ 0 ] = { snap = snapshot(), text = MSG.deal }

	-- the riichi of the last discard stands once the play goes on: its stick goes on the table
	local function accept()
		if pending then
			P[ pending ].riichi = true
			P[ pending ].score = P[ pending ].score - 1000
			sticks = sticks + 1
			pending = nil
		end
	end
	local function draw( p, replacement )
		local pl = P[ p ]
		local t = pl.takes[ pl.ti ]
		if type( t ) ~= 'number' then
			fail( pl.who .. ', draw ' .. pl.ti .. ' (' .. tostring( t ) .. '): a tile is drawn here, not a call' )
		end
		pl.ti = pl.ti + 1
		pl.drawn = t
		left = left - 1
		push( string.format( replacement and MSG.replacement or MSG.draws, seat( p ), tileName( t ) ), { p = p, drawn = true } )
	end
	-- the tile just drawn goes into the hand
	local function settle( pl )
		if pl.drawn then pl.hand[ #pl.hand + 1 ] = pl.drawn; pl.drawn = nil end
	end
	local function take( pl, t, what )
		if remove( pl.hand, t ) then return end
		if pl.drawn == t then pl.drawn = nil; return end
		fail( pl.who .. ', ' .. what .. ': ' .. tileName( t ) .. ' is not in the hand' )
	end
	-- a set laid down, as tiles placed from its left: { dx, tile, how } (how: '' upright, 'y' on its side,
	-- 'k' on its side above another, 'x' face down); offset: from the table's right edge
	local function lay( pl, kindOf, places, width )
		local m = { kind = kindOf, places = places, width = width, offset = pl.edge }
		pl.edge = pl.edge + width + MGAP
		pl.melds[ #pl.melds + 1 ] = m
		return m
	end

	-- who calls the tile just discarded: the player whose next draw is a call on it, from that seat
	local function caller( from, tile )
		for k = 1, 3 do
			local q = ( from + k ) % 4
			local c = parseMeld( P[ q ].takes[ P[ q ].ti ] )
			if c and ( c.letter == 'c' or c.letter == 'p' or c.letter == 'm' ) and c.tile == tile then
				local off = c.letter == 'c' and 3 or ( c.at == 0 and 3 or ( c.at == 2 and 2 or 1 ) )
				if ( q + off ) % 4 == from then return q, c end
			end
		end
	end

	local cur, phase = dealer, 'draw'
	while true do
		local pl = P[ cur ]
		if phase == 'draw' then
			local t = pl.takes[ pl.ti ]
			if t == nil then break end
			accept()
			draw( cur )
			phase = 'discard'
		else
			local d = pl.discs[ pl.di ]
			if d == nil then break end
			local where = 'discard ' .. pl.di
			pl.di = pl.di + 1
			local m = parseMeld( d )
			if m and ( m.letter == 'a' or m.letter == 'k' ) then
				if m.letter == 'a' then
					if #m.tiles ~= 4 or kind( m.tiles[ 1 ] ) ~= kind( m.tiles[ 4 ] ) then fail( pl.who .. ', ' .. where .. ' (' .. d .. '): not a closed kan' ) end
					for _, t in ipairs( m.tiles ) do take( pl, t, where ) end
					local ts = { m.tiles[ 1 ], m.tiles[ 2 ], m.tiles[ 3 ], m.tiles[ 4 ] }
					table.sort( ts, byKey )
					lay( pl, 'ankan', { { 0, ts[ 1 ], 'x' }, { 1, ts[ 2 ], '' }, { 2, ts[ 3 ], '' }, { 3, ts[ 4 ], 'x' } }, 4 )
					shown = shown + 1
					settle( pl )
					push( string.format( MSG.ankan, seat( cur ), tileName( ts[ 2 ] ) ), { p = cur, meld = #pl.melds, place = 2 } )
				else
					local found
					for i, old in ipairs( pl.melds ) do
						if old.kind == 'pon' and kind( old.places[ 1 ][ 2 ] ) == kind( m.tile ) then found = i end
					end
					if not found then fail( pl.who .. ', ' .. where .. ' (' .. d .. '): no pon to add to' ) end
					-- the tile added: the one of the kan that the pon does not have
					local rest = {}
					for _, t in ipairs( m.tiles ) do rest[ #rest + 1 ] = t end
					for _, pc in ipairs( pl.melds[ found ].places ) do remove( rest, pc[ 2 ] ) end
					local added = #rest == 1 and rest[ 1 ] or m.tile
					take( pl, added, where )
					local old = pl.melds[ found ]
					local places, side = {}, nil
					for i, pc in ipairs( old.places ) do
						places[ i ] = pc
						if pc[ 3 ] == 'y' then side = pc[ 1 ] end
					end
					places[ #places + 1 ] = { side, added, 'k' }
					pl.melds[ found ] = { kind = 'kakan', places = places, width = old.width, offset = old.offset }
					pendingDora = pendingDora + 1
					settle( pl )
					push( string.format( MSG.kakan, seat( cur ), tileName( added ) ), { p = cur, meld = found, place = #places } )
				end
				draw( cur, true )
			else
				local riichi = false
				if type( d ) == 'string' then
					local code = d:match( '^r(%d+)$' )
					if not code then fail( pl.who .. ', ' .. where .. ' (' .. d .. '): not a discard' ) end
					riichi, d = true, tonumber( code )
				end
				if d == 0 then fail( pl.who .. ', ' .. where .. ': 0 comes only after an open kan' ) end
				local tile, drawnTile = d, false
				if d == 60 then
					if not pl.drawn then fail( pl.who .. ', ' .. where .. ': 60 (the tile drawn), but no tile was drawn' ) end
					tile, drawnTile = pl.drawn, true
					pl.drawn = nil
				else
					if not valid( d ) then fail( pl.who .. ', ' .. where .. ': ' .. tostring( d ) .. ' is not a tile' ) end
					take( pl, d, where )
				end
				settle( pl )
				local side = riichi or pl.sideways
				pl.sideways = nil
				pl.pond[ #pl.pond + 1 ] = { tile, side and 'y' or '', drawnTile and 'g' or '' }
				if riichi then pending = cur end
				shown = shown + pendingDora
				pendingDora = 0
				push( string.format( riichi and MSG.riichi or ( drawnTile and MSG.tsumogiri or MSG.discards ), seat( cur ), tileName( tile ) ),
					{ p = cur, pond = #pl.pond } )
				local q, c = caller( cur, tile )
				if q then
					accept()
					local gone = table.remove( pl.pond )
					if gone[ 2 ] == 'y' then pl.sideways = true end -- the next discard lies on its side
					local qp = P[ q ]
					local own = {}
					for _, t in ipairs( c.tiles ) do own[ #own + 1 ] = t end
					remove( own, c.tile )
					for _, t in ipairs( own ) do take( qp, t, 'the call ' .. c.letter .. ' of draw ' .. qp.ti ) end
					table.sort( own, byKey )
					local text
					if c.letter == 'c' then
						local ks = { kind( c.tile ), kind( own[ 1 ] ), kind( own[ 2 ] ) }
						table.sort( ks )
						if ks[ 1 ] > 40 or ks[ 2 ] ~= ks[ 1 ] + 1 or ks[ 3 ] ~= ks[ 1 ] + 2 then fail( qp.who .. ', draw ' .. qp.ti .. ': not a chi' ) end
						lay( qp, 'chi', { { 0, c.tile, 'y' }, { SIDE, own[ 1 ], '' }, { SIDE + 1, own[ 2 ], '' } }, SIDE + 2 )
						text = MSG.chi
					else
						for _, t in ipairs( own ) do
							if kind( t ) ~= kind( c.tile ) then fail( qp.who .. ', draw ' .. qp.ti .. ': not a ' .. ( c.letter == 'p' and 'pon' or 'kan' ) ) end
						end
						local n = #own -- 2 for a pon, 3 for a kan
						if n ~= ( c.letter == 'p' and 2 or 3 ) then fail( qp.who .. ', draw ' .. qp.ti .. ': a call of ' .. ( n + 1 ) .. ' tiles' ) end
						local from = ( cur - q ) % 4 -- 3 on the left, 2 across, 1 on the right
						local at = from == 3 and 1 or ( from == 2 and 2 or n + 1 )
						local places, x, k = {}, 0, 1
						for i = 1, n + 1 do
							if i == at then places[ i ] = { x, c.tile, 'y' }; x = x + SIDE
							else places[ i ] = { x, own[ k ], '' }; k = k + 1; x = x + 1 end
						end
						lay( qp, c.letter == 'p' and 'pon' or 'kan', places, n + SIDE )
						text = c.letter == 'p' and MSG.pon or MSG.kan
					end
					qp.ti = qp.ti + 1
					local placeOf = 1
					for i, pc in ipairs( qp.melds[ #qp.melds ].places ) do if pc[ 3 ] == 'y' then placeOf = i end end
					push( string.format( text, seat( q ), tileName( c.tile ), seat( cur ) ), { p = q, meld = #qp.melds, place = placeOf } )
					cur = q
					if c.letter == 'm' then
						if P[ cur ].discs[ P[ cur ].di ] == 0 then P[ cur ].di = P[ cur ].di + 1 end
						pendingDora = pendingDora + 1
						draw( cur, true )
					end
					phase = 'discard'
				else
					cur = ( cur + 1 ) % 4
					phase = 'draw'
				end
			end
		end
	end
	for p = 0, 3 do
		local pl = P[ p ]
		if pl.takes[ pl.ti ] ~= nil or pl.discs[ pl.di ] ~= nil then
			fail( pl.who .. ': draw ' .. pl.ti .. ' or discard ' .. pl.di .. ' comes after the round is over' )
		end
	end

	-- the result: a last step with the scores after it
	local result = round[ 5 + 12 ]
	local info = { dealer = dealer, kyoku = kyoku, honba = honba, sticks = head[ 3 ] or 0, ura = ura, seat = seat }
	if type( result ) == 'table' and type( result[ 1 ] ) == 'string' then
		local lines, title, focus = {}, nil, nil
		local total = { 0, 0, 0, 0 }
		local function changes( d )
			if type( d ) ~= 'table' then return end
			local out = {}
			for i = 1, 4 do
				local n = tonumber( d[ i ] ) or 0
				total[ i ] = total[ i ] + n
				if n ~= 0 then out[ #out + 1 ] = seat( i - 1 ) .. ' ' .. signed( n ) end
			end
			if #out > 0 then lines[ #lines + 1 ] = table.concat( out, ', ' ) .. '.' end
		end
		if result[ 1 ] == '和了' then
			for k = 2, #result, 2 do
				local d, w = result[ k ], result[ k + 1 ]
				if type( w ) == 'table' and type( w[ 1 ] ) == 'number' and type( w[ 2 ] ) == 'number' then
					local who, from = w[ 1 ] % 4, w[ 2 ] % 4
					local line = who == from and string.format( MSG.tsumo, seat( who ) ) or string.format( MSG.ron, seat( who ), seat( from ) )
					title = title and ( title .. '; ' .. line ) or line
					local ys = {}
					for i = 5, #w do ys[ #ys + 1 ] = yaku( w[ i ] ) end
					lines[ #lines + 1 ] = line .. ': ' .. ( points( w[ 4 ] ) or '' ) .. ( #ys > 0 and ( '. ' .. table.concat( ys, ', ' ) ) or '' ) .. '.'
					if who == from then focus = { p = who, drawn = true }
					else focus = { p = from, pond = #P[ from ].pond } end
				end
				changes( d )
			end
			if P[ 0 ].riichi or P[ 1 ].riichi or P[ 2 ].riichi or P[ 3 ].riichi or pending then
				local names = {}
				for _, t in ipairs( ura ) do names[ #names + 1 ] = tileText( t ) end
				if #names > 0 then lines[ #lines + 1 ] = 'Ura dora indicators: ' .. table.concat( names, ', ' ) .. '.' end
			end
		else
			title = DRAW[ result[ 1 ] ] or esc( result[ 1 ] )
			lines[ #lines + 1 ] = ( DRAW[ result[ 1 ] ] or result[ 1 ] ) .. '.'
			changes( result[ 2 ] )
		end
		pending = nil
		for p = 0, 3 do P[ p ].score = scores[ p + 1 ] + total[ p + 1 ] end
		push( title, focus )
		states[ #states ].comment = table.concat( lines, '\n' )
	end
	return states, #states, info
end

-- the round asked for, from the log's text
local function roundOf( text, n )
	text = text:gsub( '^%s*https?://[^#]*#json=', '' )
	local ok, data = pcall( mw.text.jsonDecode, text )
	if not ok or type( data ) ~= 'table' then fail( 'log: not JSON (' .. tostring( data ):sub( 1, 60 ) .. ')' ) end
	local rounds = data.log
	if type( rounds ) ~= 'table' then
		if type( data[ 1 ] ) == 'table' and type( data[ 1 ][ 1 ] ) == 'number' then rounds = { data } -- one round alone
		else fail( 'log: no "log" list of rounds' ) end
	end
	if not rounds[ n ] then fail( 'round=' .. n .. ': the log has ' .. #rounds .. ' round' .. ( #rounds == 1 and '' or 's' ) ) end
	return data, rounds[ n ]
end

---------------------------------------------------------------- drawing

local function build( args )
	local record = C.record( args, 'log' )
	local n = tonumber( trim( args.round ) or '1' )
	if not n or n < 1 or n ~= math.floor( n ) then fail( 'round=' .. args.round .. ': a number from 1' ) end
	local data, round = roundOf( record, n )
	local states, last, info = replay( round )
	local interactive = C.flag( args.controls, last > 0 ) and last > 0
	local s0 = C.findState( args.move, last, interactive and '0' or 'end' )
	local gid = C.makeId( args )

	-- the size of the table: the widest row of any step, and as many rows of discards as the longest pond needs
	local widest, longest = 13 + GAP + 1, 1
	for s = 0, last do
		for p = 0, 3 do
			local pl = states[ s ].snap.players[ p ]
			local w = #pl.hand + ( pl.drawn and ( GAP + 1 ) or 0 )
			local m = pl.melds[ #pl.melds ]
			if m then
				local edge = 0
				for _, mm in ipairs( pl.melds ) do edge = math.max( edge, mm.offset + mm.width ) end
				w = w + 2 * MGAP + edge
			end
			widest = math.max( widest, w )
			longest = math.max( longest, #pl.pond )
		end
	end
	local play = C.flag( args.play, true ) and interactive
	if play then longest = math.max( longest, 2 * ROW ) end -- room for the discards of a game played on from here
	local rows = math.ceil( longest / ROW )
	local W = LW + math.max( widest, ROW + SIDE - 1 + MGAP )
	local BH = TH + 0.25 + rows * TH + 0.8 -- a player's block: the hand, the discards, room for an added kan
	local H = TOP + 4 * BH - 0.8
	local function y0( p ) return TOP + p * BH end
	local function key( x, y ) return num( x ) .. ',' .. num( y ) end
	local function upright( x, y ) return key( x, y ) end
	local function onSide( x, y ) return key( x + 0.2, y + TH - 1 - 0.2 ) end -- a tile turned a quarter, its bottom on the row's

	-- each step as a map from a place ("x,y" of the element) to what is there: a tile ("25", "25y" on its side,
	-- "25g" the tile drawn and discarded, "x" face down), a hand ("H11.13.25"), a score ("S25000"), a riichi stick ("R")
	local boards, places, focusOf = {}, {}, {}
	for s = 0, last do
		local st, b = states[ s ], {}
		local snap = st.snap
		for i = 1, 5 do b[ key( LW + i - 1, 0 ) ] = i <= snap.dora and tostring( round[ 3 ][ i ] ) or 'x' end
		for p = 0, 3 do
			local pl, y = snap.players[ p ], y0( p )
			-- the hand sorted, as one element: a step changes one hand, not every tile that moves along in it
			local codes = {}
			for i, t in ipairs( pl.hand ) do codes[ i ] = tostring( t ) end
			if #codes > 0 then b[ upright( LW, y ) ] = 'H' .. table.concat( codes, '.' ) end
			local drawnAt = upright( LW + #pl.hand + GAP, y )
			if pl.drawn then b[ drawnAt ] = tostring( pl.drawn ) end
			local meldAt = {}
			for mi, m in ipairs( pl.melds ) do
				local mx = W - m.offset - m.width
				meldAt[ mi ] = {}
				for pi, pc in ipairs( m.places ) do
					local k
					if pc[ 3 ] == 'y' then k = onSide( mx + pc[ 1 ], y )
					elseif pc[ 3 ] == 'k' then k = onSide( mx + pc[ 1 ], y - 1 )
					else k = upright( mx + pc[ 1 ], y ) end
					b[ k ] = pc[ 3 ] == 'x' and 'x' or ( tostring( pc[ 2 ] ) .. ( ( pc[ 3 ] == 'y' or pc[ 3 ] == 'k' ) and 'y' or '' ) )
					meldAt[ mi ][ pi ] = { k, pc[ 3 ] == 'y' or pc[ 3 ] == 'k' }
				end
			end
			local pondAt, x, r = {}, LW, 0
			for i, d in ipairs( pl.pond ) do
				local row = math.floor( ( i - 1 ) / ROW )
				if row ~= r then r, x = row, LW end
				local yr = y + TH + 0.25 + row * TH
				local k = d[ 2 ] == 'y' and onSide( x, yr ) or upright( x, yr )
				b[ k ] = tostring( d[ 1 ] ) .. d[ 3 ] .. d[ 2 ]
				pondAt[ i ] = { k, d[ 2 ] == 'y' }
				x = x + ( d[ 2 ] == 'y' and SIDE or 1 )
			end
			b[ key( 0, y + TH + 0.15 ) ] = 'S' .. pl.score
			if pl.riichi then b[ key( 0.2, y + TH + 0.85 ) ] = 'R' end
			local f = st.focus
			if f and f.p == p then
				if f.drawn then focusOf[ s ] = { drawnAt, false }
				elseif f.pond then focusOf[ s ] = pondAt[ f.pond ]
				elseif f.meld then focusOf[ s ] = meldAt[ f.meld ] and meldAt[ f.meld ][ f.place ] end
			end
		end
		boards[ s ] = b
		for k in pairs( b ) do places[ k ] = true end
	end
	local squares = {}
	for k in pairs( places ) do squares[ #squares + 1 ] = k end
	local function xy( k ) local x, y = k:match( '^([^,]+),(.+)$' ); return tonumber( x ), tonumber( y ) end
	table.sort( squares, function( a, b )
		local ax, ay = xy( a ); local bx, by = xy( b )
		if ay ~= by then return ay < by end
		return ax < bx
	end )

	local function attr( classes, id ) return classes .. '"' .. ( id and ( ' id="' .. id .. '"' ) or '' ) end
	local function at( k ) local x, y = k:match( '^([^,]+),(.+)$' ); return ' style="left:' .. x .. 'em;top:' .. y .. 'em"' end
	-- the classes of a tile and its face: the character of the characters and the honours (the stylesheet draws the rest)
	local function face( t, flags )
		local k2 = kind( t )
		local s, nn = math.floor( k2 / 10 ), k2 % 10
		local cls = 'mj-t mj-' .. SUIT[ s ] .. nn .. ( t > 50 and ' mj-0' or '' ) ..
			( flags:find( 'g', 1, true ) and ' mj-g' or '' ) .. ( flags:find( 'y', 1, true ) and ' mj-y' or '' )
		local f = s == 1 and NUMERAL[ nn ] or ( s == 4 and HONOR[ nn ] )
		return cls, f and ( '<i>' .. f .. '</i>' ) or ''
	end
	local function drawTile( k, v, classes, id )
		local c = v:sub( 1, 1 )
		if c == 'S' then
			return '<span class="mj-sc' .. attr( classes, id ) .. at( k ) .. '><i>' .. thousands( tonumber( v:sub( 2 ) ) ) .. '</i></span>'
		elseif c == 'R' then
			return '<span class="mj-rs' .. attr( classes, id ) .. at( k ) .. '></span>'
		elseif c == 'x' then
			return '<span class="mj-t mj-x' .. attr( classes, id ) .. at( k ) .. '></span>'
		end
		if c == 'H' then -- a hand: its tiles placed in it from its left
			local out, i = {}, 0
			for code in v:sub( 2 ):gmatch( '%d+' ) do
				local cls, inner = face( tonumber( code ), '' )
				out[ #out + 1 ] = '<span class="' .. cls .. '" style="left:' .. i .. 'em">' .. inner .. '</span>'
				i = i + 1
			end
			return '<span class="mj-hd' .. attr( classes, id ) .. at( k ) .. '>' .. table.concat( out ) .. '</span>'
		end
		local cls, inner = face( tonumber( v:match( '^%d+' ) ), v:match( '%a*$' ) )
		return '<span class="' .. cls .. attr( classes, id ) .. at( k ) .. '>' .. inner .. '</span>'
	end
	local items = C.itemsFromBoards( boards, last, squares, drawTile )
	-- for the optional script mahjong-play.js: every step as data, numbers only (it is repeated for every step, and quotes
	-- cost six bytes each once escaped): [ dealer, who draws next (-1: someone discards), tiles left, riichi sticks, dora
	-- shown, 1 if the round is over, who discarded the tile that can be called (-1: none), that tile, [ the dora
	-- indicators ], [ the sizes of the table, in tiles: LW W TH SIDE GAP MGAP ROW BH TOP ],
	-- then for each player [ hand, tile drawn (0: none), the melds as kind (1 pon, 2 chi, 3 kan, 4 closed kan, 5 added
	-- kan) width offset then for each tile its place, the tile and how (0 upright, 1 on its side, 2 on its side above,
	-- 3 face down), the discards as tile + 100 if on its side + 200 if it was the tile drawn, score, 1 if riichi ] ]
	if play then
		local over = type( round[ 5 + 12 ] ) == 'table'
		local KIND = { pon = 1, chi = 2, kan = 3, ankan = 4, kakan = 5 }
		local HOW = { [ '' ] = 0, y = 1, k = 2, x = 3 }
		local payloads = {}
		for s = 0, last do
			local st = states[ s ]
			local snap, row = st.snap, {}
			local f, ld = st.focus, nil
			if f and f.pond and snap.players[ f.p ].pond[ f.pond ] then ld = { f.p, snap.players[ f.p ].pond[ f.pond ][ 1 ] } end
			local n = -1
			if ld then n = ( ld[ 1 ] + 1 ) % 4 elseif s == 0 then n = info.dealer end
			row = { info.dealer, n, snap.left, snap.sticks, snap.dora, ( over and s == last ) and 1 or 0, ld and ld[ 1 ] or -1, ld and ld[ 2 ] or 0,
				round[ 3 ], { LW, W, TH, SIDE, GAP, MGAP, ROW, BH, TOP } }
			for p = 0, 3 do
				local pl, melds, pond = snap.players[ p ], {}, {}
				for _, m in ipairs( pl.melds ) do
					melds[ #melds + 1 ] = { KIND[ m.kind ], m.width, m.offset }
					local mm = melds[ #melds ]
					for _, pc in ipairs( m.places ) do
						mm[ #mm + 1 ] = pc[ 1 ]; mm[ #mm + 1 ] = pc[ 2 ]; mm[ #mm + 1 ] = HOW[ pc[ 3 ] ]
					end
				end
				for i, d in ipairs( pl.pond ) do pond[ i ] = d[ 1 ] + ( d[ 2 ] == 'y' and 100 or 0 ) + ( d[ 3 ] == 'g' and 200 or 0 ) end
				row[ #row + 1 ] = { pl.hand, pl.drawn or 0, melds, pond, pl.score, pl.riichi and 1 or 0 }
			end
			payloads[ s ] = mw.text.jsonEncode( row )
		end
		for _, it in ipairs( C.playItems( payloads, last ) ) do items[ #items + 1 ] = it end
	end
	for s = 1, last do
		local f = focusOf[ s ]
		if f then
			items[ #items + 1 ] = { born = s, died = s + 1 <= last and s + 1 or nil, draw = function( classes, id )
				return '<span class="mj-h' .. ( f[ 2 ] and ' mj-y' or '' ) .. attr( classes, id ) .. at( f[ 1 ] ) .. '></span>'
			end }
		end
	end

	-- what does not change in the round: the seats, the label of the dora
	local grid = { '<span class="mj-lb" style="left:0em;top:0em"><i>' .. MSG.dora .. '</i></span>' }
	for p = 0, 3 do
		local wind = ( p - info.dealer ) % 4 + 1
		grid[ #grid + 1 ] = '<span class="mj-wd' .. ( wind == 1 and ' mj-dl' or '' ) .. '" style="left:0em;top:' .. num( y0( p ) ) ..
			'em"><i>' .. HONOR[ wind ] .. '</i></span>'
	end

	local function rest( s )
		local st = states[ s ]
		local snap = st.snap
		local right = string.format( MSG.left, snap.left ) ..
			( snap.sticks > 0 and ( ' · ' .. ( snap.sticks == 1 and MSG.stick or string.format( MSG.sticks, snap.sticks ) ) ) or '' )
		local sr = ''
		if s == s0 then
			local out = {}
			for p = 0, 3 do
				local pl, names = snap.players[ p ], {}
				for _, t in ipairs( pl.hand ) do names[ #names + 1 ] = tileName( t ) end
				if pl.drawn then names[ #names + 1 ] = tileName( pl.drawn ) end
				local line = info.seat( p ) .. ': ' .. table.concat( names, ' ' )
				for _, m in ipairs( pl.melds ) do
					local ts = {}
					for _, pc in ipairs( m.places ) do ts[ #ts + 1 ] = tileName( pc[ 2 ] ) end
					line = line .. '; ' .. MSG.called .. ' ' .. table.concat( ts, ' ' )
				end
				out[ #out + 1 ] = line .. '.'
			end
			sr = C.screenReader( table.concat( out, ' ' ) )
		end
		return C.status( ( s > 0 and ( s .. '. ' ) or '' ) .. st.text, right ) .. C.comment( st.comment ) .. sr
	end

	local navs, below, layers
	if interactive then
		layers, navs = C.stepper( { gid = gid, last = last, start = s0, items = items, rest = rest, jump = C.jump( args ), budget = play and 380000 or nil } )
	else
		layers, below = C.fixed( items, s0 ), ''
	end

	local head = ''
	if C.flag( args.info, true ) then
		local title = trim( args.title )
		if not title and type( data.title ) == 'table' then
			local parts = {}
			for _, t in ipairs( data.title ) do
				if type( t ) == 'string' and trim( t ) then parts[ #parts + 1 ] = esc( trim( t ) ) end
			end
			if #parts > 0 then title = table.concat( parts, ' · ' ) end
		end
		local rowsHTML, named = {}, false
		for p = 0, 3 do
			local name = trim( args[ 'player' .. ( p + 1 ) ] )
			if not name and type( data.name ) == 'table' and type( data.name[ p + 1 ] ) == 'string' and trim( data.name[ p + 1 ] ) then
				name = esc( trim( data.name[ p + 1 ] ) )
			end
			named = named or name ~= nil
			local wind = ( p - info.dealer ) % 4 + 1
			rowsHTML[ #rowsHTML + 1 ] = '<span class="mj-hw' .. ( wind == 1 and ' mj-dl' or '' ) .. '" role="img" aria-label="' ..
				WINDS[ wind ] .. '">' .. HONOR[ wind ] .. '</span><b>' .. ( name or ( 'Player ' .. ( p + 1 ) ) ) .. '</b>'
		end
		local meta = { string.format( MSG.round, WINDS[ math.floor( info.kyoku / 4 ) % 4 + 1 ], info.kyoku % 4 + 1 ) ..
			' · ' .. string.format( MSG.honba, info.honba ) }
		if trim( args.date ) then meta[ #meta + 1 ] = trim( args.date ) end
		if trim( args.result ) then meta[ #meta + 1 ] = trim( args.result ) end
		local out = {}
		if title then out[ #out + 1 ] = '<div class="bv-title">' .. title .. '</div>' end
		if named then out[ #out + 1 ] = '<div class="bv-players">' .. table.concat( rowsHTML ) .. '</div>' end
		out[ #out + 1 ] = '<div class="bv-meta">' .. table.concat( meta, ' · ' ) .. '</div>'
		head = '<div class="bv-head">' .. table.concat( out ) .. '</div>'
	end
	return C.viewer( {
		tools = C.tools( args, interactive ),
		history = C.history( args, { gid = gid, last = last, start = s0, states = states, interactive = interactive } ),
		download = C.download( args, record, 'json' ),
		game = 'mj', anim = C.animation( args ), sound = C.flag( args.sound, false ), width = C.width( args ) or ( num( ( W + 2 * PAD ) * TILE ) .. 'em' ),
		align = C.align( args ), wood = W + 2 * PAD,
		head = head, label = MSG.board, w = W, h = H, grid = table.concat( grid ) .. layers,
		navs = navs, below = below, caption = trim( args.caption ),
	} )
end

local p = C.module( MSG.name, STYLES, build )
p._replay, p._parseMeld, p._points, p._yaku, p._roundOf, p._tileName = replay, parseMeld, points, yaku, roundOf, tileName
return p
