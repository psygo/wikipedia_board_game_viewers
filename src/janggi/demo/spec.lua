-- The demo of the janggi viewer, for tools/build.lua.
local function moves( name )
	local f = assert( io.open( 'src/janggi/data/' .. name .. '.txt', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'janggi',
	title = 'Janggi games',
	module = 'src/janggi/lua/Module_JanggiViewer.lua',
	prefix = 'bv',
	template = 'Janggi viewer',
	record = 'moves',
	cut = function( v ) return v:sub( 1, 60 ):match( '^(.*%s)' ) .. '…' end,
	body = 'src/janggi/demo/body.html',
	css = 'src/janggi/css/janggi.css',
	wikitext = { template = 'src/janggi/demo/article.template.wikitext', out = 'src/janggi/wiki/Janggi_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/janggi/css/janggi.css' },

	boards = {
		opening = { 'moves', 'title', 'align', 'history', {
			history = 'yes',
			moves = moves( 'opening_game' ),
			title = 'An opening, with a pass',
			align = 'right',
		} },
		position = { 'fen', 'controls', 'coords', 'width', 'title', 'cho', 'han', 'caption', {
			fen = '3a1k3/9/9/9/9/9/9/2R6/4A4/3K5 w',
			controls = 'no',
			coords = 'yes',
			width = '27em',
			title = 'Cho to move',
			cho = 'Cho',
			han = 'Han',
			caption = 'A position given as a FEN: the lines of the palaces are paths too.',
		} },
		flipped = { 'moves', 'flip', 'width', 'caption', 'history', {
			history = 'yes',
			moves = 'e3e4 e6e5',
			flip = 'yes',
			width = '24em',
			caption = 'After 1. e3e4 e6e5, from Han\'s side.',
		} },
	},
}
