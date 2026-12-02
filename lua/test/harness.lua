-- A tiny test harness shared by the test files. Started from the checks in wikipedia_barchart.
local h = { failures = 0, count = 0 }

function h.check( name, ok, detail )
	h.count = h.count + 1
	if not ok then
		h.failures = h.failures + 1
		print( 'FAIL ' .. name .. ( detail and ( '\n  ' .. detail ) or '' ) )
	end
end

function h.eq( name, got, want )
	h.check( name, got == want, 'got:  ' .. tostring( got ) .. '\n  want: ' .. tostring( want ) )
end

function h.has( name, s, needle )
	h.check( name, type( s ) == 'string' and s:find( needle, 1, true ) ~= nil,
		'missing ' .. needle .. ' in ' .. tostring( s ):sub( 1, 400 ) )
end

function h.hasNot( name, s, needle )
	h.check( name, type( s ) == 'string' and s:find( needle, 1, true ) == nil, 'unexpected ' .. needle )
end

function h.countOf( s, needle )
	local n = 0
	for _ in s:gmatch( ( needle:gsub( '%p', '%%%0' ) ) ) do n = n + 1 end
	return n
end

-- Every opened tag is closed, in order.
local VOID = { br = true, img = true }
function h.balanced( html )
	local stack = {}
	for slash, tag in html:gmatch( '<(/?)([%w]+)[^>]*>' ) do
		tag = tag:lower()
		if not VOID[ tag ] and tag ~= 'templatestyles' then
			if slash == '' then stack[ #stack + 1 ] = tag
			else
				if stack[ #stack ] ~= tag then return false, 'closing ' .. tag .. ' while ' .. tostring( stack[ #stack ] ) .. ' is open' end
				stack[ #stack ] = nil
			end
		end
	end
	return #stack == 0, 'unclosed: ' .. table.concat( stack, ',' )
end

function h.read( path )
	local f = assert( io.open( path, 'rb' ) )
	local s = f:read( '*a' )
	f:close()
	return s
end

return h
