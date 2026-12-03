-- Run: luajit src/go/test/test.lua   (from the project root), or every game's: luajit tools/test.lua
package.path = 'src/common/test/?.lua;src/go/test/?.lua;' .. package.path
require( 'mw_mock' )
-- require( 'Module:SGF' ) loads the file from src/go/lua/
package.preload[ 'Module:SGF' ] = function() return assert( loadfile( 'src/go/lua/Module_SGF.lua' ) )() end
local h = require( 'harness' )

for _, suite in ipairs( { 'test_sgf', 'test_viewer' } ) do
	local before = h.count
	dofile( 'src/go/test/' .. suite .. '.lua' )
	print( suite .. ': ' .. ( h.count - before ) .. ' checks' )
end

print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
