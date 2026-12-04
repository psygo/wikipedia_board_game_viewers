-- The demo of the backgammon viewer, for tools/build.lua.
local function turns( name )
	local f = assert( io.open( 'src/backgammon/data/' .. name .. '.txt', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'backgammon',
	title = 'Backgammon games',
	module = 'src/backgammon/lua/Module_BackgammonViewer.lua',
	prefix = 'bv',
	template = 'Backgammon viewer',
	record = 'moves',
	cut = function( v ) return v:sub( 1, 60 ):match( '^(.*%s)' ) .. '…' end,
	body = 'src/backgammon/demo/body.html',
	css = 'src/backgammon/css/backgammon.css',
	wikitext = { template = 'src/backgammon/demo/article.template.wikitext', out = 'src/backgammon/wiki/Backgammon_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/backgammon/css/backgammon.css' },

	boards = {
		opening = { 'moves', 'title', 'align', 'history', {
			history = 'yes',
			moves = turns( 'opening_game' ),
			title = 'An opening, with a hit and a double',
			align = 'right',
		} },
		position = { 'position', 'controls', 'coords', 'width', 'title', 'white', 'black', 'caption', {
			position = 'W 6:4 5:3 4:2 3:2 bar:1 off:3 / B 6:3 5:2 4:2 24:1 off:7',
			controls = 'no',
			coords = 'yes',
			width = '47em',
			title = 'White to roll',
			white = 'White',
			black = 'Black',
			caption = 'A position: each side\'s checkers in its own numbers, with the bar and the checkers borne off.',
		} },
		flipped = { 'moves', 'flip', 'width', 'caption', 'history', {
			history = 'yes',
			moves = '31: 8/5 6/5',
			flip = 'yes',
			width = '43em',
			caption = 'After 1) 31: 8/5 6/5, from Black\'s side.',
		} },
	},
}
