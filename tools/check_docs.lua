-- Checks that every file of src/, tools/ and .github/ (the ones git knows, committed or not, and not ignored)
-- is named in docs/index.md, so that the documentation index does not go stale: luajit tools/check_docs.lua
local f = assert( io.open( 'docs/index.md', 'rb' ) ); local index = f:read( '*a' ); f:close()
local p = assert( io.popen( 'git ls-files -o -c --exclude-standard src tools .github' ) )
local missing = {}
for path in p:read( '*a' ):gmatch( '[^\n]+' ) do
	if not index:find( path, 1, true ) then missing[ #missing + 1 ] = path end
end
p:close()
if #missing > 0 then
	print( 'FAILED: not listed in docs/index.md: ' .. table.concat( missing, ', ' ) )
	os.exit( 1 )
end
print( 'ok: every file is listed in docs/index.md' )
