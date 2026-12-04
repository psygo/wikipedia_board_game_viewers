-- The demo of the chess viewer, for tools/build.lua.
local function pgn( name )
	local f = assert( io.open( 'src/chess/data/' .. name .. '.pgn', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'chess',
	title = 'Chess games',
	module = 'src/chess/lua/Module_ChessViewer.lua',
	prefix = 'bv',
	template = 'Chess game viewer',
	record = 'pgn',
	cut = function( v ) return v:match( '^(.-%]%s*)%d' ):gsub( '%s+$', '' ) .. '\n1. e4 e5 2. Nf3 …' end,
	body = 'src/chess/demo/body.html',
	css = 'src/chess/css/chess.css',
	wikitext = { template = 'src/chess/demo/article.template.wikitext', out = 'src/chess/wiki/Chess_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/chess/css/chess.css' },

	boards = {
		opera = { 'pgn', 'align', 'sound', 'history', {
			history = 'yes',
			pgn = pgn( 'opera_game' ),
			align = 'right',
			sound = 'yes',
		} },
		diagram = { 'pgn', 'controls', 'move', 'coords', 'width', 'caption', {
			pgn = pgn( 'opera_game' ),
			controls = 'no',
			move = 'end',
			coords = 'yes',
			width = '24em',
			caption = 'The end of the Opera Game: 17. Rd8#.',
		} },
		problem = { 'fen', 'moves', 'flip', 'coords', 'width', 'title', 'caption', 'history', {
			history = 'yes',
			fen = '6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1',
			moves = '1. Nf7#',
			flip = 'yes',
			coords = 'yes',
			width = '24em',
			title = 'White to play and mate in one',
			caption = 'A smothered mate.',
		} },
		immortal = { 'pgn', 'width', 'history', {
			history = 'yes',
			pgn = pgn( 'immortal_game' ),
			width = '30em',
		} },
	},
}
