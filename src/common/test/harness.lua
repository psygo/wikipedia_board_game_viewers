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

-- A stand-in for MediaWiki's jquery.makeCollapsible, for the viewers of src/: reads the collapsible
-- elements (id mw-customcollapsible-X, collapsed when the class says so) and the togglers (the classes
-- mw-customtoggle-X) of the HTML, and clicks. sim:click( button ) toggles every element the button lists.
-- sim:shown() is the number of the caption that is shown; sim:buttons( n ) the buttons of the bar of
-- caption n, by kind ('first', 'back', 'prev', 'next', 'fwd', 'last'), as the list of what they toggle;
-- sim:spans( class ) the spans whose class starts with it: { class, id, style, text, visible }.
function h.sim( html )
	local sim = { shown_ = nil, ids = {}, html = html }
	for tag in html:gmatch( '<[^>]*>' ) do
		local id = tag:match( 'id="(mw%-customcollapsible%-[%w%-]+)"' )
		if id then sim.ids[ id ] = not tag:match( 'class="[^"]*mw%-collapsed' ) end
	end
	function sim:click( toggles )
		for x in toggles:gmatch( 'mw%-customtoggle%-([%w%-]+)' ) do
			local id = 'mw-customcollapsible-' .. x
			assert( self.ids[ id ] ~= nil, 'a toggler for a missing element: ' .. x )
			self.ids[ id ] = not self.ids[ id ]
		end
	end
	function sim:shown()
		local found
		for id, visible in pairs( self.ids ) do
			local n = id:match( '%-n(%d+)$' )
			if n and visible then assert( not found, 'two captions shown' ); found = tonumber( n ) end
		end
		return found
	end
	function sim:buttons( n )
		local bar = html:match( 'id="mw%-customcollapsible%-[%w%-]+%-n' .. n .. '"><div class="[%w%-]*bar[^"]*">(.-)</div>' )
		local out = {}
		for kind, rest in ( bar or '' ):gmatch( '<span class="[%w]+%-btn [%w]+%-(%a+) ([^"]*)"' ) do out[ kind ] = rest end
		return out
	end
	function sim:spans( prefix )
		local out = {}
		for class, rest, text in html:gmatch( '<span class="(' .. prefix .. '[^"]*)"([^>]*)>(.-)</span>' ) do
			local id = rest:match( 'id="([^"]+)"' )
			out[ #out + 1 ] = { class = class, id = id, style = rest:match( 'style="([^"]*)"' ), text = text:gsub( '<[^>]*>', '' ),
				visible = id == nil or self.ids[ id ] == true }
		end
		return out
	end
	return sim
end

function h.read( path )
	local f = assert( io.open( path, 'rb' ) )
	local s = f:read( '*a' )
	f:close()
	return s
end

return h
