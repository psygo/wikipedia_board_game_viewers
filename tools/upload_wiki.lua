-- Uploads a file to en.wikipedia (a new file, or a new version of one with --replace), with the bot password of
-- tools/publish_wiki.lua (the same login; its grant must include "Upload new files", and "Upload, replace, and move
-- files" for --replace).
--   luajit tools/upload_wiki.lua FILE 'File:Name.png' DESCRIPTION_FILE 'edit comment' [--replace]
-- DESCRIPTION_FILE is the wikitext of the file's page (summary, licence).
local wiki = require 'tools.wikiapi'
local API = 'https://en.wikipedia.org/w/api.php'
local DIR = 'sandbox/publish'
local AGENT = 'wikipedia_board_game_viewers-publish/1.0'
local SERVICE = 'wikipedia_goban'
local path, name, descfile, comment, flag = arg[ 1 ], arg[ 2 ], arg[ 3 ], arg[ 4 ], arg[ 5 ]
if not ( path and name and descfile and comment ) or ( flag and flag ~= '--replace' ) or not name:match( '^File:[^\'"]+$' ) then
	print( "usage: luajit tools/upload_wiki.lua FILE 'File:Name.png' DESCRIPTION_FILE 'comment' [--replace]" )
	os.exit( 2 )
end
local function shell( cmd ) local p = assert( io.popen( cmd ) ); local o = p:read( '*a' ); p:close(); return o end
local function keychain( f ) return shell( 'security find-generic-password -s ' .. SERVICE .. f .. ' 2>/dev/null' ) end
local login = os.getenv( 'WIKI_BOT_USER' ) or keychain( '' ):match( '"acct"<blob>="([^"]+)"' )
local password = os.getenv( 'WIKI_BOT_PASSWORD' ) or ( keychain( ' -w' ):gsub( '%s+$', '' ) )
assert( login and password ~= '', 'set up the login first (see tools/publish_wiki.lua)' )
assert( not login:find( "'", 1, true ), 'a quote in the login name' )
-- the two file names go between quotes on curl's command line
assert( not ( path .. descfile ):find( "'", 1, true ), 'a quote in a file name' )
local who = login:match( '^(.-)@' ) or login
os.execute( 'mkdir -p ' .. DIR )
local jar, answer = DIR .. '/cookies.txt', DIR .. '/answer.json'
os.execute( "umask 077; : > '" .. jar .. "'" )
local function call( params, stdin )
	local r = wiki.post( API, params, { out = answer, agent = AGENT, cookies = jar, stdin = stdin, timeout = 60 } )
	if not r then error( 'no answer from the wiki', 0 ) end
	if r.error then error( r.error.code .. ': ' .. tostring( r.error.info ), 0 ) end
	return r
end
local function token( kind )
	return call( { 'action=query', 'format=json', 'formatversion=2', 'meta=tokens', 'type=' .. kind } ).query.tokens[ kind .. 'token' ]
end
local csrf
local ok, err = pcall( function()
	local r = call( { 'action=login', 'format=json', 'formatversion=2', 'lgname=' .. login, 'lgtoken=' .. token( 'login' ), 'lgpassword@-' }, password )
	if r.login.result ~= 'Success' then error( 'login: ' .. tostring( r.login.reason or r.login.result ), 0 ) end
	csrf = token( 'csrf' )
	local cmd = { 'curl -sS -m 120 -A', "'" .. AGENT .. "'", '-o', "'" .. answer .. "'", '-b', "'" .. jar .. "'", '-c', "'" .. jar .. "'",
		'-F action=upload -F format=json -F formatversion=2', '--form-string', "'filename=" .. name:gsub( '^File:', '' ) .. "'",
		'--form-string', "'comment=" .. comment:gsub( "'", '' ) .. "'", '-F', "'text=<" .. descfile .. "'",
		'--form-string', "'assertuser=" .. who .. "'", '--form-string', "'token=" .. csrf:gsub( "'", '' ) .. "'",
		'-F', "'file=@" .. path .. "'" }
	if flag then cmd[ #cmd + 1 ] = '-F ignorewarnings=1' end
	cmd[ #cmd + 1 ] = "'" .. API .. "'"
	os.remove( answer ) -- if curl writes no answer, not the one of the call before (the token) instead
	os.execute( table.concat( cmd, ' ' ) )
	local f = io.open( answer, 'rb' )
	if not f then error( 'no answer from the wiki (curl failed)', 0 ) end
	local text = f:read( '*a' ); f:close()
	local res = wiki.decodeJSON( text )
	if res.error then error( res.error.code .. ': ' .. tostring( res.error.info ), 0 ) end
	if not res.upload or res.upload.result ~= 'Success' then error( 'upload: ' .. text:sub( 1, 500 ), 0 ) end
	print( 'uploaded: ' .. tostring( res.upload.imageinfo and res.upload.imageinfo.descriptionurl ) )
end )
if csrf then pcall( call, { 'action=logout', 'format=json', 'token=' .. csrf } ) end
os.remove( jar )
os.remove( answer )
if not ok then print( 'stopped: ' .. tostring( err ) ); os.exit( 1 ) end
