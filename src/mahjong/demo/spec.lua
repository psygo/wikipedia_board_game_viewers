-- The demo of the mahjong viewer, for tools/build.lua.
local function log( name )
	local f = assert( io.open( 'src/mahjong/data/' .. name .. '.json', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'mahjong',
	title = 'Mahjong rounds',
	module = 'src/mahjong/lua/Module_MahjongViewer.lua',
	prefix = 'bv',
	template = 'Mahjong viewer',
	record = 'log',
	cut = function( v ) return v:sub( 1, 140 ):match( '^(.*,)' ) .. ' …' end,
	body = 'src/mahjong/demo/body.html',
	css = 'src/mahjong/css/mahjong.css',
	wikitext = { template = 'src/mahjong/demo/article.template.wikitext', out = 'src/mahjong/wiki/Mahjong_viewer_demo.wikitext' },
	files = { 'src/common/css/board-common.css', 'src/mahjong/css/mahjong.css', 'src/mahjong/js/mahjong-play.js' },
	scripts = { 'src/mahjong/js/mahjong-play.js' },

	boards = {
		example = { 'log', 'align', 'history', {
			history = 'yes',
			log = log( 'example_round' ),
			align = 'right',
		} },
		riichi = { 'log', 'move', 'controls', 'info', 'width', 'caption', {
			log = log( 'example_round' ),
			move = '58',
			controls = 'no',
			info = 'no',
			width = '24em',
			caption = 'The same round at step 58: West declares riichi, the 2s laid on its side.',
		} },
	},
}
