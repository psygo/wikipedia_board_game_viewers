-- The demo of the shogi viewer, for tools/build.lua.
local function usi( name )
	local f = assert( io.open( 'src/shogi/data/' .. name .. '.usi', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'shogi',
	title = 'Shogi games',
	module = 'src/shogi/lua/Module_ShogiViewer.lua',
	prefix = 'bv',
	template = 'Shogi viewer',
	record = 'usi',
	body = 'src/shogi/demo/body.html',
	css = 'src/shogi/css/shogi.css',
	wikitext = { template = 'src/shogi/demo/article.template.wikitext', out = 'src/shogi/wiki/Shogi_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/shogi/css/shogi.css' },

	boards = {
		exchange = { 'usi', 'title', 'black', 'white', 'hands', 'align', 'history', {
			history = 'yes',
			usi = usi( 'bishop_exchange' ),
			title = 'The bishop exchange',
			black = 'Black (sente)',
			white = 'White (gote)',
			hands = 'pieces',
			align = 'right',
		} },
		problem = { 'sfen', 'moves', 'width', 'title', 'caption', 'history', {
			history = 'yes',
			sfen = '4k4/9/4G4/9/9/9/9/9/4K4 b G 1',
			moves = 'G*5b',
			width = '36em',
			title = 'Black to play and mate in one',
			caption = 'The gold on 5c backs the one that is dropped.',
		} },
		diagram = { 'usi', 'controls', 'move', 'coords', 'width', 'caption', {
			usi = usi( 'bishop_exchange' ),
			controls = 'no',
			move = 'end',
			coords = 'yes',
			width = '40em',
			caption = 'The position after 22 moves.',
		} },
	},
}
