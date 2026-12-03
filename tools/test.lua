-- Runs the tests of every game (or the ones named): luajit tools/test.lua [game ...], and then
-- tools/check_docs.lua
-- Each game's tests are src/<game>/test/test.lua, run on their own from the project root.
local games = {}
for _, a in ipairs( arg ) do games[ #games + 1 ] = a end
if #games == 0 then
	local p = assert( io.popen( 'ls src' ) )
	for dir in p:read( '*a' ):gmatch( '%S+' ) do
		local f = io.open( 'src/' .. dir .. '/test/test.lua' )
		if f then f:close(); games[ #games + 1 ] = dir end
	end
	p:close()
end
local failed = {}
for _, game in ipairs( games ) do
	print( '== ' .. game )
	local r = os.execute( 'luajit src/' .. game .. '/test/test.lua' )
	if not ( r == 0 or r == true ) then failed[ #failed + 1 ] = game end
end
-- the rules of the script that lets the readers play (src/common/js/board-drag.js), when node is there
if os.execute( 'command -v node > /dev/null 2>&1' ) == 0 or os.execute( 'command -v node > /dev/null 2>&1' ) == true then
	print( '== play (node)' )
	local rn = os.execute( 'node tools/test_play.js' )
	if not ( rn == 0 or rn == true ) then failed[ #failed + 1 ] = 'play' end
	local rm = os.execute( 'node src/mahjong/test/test_play.js' )
	if not ( rm == 0 or rm == true ) then failed[ #failed + 1 ] = 'mahjong play' end
end
print( '== docs' )
local r = os.execute( 'luajit tools/check_docs.lua' )
if not ( r == 0 or r == true ) then failed[ #failed + 1 ] = 'docs' end
if #failed > 0 then print( 'FAILED: ' .. table.concat( failed, ', ' ) ) end
os.exit( #failed == 0 and 0 or 1 )
