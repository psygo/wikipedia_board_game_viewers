-- Tests of Module:GobanViewer. Run through src/go/test/test.lua.
local h = require( 'harness' )
local SGF = require( 'Module:SGF' )
local p = assert( loadfile( 'src/go/lua/Module_GobanViewer.lua' ) )()
local eq, check, has, hasNot, countOf = h.eq, h.check, h.has, h.hasNot, h.countOf

local function build( args )
	local html, err = p._build( args )
	if not html then error( 'build failed: ' .. tostring( err ), 2 ) end
	return html
end
local function replay( text )
	local root = SGF.parse( text )[ 1 ]
	local cols, rows = SGF.size( root )
	return p._replay( root, cols, rows )
end
-- stones on the board at state s, as "Bcr" strings, sorted
local function stoneCount( html )
	local n = 0
	for _ in html:gmatch( 'class="gbv%-[bw][" ]' ) do n = n + 1 end
	return n
end
local function boardAt( game, s )
	local out = {}
	for _, st in ipairs( game.stones ) do
		if st.born <= s and s < ( st.died or math.huge ) then out[ #out + 1 ] = st.color .. st.c .. st.r end
	end
	table.sort( out )
	return table.concat( out, ' ' )
end

---------------------------------------------------------------- rules
local g = replay( '(;SZ[5];B[cc];W[bc];B[aa];W[dc];B[ae];W[cb];B[ea];W[cd])' )
eq( 'states', g.last, 8 )
eq( 'surrounded stone is captured', g.stones[ 1 ].died, 8 )
eq( 'captures counted for White', g.states[ 8 ].caps.W, 1 )
eq( 'no capture before', g.states[ 7 ].caps.W, 0 )
eq( 'move numbers', g.states[ 8 ].number, 8 )
eq( 'last move', g.states[ 8 ].move.c .. g.states[ 8 ].move.r, '23' )

g = replay( '(;SZ[5];B[aa];W[ba];B[ee];W[ab])' )
eq( 'corner capture', g.stones[ 1 ].died, 4 )

g = replay( '(;SZ[5]AB[aa][ba][ca]AW[ab][bb][cb];W[da])' )
eq( 'group of three captured at once', boardAt( g, 1 ), 'W01 W11 W21 W30' )
eq( 'three captures', g.states[ 1 ].caps.W, 3 )

-- suicide: the stone (or group) that has no liberty and captures nothing goes
g = replay( '(;SZ[5]AW[ba][ab];B[aa])' )
eq( 'suicide removes the stone', boardAt( g, 1 ), 'W01 W10' )
eq( 'suicide counts for the other side', g.states[ 1 ].caps.W, 1 )

-- ko: a capture comes before the suicide check, and the retake works
local KO = '(;SZ[5]AB[ac][bb][bd]AW[cb][dc][cd][bc];B[cc];W[bc];B[ee];W[aa];B[cc])'
g = replay( KO )
eq( 'ko: Black takes', g.states[ 1 ].caps.B, 1 )
eq( 'ko: White retakes', g.states[ 2 ].caps.W, 1 )
eq( 'ko: Black takes back', g.states[ 5 ].caps.B, 2 )
check( 'ko: the taken stone is back', boardAt( g, 2 ):find( 'W12', 1, true ) ~= nil, boardAt( g, 2 ) )

g = replay( '(;SZ[19];B[pd];W[];B[tt];W[dp])' )
check( 'empty value is a pass', g.states[ 2 ].move.pass )
check( 'tt is a pass on 19x19', g.states[ 3 ].move.pass )
eq( 'passes count as moves', g.states[ 4 ].number, 4 )
g = replay( '(;SZ[9]AB[ee][ff];AE[ee];B[ee]MN[40];W[gg])' )
eq( 'AE removes', g.stones[ 1 ].died, 1 )
eq( 'MN sets the move number', g.states[ 2 ].number, 40 )
eq( 'numbering goes on from MN', g.states[ 3 ].number, 41 )
g = replay( '(;SZ[9];B[ee];W[ee])' )
eq( 'a stone on an occupied point replaces it', boardAt( g, 2 ), 'W44' )
g = replay( '(;SZ[9]PL[W]LB[ee:A][ff:long]TR[aa]C[  hello  ])' )
eq( 'player to move', g.states[ 0 ].toPlay, 'W' )
eq( 'marks', #g.states[ 0 ].marks, 3 )
eq( 'comment trimmed', g.states[ 0 ].comment, 'hello' )

---------------------------------------------------------------- star points
eq( '19x19 star points', #p._hoshi( 19 ), 9 )
eq( '13x13 star points', #p._hoshi( 13 ), 9 )
eq( '9x9 star points', #p._hoshi( 9 ), 5 )
eq( '6x6 none', #p._hoshi( 6 ), 0 )

---------------------------------------------------------------- regions
local rg = p._region( 'A19:K10', 19, 19 )
eq( 'region from coordinates', rg.c0 .. rg.c1 .. ',' .. rg.r0 .. rg.r1, '09,09' )
rg = p._region( 'k10-a19', 19, 19 )
eq( 'region in any order and case', rg.c0 .. rg.c1 .. ',' .. rg.r0 .. rg.r1, '09,09' )
rg = p._region( 'pa:ss', 19, 19 )
eq( 'region from SGF points', rg.c0 .. '-' .. rg.c1 .. ',' .. rg.r0 .. '-' .. rg.r1, '15-18,0-18' )
check( 'I is not a column', p._region( 'I1:K3', 19, 19 ) == nil )
check( 'off the board', p._region( 'A20:K10', 19, 19 ) == nil )

---------------------------------------------------------------- a fixed diagram
local html = build( { sgf = '(;SZ[9]AB[cc]AW[gg];B[ee])', controls = 'no' } )
local ok, why = h.balanced( html )
check( 'diagram balanced', ok, why )
hasNot( 'one line of HTML (newlines would become paragraphs)', html, '\n' )
hasNot( 'no collapsible without controls', html, 'mw-collapsible' )
hasNot( 'no buttons without controls', html, 'gbv-btn' )
eq( 'diagram shows the end by default', stoneCount( html ), 3 )
has( 'last move marked', html, 'class="gbv-lmb"' )
has( 'board size label', html, 'aria-label="Go board, 9×9"' )
has( 'a tile of whole pixels, from the width of the wood (9 + 2 × 0.125 tiles)', html, '--t:calc(2*round(down,(10.8108cqw - 1px)/2,1px) + 1px)' )
has( 'the board takes the tile as its font size', html, '<div class="gbv-board" style="font-size:var(--t)">' )
has( 'default width: 2.1em per tile of wood', html, 'style="width:19.425em;' )
has( 'the grid, in tiles', html, 'aria-label="Go board, 9×9" style="width:9em;height:9em"' )
eq( 'lines', countOf( html, 'class="gbv-h' ) .. ' ' .. countOf( html, 'class="gbv-v' ), '9 9' )
eq( 'edge lines', countOf( html, ' gbv-e gbv-e' ), 4 )
for _, side in ipairs { 'h gbv-e gbv-et', 'h gbv-e gbv-eb', 'v gbv-e gbv-el', 'v gbv-e gbv-er' } do
	eq( 'edge line: gbv-' .. side, countOf( html, 'class="gbv-' .. side .. '"' ), 1 )
end
has( 'a line is given its tile only', html, '<span class="gbv-h" style="top:1em"></span>' )
has( 'edge lines come last', html, '<span class="gbv-v gbv-e gbv-er" style="left:8em"></span><span class="gbv-o"' )
eq( 'star points', countOf( html, 'class="gbv-o"' ), 5 )
has( 'star point at the corner of its tile', html, '<span class="gbv-o" style="left:4em;top:4em"></span>' )
hasNot( 'no coordinates by default', html, 'gbv-cx' )
hasNot( 'no coordinate class by default', html, 'gbv-xy' )
has( 'stone position, in whole tiles', html, 'class="gbv-b" style="left:2em;top:2em"' )
has( 'screen reader text', html, 'Black: C7, E5. White: G3.' )
html = build( { sgf = '(;SZ[9]AB[cc]AW[gg];B[ee])', controls = 'no', coords = 'yes' } )
has( 'coordinates take one tile', html, 'style="width:10em;height:10em"' )
has( 'and widen the wood', html, '--t:calc(2*round(down,(9.756cqw - 1px)/2,1px) + 1px)' )
has( 'coordinates class', html, 'class="gbv-board gbv-xy"' )
has( 'columns skip I', html, '<span>H</span><span>J</span>' )
has( 'rows count up from the bottom', html, '<span>9</span><span>8</span>' )
has( 'stones move by the margin', html, 'class="gbv-b" style="left:3em;top:2em"' )
html = build( { sgf = '(;SZ[9]AB[cc]AW[gg];B[ee])', controls = 'no', move = '0' } )
eq( 'move=0 shows the setup', stoneCount( html ), 2 )

-- a numbered figure: the position before move `from`, then every move numbered
html = build( { sgf = KO, controls = 'no', numbers = 'yes', coords = 'no' } )
ok, why = h.balanced( html )
check( 'figure balanced', ok, why )
has( 'first move numbered', html, '"><span>1</span></span>' )
has( 'retake on a setup stone is a note', html, '2 at B3' )
has( 'second take is a note', html, '5 at 1' )
has( 'notes', html, '<div class="gbv-notes">' )
check( 'the figure keeps the taken stone', html:find( 'class="gbv-w" style="left:1em;top:2em"', 1, true ) ~= nil )
hasNot( 'no last-move ring in a figure', html, 'gbv-lm' )
html = build( { sgf = '(;SZ[9];B[aa];W[bb];B[cc];W[];B[dd])', controls = 'no', numbers = 'yes', from = '3', coords = 'no' } )
hasNot( 'moves before from are not numbered', html, '<span>2</span>' )
has( 'from numbers from there', html, '"><span>3</span></span>' )
has( 'pass note', html, '4 pass' )

html = build( { sgf = '(;SZ[9];B[ee];W[cc]LB[ee:A][gg:B])', controls = 'no', numbers = 'yes', coords = 'no' } )
hasNot( 'a figure draws no label over a number', html, '<span>A</span>' )
has( 'a figure keeps labels on empty points', html, '<span>B</span>' )

-- marks and labels
html = build( { sgf = '(;SZ[9]AB[cc];W[dd]LB[cc:A][ee:B][ff:long]TR[dd]SQ[aa]CR[bb]MA[gg])', controls = 'no' } )
has( 'label on a black stone', html, 'gbv-k gbv-lb gbv-on-b" aria-hidden="true" style="left:2em;top:2em"><span>A</span>' )
hasNot( 'a mark on the last move takes the place of the ring', html, 'gbv-lmw' )
has( 'label on an empty point', html, 'gbv-k gbv-lb gbv-on-e' )
has( 'long label is smaller', html, 'gbv-lb gbv-on-e gbv-long' )
has( 'triangle glyph', html, 'gbv-tr gbv-on-w" aria-hidden="true" style="left:3em;top:3em"><span>△</span>' )
has( 'square', html, 'gbv-k gbv-sq gbv-on-e' )
has( 'circle', html, 'gbv-k gbv-cr gbv-on-e' )
has( 'cross', html, 'gbv-k gbv-ma gbv-on-e' )

-- a region
html = build( { sgf = '(;SZ[19];B[pd];W[dp];B[qp])', controls = 'no', region = 'K19:T10' } )
eq( 'region: stones inside only', stoneCount( html ), 1 )
eq( 'region: lines', countOf( html, 'class="gbv-h' ), 10 )
has( 'region: the cut sides (left and bottom) are marked', html, 'class="gbv-board gbv-cutl gbv-cutb"' )
has( 'region: more wood on the cut sides (10 + 0.625 + 0.125 tiles)', html, '--t:calc(2*round(down,(9.3023cqw - 1px)/2,1px) + 1px)' )
eq( 'region: two edges (top and right)', countOf( html, ' gbv-e gbv-e' ), 2 )
has( 'region: the top edge', html, '<span class="gbv-h gbv-e gbv-et" style="top:0em"></span>' )
has( 'region: the right edge', html, 'class="gbv-v gbv-e gbv-er"' )
html = build( { sgf = '(;SZ[19];B[pd];W[dp];B[qp])', controls = 'no', region = 'K19:T10', coords = 'yes' } )
has( 'region: columns', html, '<span>K</span><span>L</span>' )
has( 'region: coordinates and cut sides', html, 'class="gbv-board gbv-xy gbv-cutl gbv-cutb"' )
html = build( { sgf = '(;SZ[19]VW[aa:ii];B[cc];W[pp])', controls = 'no' } )
eq( 'VW crops like region', stoneCount( html ), 1 )

-- the players line
html = build( { sgf = '(;SZ[9]PB[Honinbo Shusaku]BR[4d]PW[Gennan Inseki]KM[0]RE[B+2]DT[1846-09-11]EV[Castle game];B[ee])' } )
has( 'title from EV', html, '<div class="gbv-title">Castle game</div>' )
has( 'black player and rank', html, '<div class="gbv-players"><span class="gbv-dot gbv-dot-b" role="img" aria-label="Black"></span><b>Honinbo Shusaku 4d</b>' )
has( 'white player', html, '<span class="gbv-dot gbv-dot-w" role="img" aria-label="White"></span><b>Gennan Inseki</b></div>' )
has( 'the facts, with the length of the game', html, '<div class="gbv-meta">1846-09-11 · Komi 0 · Black won by 2 points · 1 move</div>' )
hasNot( 'no length when it would be the only line', build( { sgf = '(;SZ[9];B[ee];W[cc])' } ), 'gbv-head' )
hasNot( 'no length in a diagram', build( { sgf = '(;SZ[9]KM[6.5];B[ee];W[cc])', controls = 'no' } ), 'moves' )
has( 'result in words', html, 'Black won by 2 points' )
has( 'komi', html, 'Komi 0' )
has( 'date', html, '1846-09-11' )
html = build( { sgf = '(;PB[x]RE[W+R];B[aa])', black = '[[Honinbo Shusaku]]', result = "''Jigo''", title = 'T' } )
has( 'player given as wikitext', html, '[[Honinbo Shusaku]]' )
has( 'result given as wikitext', html, "''Jigo''" )
has( 'title given', html, '<div class="gbv-title">T</div>' )
html = build( { sgf = '(;RE[W+R];B[aa])', info = 'no' } )
hasNot( 'info=no', html, 'gbv-head' )
for re, words in pairs( { [ 'W+R' ] = 'White won by resignation', [ 'B+T' ] = 'Black won by time', [ 'W+1' ] = 'White won by 1 point',
	[ 'B+0.5' ] = 'Black won by 0.5 points', [ '0' ] = 'Draw', Void = 'No result', [ 'B+' ] = 'Black won' } ) do
	has( 'result ' .. re, build( { sgf = '(;RE[' .. re .. '];B[aa])' } ), words )
end

-- escaping: the record is data, never markup
html = build( { sgf = [==[(;PB[<script>x</script>]PW[[[Link\]\]]GN[''bold'' {{tpl}}]RE[a|b]C[http://x.org
* not a list];B[aa]LB[aa:<i>];W[bb])]==] } )
hasNot( 'no tag from the record', html, '<script' )
hasNot( 'no italic tag from a label', html, '<i>' )
hasNot( 'no wikilink from the record', html, '[[Link' )
hasNot( 'no bold from the record', html, "''bold''" )
hasNot( 'no template from the record', html, '{{tpl' )
hasNot( 'no external link from the record', html, 'http://x' )
has( 'comment line breaks', html, '<br>&#42; not a list' )
local okb = h.balanced( html )
check( 'escaped record balanced', okb )

---------------------------------------------------------------- errors (a red message, never a crash)
local function errs( name, args, needle )
	local r = p.main( mw.frame( args ) )
	has( name .. ' is an error', r, '<strong class="error">GobanViewer: ' )
	has( name .. ' says why', r, needle )
end
errs( 'no sgf', {}, 'no SGF' )
errs( 'bad sgf', { sgf = '(;B[aa' }, 'unclosed property value' )
errs( 'bad size', { sgf = '(;SZ[99])' }, 'board size' )
errs( 'bad move point', { sgf = '(;SZ[9];B[zz])' }, 'move 1: point &#34;zz&#34; is off the board' )
errs( 'bad setup point', { sgf = '(;SZ[9]AB[zz])' }, 'AB: ' )
errs( 'missing page', { page = 'Nowhere' }, 'does not exist' )
errs( 'missing game', { sgf = '(;B[aa])', game = '2' }, 'has 1 game' )
errs( 'bad move', { sgf = '(;B[aa])', move = 'x' }, 'not a move number' )
errs( 'move past the end', { sgf = '(;B[aa];W[bb])', move = '5' }, 'has 2 moves' )
errs( 'bad region', { sgf = '(;B[aa])', region = 'Z1:A1' }, 'two corners' )
errs( 'bad width', { sgf = '(;B[aa])', width = '10px;position:fixed' }, 'use em, px or %' )
errs( 'bad size', { sgf = '(;B[aa])', size = 'big' }, 'size&#61;big: use em, px or %' )
errs( 'bad align', { sgf = '(;B[aa])', align = 'top' }, 'align&#61;top' )
errs( 'bad id', { sgf = '(;B[aa])', id = 'a b' }, 'letters and digits' )
errs( 'bad jump', { sgf = '(;B[aa])', jump = '-2' }, 'jump&#61;-2' )

---------------------------------------------------------------- input routes
mw_mock_pages[ 'Go/Game' ] = '<pre>(;SZ[9];B[ee])</pre>'
html = build( { page = 'Go/Game', controls = 'no' } )
eq( 'page= reads the page, without its <pre>', stoneCount( html ), 1 )
mw_mock_nowiki[ '00000001' ] = '(;SZ[9];B[ee]C[1 < 2 & "x"];W[cc])'
html = build( { sgf = '\127\'"`UNIQ--nowiki-00000001-QINU`"\'\127' } )
eq( 'sgf=<nowiki>...</nowiki> is read', stoneCount( html ), 2 )
has( 'and its entities decoded (then escaped again for the page)', html, '1 &#60; 2 &#38; &#34;x&#34;' )
html = build( { [ 1 ] = '(;SZ[9];B[ee])', controls = 'no' } )
eq( 'first positional argument', stoneCount( html ), 1 )
local fromTemplate = p.main( mw.frame( { controls = 'yes' }, { sgf = '(;SZ[9];B[ee];W[cc])', controls = 'no' } ) )
has( 'template arguments win', fromTemplate, '<templatestyles src="Module:GobanViewer/styles.css" />' )
hasNot( 'template controls=no is read', fromTemplate, 'gbv-btn' )
html = build( { sgf = '(;GM[1];B[aa])(;SZ[9];B[ee];W[cc])', game = '2', controls = 'no' } )
has( 'game=2 picks the second record', html, '9×9' )

---------------------------------------------------------------- the viewer, simulated
-- What jquery.makeCollapsible does with the output: which collapsibles are shown, and what each button
-- of each move caption toggles (a toggler toggles every collapsible named in its classes).
local function simulate( out )
	local sim = { shown = {}, navs = {}, toggled = {} }
	for attrs in out:gmatch( '<%w+([^>]*)>' ) do
		local id = attrs:match( 'id="mw%-customcollapsible%-([^"]+)"' )
		if id then
			check( 'unique id ' .. id, sim.shown[ id ] == nil )
			local cls = ' ' .. attrs:match( 'class="([^"]*)"' ) .. ' '
			sim.shown[ id ] = not cls:find( ' mw-collapsed ', 1, true )
		end
		for t in ( attrs:match( 'class="([^"]*)"' ) or '' ):gmatch( 'mw%-customtoggle%-(%S+)' ) do sim.toggled[ t ] = true end
	end
	for nid, bar in out:gmatch( 'class="gbv%-nav[^"]*" id="mw%-customcollapsible%-([%w%-]+)"[^>]*>(.-)<div class="gbv%-status">' ) do
		local buttons = {}
		for cls, title in bar:gmatch( '<span class="gbv%-btn ([^"]*)" role="button" title="([^"]*)"' ) do
			local ids = {}
			for t in cls:gmatch( 'mw%-customtoggle%-(%S+)' ) do ids[ #ids + 1 ] = t end
			buttons[ title ] = ids
		end
		sim.navs[ nid ] = buttons
	end
	function sim.current()
		local found
		for id in pairs( sim.navs ) do
			if sim.shown[ id ] then
				if found then error( 'two captions shown: ' .. found .. ' and ' .. id ) end
				found = id
			end
		end
		return found
	end
	function sim.click( title )
		local ids = sim.navs[ sim.current() ][ title ]
		if not ids then error( 'no button "' .. title .. '" in ' .. sim.current() ) end
		for _, id in ipairs( ids ) do
			if sim.shown[ id ] == nil then error( 'toggler for a missing element ' .. id ) end
			sim.shown[ id ] = not sim.shown[ id ]
		end
	end
	return sim
end

-- Checks that the shown elements are those of state s: its caption, its marks, its stones.
local function verify( name, sim, game, gid, s )
	local cur = sim.current()
	if cur ~= gid .. '-n' .. s then
		check( name .. ': caption of state ' .. s, false, 'shown: ' .. tostring( cur ) )
		return false
	end
	for id, shown in pairs( sim.shown ) do
		local n = tonumber( id:match( '%-s(%d+)$' ) )
		local want
		if n then
			local st = game.stones[ n ]
			want = st.born <= s and s < ( st.died or math.huge )
		end
		if want ~= nil and want ~= shown then
			check( name .. ': state ' .. s .. ', element ' .. id, false, 'shown ' .. tostring( shown ) .. ', want ' .. tostring( want ) )
			return false
		end
	end
	return true
end

local KISEI = h.read( 'src/go/data/kisei_1983_game7.sgf' )
html = build( { sgf = KISEI, id = 'k', jump = '10' } )
ok, why = h.balanced( html )
check( 'Kisei balanced', ok, why )
hasNot( 'Kisei: one line', html, '\n' )
local game = replay( KISEI )
eq( 'Kisei: 268 moves', game.last, 268 )
local sim = simulate( html )
for id in pairs( sim.shown ) do
	check( 'every collapsible has a toggler (else MediaWiki adds a [hide] link): ' .. id, sim.toggled[ id ] )
end
for t in pairs( sim.toggled ) do check( 'every toggler names an element: ' .. t, sim.shown[ t ] ~= nil ) end
check( 'starts at move 0', verify( 'start', sim, game, 'k', 0 ) )
has( 'numbers start hidden', html, 'class="gbv-flag mw-collapsible mw-collapsed" id="mw-customcollapsible-k-num"' )
has( 'previous is off at the start', html, '<span class="gbv-btn gbv-prev gbv-off"></span>' )
has( 'the move number, between the arrows', html, '<span class="gbv-btn gbv-prev gbv-off"></span><b>0</b><span class="gbv-btn gbv-next ' )
has( 'the buttons are in a bar', html, 'id="mw-customcollapsible-k-n0" data-pl="B"><div class="gbv-bar">' )
has( 'play: the size of the board on the grid', html, 'data-go="19 19 0 0 0"' )
has( 'play: after a move the ring says who plays: no data-pl', html, 'id="mw-customcollapsible-k-n1"><div class="gbv-bar">' )
has( 'status after a move', html, '<span>Black R16</span>' )

local s, allOk = 0, true
while s < game.last and allOk do
	sim.click( 'Next move' ); s = s + 1
	allOk = verify( 'next', sim, game, 'k', s )
end
check( 'next steps through all 268 moves', allOk and s == 268 )
while s > 0 and allOk do
	sim.click( 'Previous move' ); s = s - 1
	allOk = verify( 'previous', sim, game, 'k', s )
end
check( 'previous steps back to the start', allOk and s == 0 )
while s < game.last and allOk do
	sim.click( 'Forward 10 moves' ); s = math.min( game.last, s + 10 )
	allOk = verify( 'forward 10', sim, game, 'k', s )
end
check( 'forward 10 reaches the end', allOk and s == 268 )
while s > 0 and allOk do
	sim.click( 'Back 10 moves' ); s = math.max( 0, s - 10 )
	allOk = verify( 'back 10', sim, game, 'k', s )
end
check( 'back 10 reaches the start', allOk and s == 0 )
-- a mixed walk
for _, b in ipairs( { 'Forward 10 moves', 'Next move', 'Next move', 'Back 10 moves', 'Forward 10 moves', 'Previous move' } ) do
	sim.click( b )
	s = ( { [ 'Forward 10 moves' ] = math.min( game.last, s + 10 ), [ 'Back 10 moves' ] = math.max( 0, s - 10 ),
		[ 'Next move' ] = s + 1, [ 'Previous move' ] = s - 1 } )[ b ]
	allOk = allOk and verify( 'mixed', sim, game, 'k', s )
end
check( 'a mixed walk', allOk )
has( 'one # button, outside the captions', html, 'class="gbv-btn gbv-numbtn mw-customtoggle-k-num" role="button"' )
eq( 'only one # button', countOf( html, 'gbv-numbtn' ), 1 )
has( 'the # button, in the toolbar, on a row of its own', html, '<div class="gbv-tools"><span class="gbv-btn gbv-numbtn mw-customtoggle-k-num" role="button" title="Show or hide the move numbers">#</span></div><div class="gbv-nav' )
has( 'marks are in the captions, with the board font size', html, '<span class="gbv-lmb" style="left:16em;top:3em;font-size:var(--t)"></span></div>' )

-- opening elsewhere, and with numbers shown
html = build( { sgf = KISEI, id = 'k', move = '150', numbers = 'yes' } )
sim = simulate( html )
check( 'opens at move 150', verify( 'move=150', sim, game, 'k', 150 ) )
check( 'numbers start shown', sim.shown[ 'k-num' ] == true )
html = build( { sgf = KISEI, id = 'k', move = 'end' } )
sim = simulate( html )
check( 'opens at the end', verify( 'move=end', sim, game, 'k', 268 ) )
has( 'next is off at the end', html, '<span class="gbv-btn gbv-next gbv-off"></span>' )

-- a region: elements outside it are neither drawn nor toggled
html = build( { sgf = KISEI, id = 'k', region = 'A19:K10' } )
sim = simulate( html )
local n = 0
while n < game.last do
	sim.click( 'Next move' ); n = n + 1
	if sim.current() ~= 'k-n' .. n then break end
end
eq( 'region: steps through every move', n, 268 )
for id in pairs( sim.shown ) do
	local k = tonumber( id:match( '%-s(%d+)$' ) )
	if k then
		local st = game.stones[ k ]
		check( 'region: only stones inside ' .. id, st.c <= 9 and st.r <= 9 )
	end
end

-- ⏮ « » ⏭: within the budget only
html = build( { sgf = KISEI } )
hasNot( 'a long game: no « » by default', html, 'Forward 10' )
hasNot( 'a long game: no ⏮ ⏭', html, 'First move' )
has( 'autoplay: runs and pause for the script', build( { sgf = KISEI, autoplay = '2', delay = '500' } ), 'data-autoplay="2" data-delay="500"' )
has( 'autoplay: the default pause', build( { sgf = KISEI, autoplay = '3' } ), 'data-autoplay="3" data-delay="700"' )
hasNot( 'no autoplay by default', build( { sgf = KISEI } ), 'data-autoplay' )
hasNot( 'autoplay=no', build( { sgf = KISEI, autoplay = 'no' } ), 'data-autoplay' )
hasNot( 'autoplay on a figure (no buttons) is ignored', build( { sgf = KISEI, controls = 'no', autoplay = '2' } ), 'data-autoplay' )
check( 'autoplay=12 is refused', not p._build( { sgf = KISEI, autoplay = '12' } ) )
check( 'autoplay with delay=50 is refused', not p._build( { sgf = KISEI, autoplay = '2', delay = '50' } ) )
check( 'autoplay with an injected value is refused', not p._build( { sgf = KISEI, autoplay = '2" onclick="x' } ) )
hasNot( 'jump=no', build( { sgf = KISEI, jump = 'no' } ), 'Forward 10' )
local NINE = h.read( 'src/go/data/example_9x9.sgf' )
local nine = replay( NINE )
html = build( { sgf = NINE, id = 'n' } )
ok, why = h.balanced( html )
check( '9x9 balanced', ok, why )
for _, t in ipairs( { 'First move', 'Back 10 moves', 'Previous move', 'Next move', 'Forward 10 moves', 'Last move' } ) do
	has( 'a short game has every button: ' .. t, html, 'title="' .. t .. '"' )
end
has( 'the buttons in order', html, 'gbv-first gbv-off"></span><span class="gbv-btn gbv-back gbv-off"></span><span class="gbv-btn gbv-prev gbv-off"></span><b>0</b><span class="gbv-btn gbv-next ' )
sim = simulate( html )
for id in pairs( sim.shown ) do check( '9x9: every collapsible has a toggler: ' .. id, sim.toggled[ id ] ) end
s, allOk = 0, true
for _, b in ipairs( { 'Last move', 'First move', 'Forward 10 moves', 'Forward 10 moves', 'Back 10 moves', 'Next move',
	'Last move', 'Previous move', 'Back 10 moves', 'Back 10 moves', 'Next move', 'First move' } ) do
	sim.click( b )
	s = ( { [ 'First move' ] = 0, [ 'Last move' ] = nine.last, [ 'Forward 10 moves' ] = math.min( nine.last, s + 10 ),
		[ 'Back 10 moves' ] = math.max( 0, s - 10 ), [ 'Next move' ] = s + 1, [ 'Previous move' ] = s - 1 } )[ b ]
	allOk = allOk and verify( '9x9 ' .. b, sim, nine, 'n', s )
end
check( '9x9: a walk with every button', allOk )
html = build( { sgf = NINE, jump = 'no' } )
has( 'jump=no keeps ⏮ ⏭', html, 'title="Last move"' )
hasNot( 'jump=no drops « »', html, 'gbv-fwd' )
html = build( { sgf = NINE, jump = '4' } )
has( 'jump=4', html, 'title="Forward 4 moves"' )
html = build( { sgf = '(;SZ[9];B[ee];W[cc];B[gg])', jump = '10' } )
hasNot( 'no « » when the game is shorter than the step', html, 'gbv-fwd' )
has( 'but ⏮ ⏭', html, 'gbv-last' )
-- small games, ids
html = build( { sgf = '(;SZ[9];B[ee];W[cc];B[gg])' } )
local id1 = html:match( 'id="mw%-customcollapsible%-(g%x+)%-' )
check( 'generated id', id1 ~= nil and #id1 == 5, tostring( id1 ) )
local id2 = build( { sgf = '(;SZ[9];B[ee];W[cc];B[gg])', move = '1' } ):match( 'id="mw%-customcollapsible%-(g%x+)%-' )
check( 'different calls, different ids', id1 ~= id2 )
html = build( { sgf = '(;SZ[9];B[ee];W[cc]C[a comment];B[gg])' } )
eq( 'comment boxes in every caption when the record has comments', countOf( html, 'class="gbv-comment"' ), 4 )
has( 'the comment', html, '<div class="gbv-comment">a comment</div>' )
html = build( { sgf = '(;SZ[9];B[ee];W[cc];B[gg])' } )
hasNot( 'no comment boxes without comments', html, 'gbv-comment' )
html = build( { sgf = '(;SZ[9];B[ee];W[cc]C[x];B[gg])', comments = 'no' } )
hasNot( 'comments=no', html, 'gbv-comment' )
html = build( { sgf = '(;SZ[9]AB[cc][dd]PL[W];W[ee])' } )
has( 'to play', html, '<span>White to play</span>' )
html = build( { sgf = '(;SZ[9];B[ee];W[cc])', align = 'right', width = '20em', caption = "A ''caption''" } )
has( 'align', html, 'class="gbv gbv-right" style="width:20em;container-type:inline-size;--t:calc(2*round(down,(' )
has( 'width in px is a most: the board of whole odd tiles plus 2 px', build( { sgf = '(;SZ[9];B[ee])', width = '420' } ), 'style="width:417px;' )
for _, c in ipairs( { { 191, 191 }, { 200, 191 }, { 224, 191 }, { 225, 225 }, { 258, 225 }, { 259, 259 }, { 157, 157 }, { 189, 157 } } ) do
	has( 'a 17 x 17 board in ' .. c[ 1 ] .. 'px is ' .. c[ 2 ] .. 'px wide', build( { sgf = '(;SZ[17];B[ee])', width = c[ 1 ] .. 'px' } ), 'style="width:' .. c[ 2 ] .. 'px;' )
end
do
	local hh = build( { sgf = '(;SZ[9];B[ee];W[cc];B[];W[gg])', history = 'yes' } )
	has( 'treesize sets --hs on the viewer', build( { sgf = '(;SZ[9];B[ee])', history = 'yes', treesize = '1.5' } ), ';--hs:1.5">' )
	check( 'treesize: a bad value is refused', not p._build( { sgf = '(;SZ[9];B[ee])', history = 'yes', treesize = 'x' } ) )
	check( 'treesize: nan (which tonumber reads) is refused', not p._build( { sgf = '(;SZ[9];B[ee])', history = 'yes', treesize = 'nan' } ) )
	check( 'toolbar=no leaves the second row out (and the # button)', not build( { sgf = '(;SZ[9];B[ee])', toolbar = 'no' } ):find( 'gbv-tools', 1, true ) and not build( { sgf = '(;SZ[9];B[ee])', toolbar = 'no' } ):find( 'gbv-numbtn', 1, true ) )
	has( 'history: a node for the start and one for each move', hh, '<div class="gbv-hist" role="group" aria-label="Moves"><span class="gbv-hn gbv-hroot gbv-hcur" data-s="0" role="button" tabindex="0">start</span><span class="gbv-hn gbv-hd" data-s="1" role="button" tabindex="0">1. E5</span><span class="gbv-hn gbv-hl" data-s="2" role="button" tabindex="0">2. C7</span><span class="gbv-hn gbv-hd" data-s="3" role="button" tabindex="0">3. pass</span><span class="gbv-hn gbv-hl" data-s="4" role="button" tabindex="0">4. G3</span></div>' )
	check( 'no history by default', not build( { sgf = '(;SZ[9];B[ee];W[cc])' } ):find( 'gbv-hist', 1, true ) )
	check( 'no history without the buttons', not build( { sgf = '(;SZ[9];B[ee];W[cc])', history = 'yes', controls = 'no' } ):find( 'gbv-hist', 1, true ) )
end
has( 'frame=yes: the class of the framed viewer', build( { sgf = '(;SZ[9];B[ee])', frame = 'yes' } ), 'class="gbv gbv-boxed"' )
do
	local w = build( { sgf = '(;SZ[9];B[ee])', width = '300px' } ):match( 'style="width:(%d+)px;' )
	local wf = build( { sgf = '(;SZ[9];B[ee])', width = '300px', frame = 'yes' } ):match( 'style="width:(%d+)px;' )
	eq( 'frame: the 8 px of border and padding are part of the width', tonumber( wf ), tonumber( w ) + 8 )
end
local dl = build( { sgf = '(;SZ[9];B[ee]C[a "b" {{d}} | e_f~g\nh];W[ff])', download = 'yes' } )
has( 'download: the record in data-record, written with character references', dl, 'data-record="(;SZ&#91;9&#93;;B&#91;ee&#93;C&#91;a &#34;b&#34; &#123;&#123;d&#125;&#125; &#124; e&#95;f&#126;g&#10;h&#93;' )
has( 'frame with align', build( { sgf = '(;SZ[9];B[ee])', frame = 'yes', align = 'right' } ), 'class="gbv gbv-right gbv-boxed"' )
check( 'no frame by default', not build( { sgf = '(;SZ[9];B[ee])' } ):find( 'gbv-boxed', 1, true ) )
has( 'size is the same parameter', build( { sgf = '(;SZ[9];B[ee])', size = '30em' } ), 'style="width:30em;' )
has( 'caption is wikitext', html, "<div class=\"gbv-caption\">A ''caption''</div>" )

-- size, for the record (the post-expand include limit is 2,097,152 bytes)
local full = build( { sgf = KISEI } )
local jumps = build( { sgf = KISEI, jump = '10' } )
print( string.format( '  size: Kisei 1983 (268 moves) %d bytes, %d per move; with jump=10 %d', #full,
	math.floor( #full / 268 ), #jumps ) )
check( 'Kisei 1983 stays under 10% of the 2 MB post-expand limit', #full < 209715, #full )
