-- Saves the wiki pages from their files in this repository, instead of copying and pasting them: the
-- modules and their docs, the stylesheet, the template, the demo page and, with --keys, the arrow keys
-- as a user script. Without --save it only compares: it needs no login and changes nothing.
--
-- Run from the project root:
--   luajit tools/publish_wiki.lua              compare each page with its file
--   luajit tools/publish_wiki.lua --save       log in, save the pages that differ, log out
-- and with either:
--   --keys    the optional scripts too (arrow keys, piece animation, resizing, play): User:NAME/*.js, and the lines in User:NAME/common.js that load them
--   --force   save a page even when someone else made its last edit (check that edit first)
--
-- The login is a bot password (Special:BotPasswords) with the grants "Edit existing pages" and "Create,
-- edit, and move pages", plus "Edit your user CSS/JSON/JavaScript" for --keys. Its login name
-- (NAME@BOTNAME) and password are kept in the macOS Keychain, which asks for the password:
--   security add-generic-password -s wikipedia_goban -a 'NAME@BOTNAME' -w
-- or in the variables WIKI_BOT_USER and WIKI_BOT_PASSWORD. The password goes to curl on its standard
-- input, never on a command line; the session's cookies stay in sandbox/publish/ (ignored by git) and
-- are deleted after the logout.
--
-- --save refuses when the files have changes not committed, or a commit not pushed: the edit summary
-- names the commit. It stops at the first page it cannot save (an edit conflict, a Lua error...). After
-- saving, it purges the other pages of the list: a page that was not edited keeps the copy the wiki
-- made with the old module and stylesheet until then.
local wiki = require 'tools.wikiapi'
local read, write = wiki.read, wiki.write

local API = 'https://en.wikipedia.org/w/api.php'
local WIKI = 'https://en.wikipedia.org'
local DIR = 'sandbox/publish' -- ignored by git
local AGENT = 'wikipedia_board_game_viewers-publish/1.0'
local SERVICE = 'wikipedia_goban' -- the Keychain item

-- in the order of saving; %s is the user name
local PAGES = {
	{ 'Module:SGF', 'src/go/lua/Module_SGF.lua' },
	{ 'Module:SGF/doc', 'src/go/wiki/Module_SGF__doc.wikitext' },
	{ 'Module:GobanViewer/styles.css', 'src/go/css/goban.css' },
	{ 'Module:GobanViewer', 'src/go/lua/Module_GobanViewer.lua' },
	{ 'Module:GobanViewer/doc', 'src/go/wiki/Module_GobanViewer__doc.wikitext' },
	{ 'Template:Goban viewer', 'src/go/wiki/Goban_viewer.wikitext' },
	{ 'User:%s/Goban viewer demo', 'src/go/wiki/Goban_viewer_demo.wikitext' },
	{ 'User:%s/Ko fight', 'src/go/wiki/Ko_fight.wikitext' },
	{ 'User:%s/Pinwheel Ko', 'src/go/wiki/Pinwheel_Ko.wikitext' },
	{ 'Module:BoardCommon/styles.css', 'src/common/css/board-common.css' },
	{ 'Module:BoardCommon', 'src/common/lua/Module_BoardCommon.lua' },
	{ 'Module:BoardCommon/doc', 'src/common/wiki/Module_BoardCommon__doc.wikitext' },
	{ 'User:%s/Board game viewers', 'src/common/wiki/Board_game_viewers.wikitext' },
	{ 'Module:ChessViewer/styles.css', 'src/chess/css/chess.css' },
	{ 'Module:ChessViewer', 'src/chess/lua/Module_ChessViewer.lua' },
	{ 'Module:ChessViewer/doc', 'src/chess/wiki/Module_ChessViewer__doc.wikitext' },
	{ 'Template:Chess game viewer', 'src/chess/wiki/Chess_game_viewer.wikitext' },
	{ 'User:%s/Chess game viewer demo', 'src/chess/wiki/Chess_viewer_demo.wikitext' },
	{ 'Module:ShogiViewer/styles.css', 'src/shogi/css/shogi.css' },
	{ 'Module:ShogiViewer', 'src/shogi/lua/Module_ShogiViewer.lua' },
	{ 'Module:ShogiViewer/doc', 'src/shogi/wiki/Module_ShogiViewer__doc.wikitext' },
	{ 'Template:Shogi viewer', 'src/shogi/wiki/Shogi_viewer.wikitext' },
	{ 'User:%s/Shogi viewer demo', 'src/shogi/wiki/Shogi_viewer_demo.wikitext' },
	{ 'Module:XiangqiViewer/styles.css', 'src/xiangqi/css/xiangqi.css' },
	{ 'Module:XiangqiViewer', 'src/xiangqi/lua/Module_XiangqiViewer.lua' },
	{ 'Module:XiangqiViewer/doc', 'src/xiangqi/wiki/Module_XiangqiViewer__doc.wikitext' },
	{ 'Template:Xiangqi viewer', 'src/xiangqi/wiki/Xiangqi_viewer.wikitext' },
	{ 'User:%s/Xiangqi viewer demo', 'src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext' },
	{ 'Module:CheckersViewer/styles.css', 'src/checkers/css/checkers.css' },
	{ 'Module:CheckersViewer', 'src/checkers/lua/Module_CheckersViewer.lua' },
	{ 'Module:CheckersViewer/doc', 'src/checkers/wiki/Module_CheckersViewer__doc.wikitext' },
	{ 'Template:Checkers viewer', 'src/checkers/wiki/Checkers_viewer.wikitext' },
	{ 'User:%s/Checkers viewer demo', 'src/checkers/wiki/Checkers_viewer_demo.wikitext' },
	{ 'Module:JanggiViewer/styles.css', 'src/janggi/css/janggi.css' },
	{ 'Module:JanggiViewer', 'src/janggi/lua/Module_JanggiViewer.lua' },
	{ 'Module:JanggiViewer/doc', 'src/janggi/wiki/Module_JanggiViewer__doc.wikitext' },
	{ 'Template:Janggi viewer', 'src/janggi/wiki/Janggi_viewer.wikitext' },
	{ 'User:%s/Janggi viewer demo', 'src/janggi/wiki/Janggi_viewer_demo.wikitext' },
	{ 'Module:BackgammonViewer/styles.css', 'src/backgammon/css/backgammon.css' },
	{ 'Module:BackgammonViewer', 'src/backgammon/lua/Module_BackgammonViewer.lua' },
	{ 'Module:BackgammonViewer/doc', 'src/backgammon/wiki/Module_BackgammonViewer__doc.wikitext' },
	{ 'Template:Backgammon viewer', 'src/backgammon/wiki/Backgammon_viewer.wikitext' },
	{ 'User:%s/Backgammon viewer demo', 'src/backgammon/wiki/Backgammon_viewer_demo.wikitext' },
	{ 'Module:MahjongViewer/styles.css', 'src/mahjong/css/mahjong.css' },
	{ 'Module:MahjongViewer', 'src/mahjong/lua/Module_MahjongViewer.lua' },
	{ 'Module:MahjongViewer/doc', 'src/mahjong/wiki/Module_MahjongViewer__doc.wikitext' },
	{ 'Template:Mahjong viewer', 'src/mahjong/wiki/Mahjong_viewer.wikitext' },
	{ 'User:%s/Mahjong viewer demo', 'src/mahjong/wiki/Mahjong_viewer_demo.wikitext' },
}
-- the optional scripts, as user scripts loaded from common.js: the arrow keys (and play) of the Go viewer and of the
-- others, the animation of the pieces of the others, resizing by the edges (all), and play (the others)
local KEYS = {
	{ 'User:%s/GobanViewer.js', 'src/go/js/goban-keys.js' },
	{ 'User:%s/BoardKeys.js', 'src/common/js/board-keys.js' },
	{ 'User:%s/BoardAnimate.js', 'src/common/js/board-animate.js' },
	{ 'User:%s/BoardResize.js', 'src/common/js/board-resize.js' },
	{ 'User:%s/BoardDrag.js', 'src/common/js/board-drag.js' },
	{ 'User:%s/MahjongPlay.js', 'src/mahjong/js/mahjong-play.js' },
}
local COMMON = 'User:%s/common.js'
local LOADER = "mw.loader.load( '/w/index.php?title=%s&action=raw&ctype=text/javascript' );"

local opts = {}
for _, a in ipairs( arg ) do
	local name = a:match( '^%-%-(%a+)$' )
	if name ~= 'save' and name ~= 'keys' and name ~= 'force' then
		print( 'usage: luajit tools/publish_wiki.lua [--save] [--keys] [--force]' )
		os.exit( 2 )
	end
	opts[ name ] = true
end

local function shell( cmd )
	local p = assert( io.popen( cmd ) ); local out = p:read( '*a' ); p:close(); return out
end
local function succeeds( cmd )
	local r = os.execute( cmd ); return r == 0 or r == true
end
local function rtrim( s ) return ( s:gsub( '%s+$', '' ) ) end

-- the login: name from the variable or the Keychain item's account; password only when saving
local function keychain( flag )
	return shell( 'security find-generic-password -s ' .. SERVICE .. flag .. ' 2>/dev/null' )
end
local login = os.getenv( 'WIKI_BOT_USER' ) or keychain( '' ):match( '"acct"<blob>="([^"]+)"' )
local who = login and ( login:match( '^(.-)@' ) or login )
if login then assert( not login:find( "'", 1, true ), 'a quote in the login name' ) end

-- the pages, with their state on the wiki
local list = {}
local function add( title, file )
	list[ #list + 1 ] = { title = title:format( who or '' ), file = file, text = read( file ) }
end
for _, p in ipairs( PAGES ) do
	if p[ 1 ]:find( '%s', 1, true ) and not who then
		list[ #list + 1 ] = { title = p[ 1 ]:format( 'NAME' ), skip = true }
	else
		add( p[ 1 ], p[ 2 ] )
	end
end
local common
if opts.keys then
	if not who then
		print( '--keys: set up the login first (see the top of this file)' )
		os.exit( 2 )
	end
	for _, k in ipairs( KEYS ) do add( k[ 1 ], k[ 2 ] ) end
	common = { title = COMMON:format( who ) }
end

os.execute( 'mkdir -p ' .. DIR .. '/live' )
local titles = {}
for _, p in ipairs( list ) do
	if not p.skip then titles[ #titles + 1 ] = p.title end
end
if common then titles[ #titles + 1 ] = common.title end
-- the API takes at most 50 titles a query (and a purge): the pages go in batches
local BATCH = 50
local function batches( all )
	local out = {}
	for i = 1, #all, BATCH do
		local b = {}
		for j = i, math.min( i + BATCH - 1, #all ) do b[ #b + 1 ] = all[ j ] end
		out[ #out + 1 ] = b
	end
	return out
end
local now
local live = {}
for _, batch in ipairs( batches( titles ) ) do
	local res, raw = wiki.post( API, {
		'action=query', 'format=json', 'formatversion=2', 'prop=revisions', 'rvslots=main', 'curtimestamp=1',
		'rvprop=content|timestamp|user', 'titles=' .. table.concat( batch, '|' ),
	}, { out = DIR .. '/query.json', agent = AGENT, timeout = 60 } )
	if not res or not res.query then
		print( 'no answer from the wiki: ' .. tostring( raw ) )
		os.exit( 1 )
	end
	now = now or res.curtimestamp
	for _, page in ipairs( res.query.pages ) do
		local rev = page.revisions and page.revisions[ 1 ]
		live[ page.title ] = rev and { text = rev.slots.main.content, timestamp = rev.timestamp, user = rev.user } or false
	end
end

local todo, theirs = {}, 0
for _, p in ipairs( list ) do
	local l = live[ p.title ]
	if p.skip then
		print( string.format( '%-34s set up the login first (see the top of this file)', p.title ) )
	else
		assert( l ~= nil, 'the wiki did not answer for ' .. p.title )
		local state
		if not l then
			state = 'missing: to create'
			todo[ #todo + 1 ] = p
		elseif rtrim( l.text ) == rtrim( p.text ) then
			state = 'same'
		else
			p.timestamp = l.timestamp
			local copy = DIR .. '/live/' .. p.title:gsub( '[^%w%.%-]', '_' )
			write( copy, l.text .. '\n' ) -- MediaWiki drops the final newline
			local lines = tonumber( shell( "diff '" .. copy .. "' '" .. p.file .. "' | grep -c '^[<>]'" ) ) or 0
			state = string.format( 'differs: %d lines (diff %s %s)', lines, copy, p.file )
			if l.user ~= who then
				state = state .. string.format( '\n%34s last edit by %s, %s%s', '', l.user, l.timestamp, who and ': not you' or '' )
				theirs = theirs + 1
			end
			todo[ #todo + 1 ] = p
		end
		print( string.format( '%-34s %s', p.title, state ) )
	end
end
if common then
	local l = live[ common.title ]
	common.missing = {}
	for _, k in ipairs( KEYS ) do
		if not ( l and l.text:find( k[ 1 ]:format( who ), 1, true ) ) then
			common.missing[ #common.missing + 1 ] = LOADER:format( k[ 1 ]:format( who ) )
		end
	end
	common.needed = #common.missing > 0
	common.exists = l and true
	print( string.format( '%-34s %s', common.title, common.needed and ( #common.missing .. ' scripts not loaded: to add' ) or 'loads the scripts' ) )
end

local count = #todo + ( common and common.needed and 1 or 0 )
if count == 0 then
	print( 'nothing to save' )
	os.exit( 0 )
end
if not opts.save then
	print( string.format( '%d to save: luajit tools/publish_wiki.lua --save%s', count, opts.keys and ' --keys' or '' ) )
	os.exit( 0 )
end

-- saving
local password = os.getenv( 'WIKI_BOT_PASSWORD' ) or rtrim( keychain( ' -w' ) )
if not login or password == '' then
	print( 'not saved: no login (see the top of this file)' )
	os.exit( 1 )
end
local files = {}
for _, p in ipairs( list ) do
	if p.file then files[ #files + 1 ] = "'" .. p.file .. "'" end
end
if shell( 'git status --porcelain -- ' .. table.concat( files, ' ' ) ) ~= '' then
	print( 'not saved: commit the changes to these files first (the edit summary names the commit)' )
	os.exit( 1 )
end
if not succeeds( 'git merge-base --is-ancestor HEAD origin/main' ) then
	print( 'not saved: push the commit first (the edit summary names it)' )
	os.exit( 1 )
end
if theirs > 0 and not opts.force then
	print( 'not saved: someone else made the last edit of a page above; check it (the diff), then --force' )
	os.exit( 1 )
end
local summary = 'Update from github.com/psygo/wikipedia_board_game_viewers, commit ' .. rtrim( shell( 'git rev-parse --short HEAD' ) )

local jar = DIR .. '/cookies.txt'
local answer = DIR .. '/answer.json'
os.execute( "umask 077; rm -f '" .. jar .. "'; : > '" .. jar .. "'" )
local function call( params, stdin )
	local r = wiki.post( API, params, { out = answer, agent = AGENT, cookies = jar, stdin = stdin, timeout = 60 } )
	if not r then error( 'no answer from the wiki', 0 ) end
	if r.error then error( r.error.code .. ': ' .. tostring( r.error.info ), 0 ) end
	return r
end
local function token( kind )
	local t = call( { 'action=query', 'format=json', 'formatversion=2', 'meta=tokens', 'type=' .. kind } ).query.tokens[ kind .. 'token' ]
	assert( t and t:match( '^%x+%+\\$' ), 'unexpected ' .. kind .. ' token' )
	return t
end

local csrf
local ok, err = pcall( function()
	local r = call( { 'action=login', 'format=json', 'formatversion=2', 'lgname=' .. login, 'lgtoken=' .. token( 'login' ), 'lgpassword@-' }, password )
	if r.login.result ~= 'Success' then error( 'login: ' .. tostring( r.login.reason or r.login.result ), 0 ) end
	local user = r.login.lgusername
	if user ~= who then error( 'logged in as ' .. user .. ', not ' .. who, 0 ) end
	csrf = token( 'csrf' )
	for _, p in ipairs( todo ) do
		local params = { 'action=edit', 'format=json', 'formatversion=2', 'title=' .. p.title, 'text@' .. p.file,
			'summary=' .. summary, 'assertuser=' .. user, 'starttimestamp=' .. now, 'token=' .. csrf }
		if p.timestamp then
			params[ #params + 1 ] = 'basetimestamp=' .. p.timestamp
			params[ #params + 1 ] = 'nocreate=1'
		else
			params[ #params + 1 ] = 'createonly=1'
		end
		local e = call( params ).edit
		if e.result ~= 'Success' then error( p.title .. ': ' .. tostring( e.result ), 0 ) end
		p.saved = true
		print( string.format( '%-34s %s', p.title, e.nochange and 'saved, no change' or
			string.format( 'saved: %s/w/index.php?diff=%d', WIKI, e.newrevid ) ) )
	end
	if common and common.needed then
		write( DIR .. '/loader.js', ( common.exists and '\n' or '' ) .. table.concat( common.missing, '\n' ) .. '\n' )
		local e = call( { 'action=edit', 'format=json', 'formatversion=2', 'title=' .. common.title,
			'appendtext@' .. DIR .. '/loader.js', 'summary=Load the optional scripts of the board game viewers',
			'assertuser=' .. user, 'token=' .. csrf } ).edit
		print( string.format( '%-34s %s', common.title, 'line added: ' .. WIKI .. '/w/index.php?diff=' .. tostring( e.newrevid ) ) )
	end
end )
if csrf then pcall( call, { 'action=logout', 'format=json', 'token=' .. csrf } ) end
os.remove( jar )
os.remove( answer )

-- the pages not edited, so that they are drawn again with what was saved (a purge needs no login)
local saved, rest = false, {}
for _, p in ipairs( list ) do
	if p.saved then saved = true elseif not p.skip then rest[ #rest + 1 ] = p.title end
end
if saved and #rest > 0 then
	local n = 0
	for _, batch in ipairs( batches( rest ) ) do
		local r = wiki.post( API, { 'action=purge', 'format=json', 'formatversion=2', 'titles=' .. table.concat( batch, '|' ) },
			{ out = answer, agent = AGENT, timeout = 60 } )
		for _, page in ipairs( r and r.purge or {} ) do
			if page.purged then n = n + 1 end
		end
	end
	print( n == #rest and 'purged the others: ' .. table.concat( rest, ', ' )
		or string.format( 'purged %d of %d others: purge the rest by hand (?action=purge)', n, #rest ) )
	os.remove( answer )
end
if not ok then
	print( 'stopped: ' .. tostring( err ) )
	if tostring( err ):find( 'mycustomjsprotected', 1, true ) then
		print( 'the bot password needs the grant "Edit your user CSS/JSON/JavaScript" for --keys' )
	end
	os.exit( 1 )
end
