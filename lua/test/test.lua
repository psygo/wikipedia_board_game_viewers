-- Run: luajit lua/test/test.lua   (from the project root)
package.path = 'lua/test/?.lua;' .. package.path
require( 'mw_mock' )
local h = require( 'harness' )

for _, suite in ipairs( { 'test_sgf', 'test_viewer' } ) do
	local before = h.count
	dofile( 'lua/test/' .. suite .. '.lua' )
	print( suite .. ': ' .. ( h.count - before ) .. ' checks' )
end

print( ( h.failures == 0 and 'ok: ' or 'FAILED: ' ) .. ( h.count - h.failures ) .. '/' .. h.count .. ' checks passed' )
os.exit( h.failures == 0 and 0 or 1 )
