-- What tools/preview_demo.lua and tools/publish_wiki.lua share: files, a small JSON reader, and calls to a
-- wiki's API through curl (POST, a timeout, the values URL-encoded by curl). Loaded with
-- require 'tools.wikiapi' from the project root.
local M = {}

function M.read( path )
	local f = assert( io.open( path, 'rb' ) ); local s = f:read( '*a' ); f:close(); return s
end
function M.write( path, s )
	local f = assert( io.open( path, 'wb' ) ); f:write( s ); f:close()
end

-- a small JSON reader, enough for the API's answer
local function utf8( cp )
	local floor = math.floor
	if cp < 0x80 then return string.char( cp ) end
	if cp < 0x800 then return string.char( 0xC0 + floor( cp / 64 ), 0x80 + cp % 64 ) end
	if cp < 0x10000 then return string.char( 0xE0 + floor( cp / 4096 ), 0x80 + floor( cp / 64 ) % 64, 0x80 + cp % 64 ) end
	return string.char( 0xF0 + floor( cp / 262144 ), 0x80 + floor( cp / 4096 ) % 64, 0x80 + floor( cp / 64 ) % 64, 0x80 + cp % 64 )
end
local ESC = { b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }
function M.decodeJSON( s )
	local pos = 1
	local function ws() pos = s:find( '[^ \t\r\n]', pos ) or #s + 1 end
	local function str()
		local out, i = {}, pos + 1
		while true do
			local j = assert( s:find( '["\\]', i ), 'unterminated string' )
			out[ #out + 1 ] = s:sub( i, j - 1 )
			if s:sub( j, j ) == '"' then pos = j + 1; return table.concat( out ) end
			local c = s:sub( j + 1, j + 1 )
			if c == 'u' then
				local cp = tonumber( s:sub( j + 2, j + 5 ), 16 ); i = j + 6
				if cp >= 0xD800 and cp < 0xDC00 and s:sub( i, i + 1 ) == '\\u' then
					cp = 0x10000 + ( cp - 0xD800 ) * 0x400 + ( tonumber( s:sub( i + 2, i + 5 ), 16 ) - 0xDC00 ); i = i + 6
				end
				out[ #out + 1 ] = utf8( cp )
			else
				out[ #out + 1 ] = ESC[ c ] or c; i = j + 2
			end
		end
	end
	local value
	function value()
		ws()
		local c = s:sub( pos, pos )
		if c == '"' then return str() end
		if c == '{' or c == '[' then
			local t, close = {}, c == '{' and '}' or ']'
			pos = pos + 1; ws()
			if s:sub( pos, pos ) == close then pos = pos + 1; return t end
			repeat
				if close == '}' then
					ws(); local k = str(); ws(); pos = pos + 1 -- the colon
					t[ k ] = value()
				else
					t[ #t + 1 ] = value()
				end
				ws(); c = s:sub( pos, pos ); pos = pos + 1
			until c == close
			return t
		end
		local lit = assert( s:match( '^[%w%.%+%-]+', pos ), 'bad JSON at ' .. pos )
		pos = pos + #lit
		if lit == 'true' then return true elseif lit == 'false' then return false elseif lit == 'null' then return nil end
		return tonumber( lit )
	end
	return value()
end

local function quote( s )
	assert( not s:find( "'", 1, true ), 'a quote in a shell argument: ' .. s )
	return "'" .. s .. "'"
end

-- POSTs to the API and returns the decoded answer, or nil and the raw text.
-- params: 'name=value' (curl URL-encodes the value) or 'name@path' (the file's whole content).
-- opts.out: where curl writes the answer; opts.agent: the User-Agent; opts.cookies: a cookie jar to read
-- and write; opts.stdin: written to curl's standard input, for a 'name@-' parameter (so a password is in
-- no command line); opts.timeout: seconds, default 120.
function M.post( api, params, opts )
	assert( api:match( '^https://[%w%.%-]+/w/api%.php$' ), 'not a wiki API url: ' .. api )
	local cmd = { 'curl -sS -m', tostring( opts.timeout or 120 ), '-A', quote( opts.agent ), '-o', quote( opts.out ) }
	if opts.cookies then
		cmd[ #cmd + 1 ] = '-b ' .. quote( opts.cookies ) .. ' -c ' .. quote( opts.cookies )
	end
	for _, p in ipairs( params ) do
		cmd[ #cmd + 1 ] = '--data-urlencode ' .. quote( p )
	end
	cmd[ #cmd + 1 ] = quote( api )
	cmd = table.concat( cmd, ' ' )
	os.remove( opts.out )
	if opts.stdin then
		local pipe = assert( io.popen( cmd, 'w' ) )
		pipe:write( opts.stdin )
		pipe:close()
	else
		os.execute( cmd )
	end
	local f = io.open( opts.out, 'rb' )
	if not f then return nil, 'no answer (curl failed)' end
	local text = f:read( '*a' ); f:close()
	local ok, res = pcall( M.decodeJSON, text )
	if not ok or type( res ) ~= 'table' then return nil, text:sub( 1, 400 ) end
	return res, text
end

return M
