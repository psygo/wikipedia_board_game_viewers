-- The demo of the checkers viewer, for tools/build.lua.
local function pdn( name )
	local f = assert( io.open( 'src/checkers/data/' .. name .. '.pdn', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'checkers',
	title = 'Checkers games',
	module = 'src/checkers/lua/Module_CheckersViewer.lua',
	prefix = 'bv',
	template = 'Checkers viewer',
	record = 'pdn',
	cut = function( v ) return v:match( '^(.-%]%s*)%d' ):gsub( '%s+$', '' ) .. '\n1. 10-15 22-17 2. 12-16 …' end,
	body = 'src/checkers/demo/body.html',
	css = 'src/checkers/css/checkers.css',
	wikitext = { template = 'src/checkers/demo/article.template.wikitext', out = 'src/checkers/wiki/Checkers_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/checkers/css/checkers.css' },

	boards = {
		example = { 'pdn', 'align', 'history', {
			history = 'yes',
			pdn = pdn( 'example_game' ),
			align = 'right',
		} },
		problem = { 'fen', 'moves', 'coords', 'width', 'title', 'caption', 'history', {
			history = 'yes',
			fen = 'B:W14,22,29,30:B10,12',
			moves = '10x17x26',
			coords = 'yes',
			width = '24em',
			title = 'Black to move: a double jump',
			caption = 'The jump from 10 takes the pieces on 14 and 22.',
		} },
		diagram = { 'fen', 'controls', 'flip', 'width', 'caption', {
			fen = 'W:WK6,K9,18,27,30:B1,K13,19,K22,25',
			controls = 'no',
			flip = 'yes',
			width = '24em',
			caption = 'White to move, from White\'s side.',
		} },
	},
}
