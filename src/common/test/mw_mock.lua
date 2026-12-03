-- Just enough of Scribunto's `mw` library to run the modules of src/ outside MediaWiki. A game's tests
-- set up its own require( 'Module:...' ) with package.preload.
-- Started from the mock in the sibling project wikipedia_barchart.
mw = {
	text = {
		encode = function( s )
			return ( s:gsub( '[&<>"\']', { ['&'] = '&amp;', ['<'] = '&lt;', ['>'] = '&gt;', ['"'] = '&quot;', ["'"] = '&#039;' } ) )
		end,
		decode = function( s )
			s = s:gsub( '&#(%d+);', function( n ) return string.char( tonumber( n ) ) end )
			return ( s:gsub( '&(%a+);', { lt = '<', gt = '>', quot = '"', amp = '&' } ) )
		end,
		-- <nowiki> content reaches a module as a strip marker; MediaWiki keeps the content HTML-escaped
		unstripNoWiki = function( s )
			return ( s:gsub( '\127\'"`UNIQ%-%-nowiki%-(%x+)%-QINU`"\'\127', function( k )
				return mw.text.encode( mw_mock_nowiki[ k ] or '' )
			end ) )
		end,
	},
	ustring = {
		len = function( s ) return select( 2, s:gsub( '[^\128-\191]', '' ) ) end,
	},
	hash = {
		-- not FNV, but as deterministic, which is all the module needs
		hashValue = function( _, s )
			local h = 5381
			for i = 1, #s do h = ( h * 33 + s:byte( i ) ) % 4294967296 end
			return string.format( '%08x', h )
		end,
	},
}

-- mw.text.nowiki, as in Scribunto's mw.text.lua
do
	local function charRef( c ) return '&#' .. c:byte() .. ';' end
	function mw.text.nowiki( s )
		s = s:gsub( '["&\'<=>%[%]{|}]', charRef )
		s = ( '\n' .. s ):gsub( '(\r?\n)([#*:; ])', function( nl, c ) return nl .. charRef( c ) end )
		s = s:gsub( '(\r?\n)%-%-%-%-', '%1&#45;---' ):sub( 2 )
		s = s:gsub( '__', '_&#95;' ):gsub( '://', '&#58;//' )
		s = s:gsub( 'ISBN(%s)', function( w ) return 'ISBN' .. charRef( w ) end )
		s = s:gsub( 'RFC(%s)', function( w ) return 'RFC' .. charRef( w ) end )
		s = s:gsub( 'PMID(%s)', function( w ) return 'PMID' .. charRef( w ) end )
		return s
	end
end

-- mw.text.jsonEncode, as Scribunto's for what the modules write: a table with keys 1..n is an array (an empty one too),
-- any other an object (keys sorted); strings, numbers and booleans.
do
	local function enc( v )
		local t = type( v )
		if t == 'string' then return '"' .. v:gsub( '[%c"\\]', function( c ) return string.format( '\\u%04x', c:byte() ) end ) .. '"' end
		if t == 'number' or t == 'boolean' then return tostring( v ) end
		local n, keys = 0, {}
		for k in pairs( v ) do n = n + 1; keys[ #keys + 1 ] = k end
		local out = {}
		if n == #v then
			for i = 1, n do out[ i ] = enc( v[ i ] ) end
			return '[' .. table.concat( out, ',' ) .. ']'
		end
		table.sort( keys, function( a, b ) return tostring( a ) < tostring( b ) end )
		for _, k in ipairs( keys ) do out[ #out + 1 ] = enc( tostring( k ) ) .. ':' .. enc( v[ k ] ) end
		return '{' .. table.concat( out, ',' ) .. '}'
	end
	function mw.text.jsonEncode( v ) return enc( v ) end
end

-- mw.text.jsonDecode, as Scribunto's for what the modules read: objects and arrays (1-based) become tables,
-- null becomes nil; an error on text that is not JSON.
do
	local function utf8( n )
		if n < 0x80 then return string.char( n ) end
		if n < 0x800 then return string.char( 0xC0 + math.floor( n / 64 ), 0x80 + n % 64 ) end
		return string.char( 0xE0 + math.floor( n / 4096 ), 0x80 + math.floor( n / 64 ) % 64, 0x80 + n % 64 )
	end
	local ESC = { [ '"' ] = '"', [ '\\' ] = '\\', [ '/' ] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }
	function mw.text.jsonDecode( s )
		local i = 1
		local value
		local function ws() i = s:find( '[^ \t\r\n]', i ) or #s + 1 end
		local function bad() error( 'Syntax error at ' .. i, 0 ) end
		local function str()
			local out = {}
			i = i + 1
			while true do
				local c = s:sub( i, i )
				if c == '' then bad() end
				if c == '"' then i = i + 1; return table.concat( out ) end
				if c == '\\' then
					local e = s:sub( i + 1, i + 1 )
					if e == 'u' then
						local hex = s:sub( i + 2, i + 5 )
						if not hex:match( '^%x%x%x%x$' ) then bad() end
						out[ #out + 1 ] = utf8( tonumber( hex, 16 ) ); i = i + 6
					elseif ESC[ e ] then out[ #out + 1 ] = ESC[ e ]; i = i + 2
					else bad() end
				else out[ #out + 1 ] = c; i = i + 1 end
			end
		end
		function value()
			ws()
			local c = s:sub( i, i )
			if c == '{' then
				local t = {}
				i = i + 1; ws()
				if s:sub( i, i ) == '}' then i = i + 1; return t end
				while true do
					ws(); if s:sub( i, i ) ~= '"' then bad() end
					local k = str(); ws()
					if s:sub( i, i ) ~= ':' then bad() end
					i = i + 1
					t[ k ] = value(); ws()
					c = s:sub( i, i ); i = i + 1
					if c == '}' then return t end
					if c ~= ',' then bad() end
				end
			elseif c == '[' then
				local t, n = {}, 0
				i = i + 1; ws()
				if s:sub( i, i ) == ']' then i = i + 1; return t end
				while true do
					n = n + 1
					t[ n ] = value(); ws()
					c = s:sub( i, i ); i = i + 1
					if c == ']' then return t end
					if c ~= ',' then bad() end
				end
			elseif c == '"' then return str()
			elseif s:sub( i, i + 3 ) == 'true' then i = i + 4; return true
			elseif s:sub( i, i + 4 ) == 'false' then i = i + 5; return false
			elseif s:sub( i, i + 3 ) == 'null' then i = i + 4; return nil
			else
				local n = s:match( '^-?%d+%.?%d*[eE]?[-+]?%d*', i )
				if not n or n == '' then bad() end
				i = i + #n
				return tonumber( n ) or bad()
			end
		end
		local v = value(); ws()
		if i <= #s then bad() end
		return v
	end
end

-- The content of <nowiki> strip markers: mw_mock_nowiki[ '00000001' ] = text.
mw_mock_nowiki = {}

-- Pages that mw.title.new( name ):getContent() can read: set mw_mock_pages[ name ] = text.
mw_mock_pages = {}
mw.title = {
	new = function( name )
		if not name or name == '' then return nil end
		return { getContent = function() return mw_mock_pages[ name ] end }
	end,
}

-- A frame as #invoke gives it: args of the invoke, and (when called from a template) the parent's args.
function mw.frame( args, parentArgs )
	local f = { args = args or {} }
	function f:extensionTag( name, _, a ) return '<' .. name .. ' src="' .. a.src .. '" />' end
	function f:getParent() return parentArgs and { args = parentArgs } or nil end
	return f
end


-- Module:BoardCommon, the code the viewers of src/ share
package.preload[ 'Module:BoardCommon' ] = function() return assert( loadfile( 'src/common/lua/Module_BoardCommon.lua' ) )() end
