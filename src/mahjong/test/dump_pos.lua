-- Prints the data-pos of every step of the example round, one a line, for src/mahjong/test/test_play.js.
-- Run from the project root: luajit src/mahjong/test/dump_pos.lua
package.path = 'src/common/test/?.lua;' .. package.path
require( 'mw_mock' )
package.preload[ 'Module:BoardCommon' ] = function() return assert( loadfile( 'src/common/lua/Module_BoardCommon.lua' ) )() end
local p = assert( loadfile( 'src/mahjong/lua/Module_MahjongViewer.lua' ) )()
local f = assert( io.open( 'src/mahjong/data/example_round.json', 'rb' ) )
local log = f:read( '*a' )
f:close()
local html = assert( p._build( { log = log } ) )
for d in html:gmatch( 'data%-pos="([^"]*)"' ) do print( ( d:gsub( '&#91;', '[' ):gsub( '&#93;', ']' ):gsub( '&#34;', '"' ) ) ) end
