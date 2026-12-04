-- The demo of the xiangqi viewer, for tools/build.lua.
local function iccs( name )
	local f = assert( io.open( 'src/xiangqi/data/' .. name .. '.txt', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'xiangqi',
	title = 'Xiangqi games',
	module = 'src/xiangqi/lua/Module_XiangqiViewer.lua',
	prefix = 'bv',
	template = 'Xiangqi viewer',
	record = 'iccs',
	cut = function( v ) return v:sub( 1, 60 ):match( '^(.*%s)' ) .. '…' end,
	body = 'src/xiangqi/demo/body.html',
	css = 'src/xiangqi/css/xiangqi.css',
	wikitext = { template = 'src/xiangqi/demo/article.template.wikitext', out = 'src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/xiangqi/css/xiangqi.css' },

	boards = {
		central = { 'iccs', 'title', 'align', 'history', {
			history = 'yes',
			iccs = iccs( 'central_cannon' ),
			title = 'A central cannon opening',
			align = 'right',
		} },
		position = { 'fen', 'controls', 'coords', 'width', 'title', 'red', 'black', 'caption', {
			fen = '3k5/9/3a5/9/9/9/9/2R6/4A4/3K5 w',
			controls = 'no',
			coords = 'yes',
			width = '27em',
			title = 'Red to move',
			red = 'Red',
			black = 'Black',
			caption = 'An endgame position given as a FEN.',
		} },
		flipped = { 'iccs', 'flip', 'width', 'caption', 'history', {
			history = 'yes',
			iccs = 'h2e2 h9g7',
			flip = 'yes',
			width = '24em',
			caption = 'After 1. h2e2 h9g7, from Black\'s side.',
		} },
	},
}
