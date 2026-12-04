-- The demo of the Go viewer, for tools/build.lua: the module, the boards of the article and the files the
-- article needs. Returns the spec.
local function sgf( name )
	local f = assert( io.open( 'src/go/data/' .. name .. '.sgf', 'rb' ) ); local s = f:read( '*a' ); f:close()
	return ( s:gsub( '%s+$', '' ) )
end

return {
	name = 'go',
	module = 'src/go/lua/Module_GobanViewer.lua',
	preload = { [ 'Module:SGF' ] = 'src/go/lua/Module_SGF.lua' },
	prefix = 'gbv',
	template = 'Goban viewer', -- the wiki template that makes a board: the wikitext shown under each
	record = 'sgf', -- the parameter that holds the game record
	article = 'src/go/demo/article.template.html',
	-- the wiki page of the demo, made from this template (nil: none)
	wikitext = { template = 'src/go/demo/article.template.wikitext', out = 'src/go/wiki/Goban_viewer_demo.wikitext' },
	-- copied next to the article
	files = { 'src/go/css/goban.css', 'src/go/js/goban-keys.js' },

	-- name -> { parameters in display order, then the parameters }
	boards = {
		kisei = { 'sgf', 'align', 'width', 'history', {
			history = 'yes',
			sgf = sgf( 'kisei_1983_game7' ),
			width = '48em',
			align = 'right',
		} },
		tsumego = { 'sgf', 'region', 'width', 'caption', 'history', {
			history = 'yes',
			sgf = sgf( 'tsumego' ),
			region = 'K19:T9',
			width = '40em',
			caption = 'The problem: step through the solution with the arrows.',
		} },
		figure = { 'sgf', 'controls', 'numbers', 'move', 'align', 'width', 'caption', {
			sgf = sgf( 'honinbo_81_game4' ),
			controls = 'no',
			numbers = 'yes',
			move = '50',
			align = 'center',
			width = '48em',
			caption = 'Moves 1–50.',
		} },
		marks = { 'sgf', 'controls', 'region', 'coords', 'width', 'caption', {
			sgf = sgf( 'kim_eunji_vs_lee_jihyeon' ),
			controls = 'no',
			region = 'A10:K1',
			coords = 'yes',
			width = '32em',
			caption = 'The lower left corner after move 31, where the record marks two points, A and 1.',
		} },
		large = { 'sgf', 'width', 'sound', 'history', {
			history = 'yes',
			sgf = sgf( 'example_19x19' ),
			sound = 'yes',
			width = '48em',
		} },
	},
}
