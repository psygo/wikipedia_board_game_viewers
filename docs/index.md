# Documentation index

Every file of the project, by game. The design notes are in [Docs.md](../Docs.md) (how the viewers work and why),
the overview, the wiki pages and the commands are in [README.md](../README.md), and the working rules of the
repository are in [CLAUDE.md](../CLAUDE.md). The demos are at [psygo.github.io/wikipedia_board_game_viewers](https://psygo.github.io/wikipedia_board_game_viewers/). The security and efficiency audits (every 20 commits) are in [docs/audits/](audits/), one file per audit.

Files described as generated are written by `luajit tools/build.lua` from the others: change their sources and
rebuild, never edit them. `luajit tools/check_docs.lua` checks that every file of `src/`, `tools/` and `.github/`
is listed on this page.

## The games

<table>
  <thead>
    <tr><th>Game</th><th>Record</th><th>Module</th><th>Demo</th><th>Files</th></tr>
  </thead>
  <tbody>
    <tr><td>Go</td><td>SGF</td><td><code>Module:GobanViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/go/article.html">demo</a></td><td><a href="#go">src/go/</a></td></tr>
    <tr><td>Chess</td><td>PGN and FEN</td><td><code>Module:ChessViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/chess/article.html">demo</a></td><td><a href="#chess">src/chess/</a></td></tr>
    <tr><td>Shogi</td><td>USI and SFEN</td><td><code>Module:ShogiViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/shogi/article.html">demo</a></td><td><a href="#shogi">src/shogi/</a></td></tr>
    <tr><td>Xiangqi</td><td>ICCS moves and FEN</td><td><code>Module:XiangqiViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/xiangqi/article.html">demo</a></td><td><a href="#xiangqi">src/xiangqi/</a></td></tr>
    <tr><td>Janggi</td><td>ICCS moves and FEN</td><td><code>Module:JanggiViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/janggi/article.html">demo</a></td><td><a href="#janggi">src/janggi/</a></td></tr>
    <tr><td>Checkers</td><td>PDN and FEN</td><td><code>Module:CheckersViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/checkers/article.html">demo</a></td><td><a href="#checkers">src/checkers/</a></td></tr>
    <tr><td>Backgammon</td><td>turns with dice, and positions</td><td><code>Module:BackgammonViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/backgammon/article.html">demo</a></td><td><a href="#backgammon">src/backgammon/</a></td></tr>
    <tr><td>Mahjong</td><td>riichi rounds in Tenhou's JSON</td><td><code>Module:MahjongViewer</code></td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/mahjong/article.html">demo</a></td><td><a href="#mahjong">src/mahjong/</a></td></tr>
  </tbody>
</table>

## Go (`src/go/`)

<a id="go"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/go/css/goban.css"><code>src/go/css/goban.css</code></a></td><td>Module:GobanViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/go/data/example_19x19.sgf"><code>src/go/data/example_19x19.sgf</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/go/data/example_9x9.sgf"><code>src/go/data/example_9x9.sgf</code></a></td><td>A 9×9 record, used by the tests.</td></tr>
    <tr><td><a href="../src/go/data/honinbo_81_game4.sgf"><code>src/go/data/honinbo_81_game4.sgf</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/go/data/kim_eunji_vs_lee_jihyeon.sgf"><code>src/go/data/kim_eunji_vs_lee_jihyeon.sgf</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/go/data/kisei_1983_game7.sgf"><code>src/go/data/kisei_1983_game7.sgf</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/go/data/tsumego.sgf"><code>src/go/data/tsumego.sgf</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/go/demo/article.template.html"><code>src/go/demo/article.template.html</code></a></td><td>The mock article of the demo, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/go/demo/article.template.wikitext"><code>src/go/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/go/demo/spec.lua"><code>src/go/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/mahjong/js/mahjong-play.js"><code>src/mahjong/js/mahjong-play.js</code></a></td><td>Optional gadget: free play of mahjong from any step of a round (discard, draw from the tiles not on the table, pon, chi, kan, ron, tsumo). Its rules are tested in node.</td></tr>
    <tr><td><a href="../src/mahjong/test/test_play.js"><code>src/mahjong/test/test_play.js</code></a></td><td>Tests of mahjong-play.js in node: winning hands, calls, the wall, every step of the example round. Run: node src/mahjong/test/test_play.js</td></tr>
    <tr><td><a href="../src/mahjong/test/dump_pos.lua"><code>src/mahjong/test/dump_pos.lua</code></a></td><td>Prints the data of every step of the example round, for test_play.js.</td></tr>
    <tr><td><a href="../src/go/js/goban-keys.js"><code>src/go/js/goban-keys.js</code></a></td><td>Optional gadget: the arrow keys step through the moves, and the reader can play from the board (captures, no suicide, ko, pass).</td></tr>
    <tr><td><a href="../src/go/lua/Module_GobanViewer.lua"><code>src/go/lua/Module_GobanViewer.lua</code></a></td><td>Module:GobanViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/go/lua/Module_SGF.lua"><code>src/go/lua/Module_SGF.lua</code></a></td><td>Module:SGF: the SGF parser, for any module to require.</td></tr>
    <tr><td><a href="../src/go/test/test.lua"><code>src/go/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/go/test/test.lua</td></tr>
    <tr><td><a href="../src/go/test/test_sgf.lua"><code>src/go/test/test_sgf.lua</code></a></td><td>Tests of the parser.</td></tr>
    <tr><td><a href="../src/go/test/test_viewer.lua"><code>src/go/test/test_viewer.lua</code></a></td><td>Tests of the viewer: every click of a long game.</td></tr>
    <tr><td><a href="../src/go/wiki/Goban_viewer.wikitext"><code>src/go/wiki/Goban_viewer.wikitext</code></a></td><td>Template:Goban viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/go/wiki/Goban_viewer_demo.wikitext"><code>src/go/wiki/Goban_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/go/wiki/Ko_fight.wikitext"><code>src/go/wiki/Ko_fight.wikitext</code></a></td><td>A copy of the English Wikipedia article Ko fight for a user page, its diagram drawn by the Goban viewer (a 5x5 board, the ko just taken).</td></tr>
    <tr><td><a href="../src/go/wiki/Ko_fight_diagram.png"><code>src/go/wiki/Ko_fight_diagram.png</code></a></td><td>The diagram of the Ko fight page as an image (a screenshot of the Goban viewer), uploaded as File:Ko fight diagram.png so that the page has a preview image.</td></tr>
    <tr><td><a href="../src/go/wiki/Ko_fight_diagram.description.wikitext"><code>src/go/wiki/Ko_fight_diagram.description.wikitext</code></a></td><td>The text of the file page of that image (summary, CC0 licence).</td></tr>
    <tr><td><a href="../tools/upload_wiki.lua"><code>tools/upload_wiki.lua</code></a></td><td>Uploads a file to en.wikipedia with the bot password of publish_wiki.lua.</td></tr>
    <tr><td><a href="../src/go/wiki/Pinwheel_Ko.wikitext"><code>src/go/wiki/Pinwheel_Ko.wikitext</code></a></td><td>A copy of the Sensei's Library page Pinwheel Ko for a user page, its diagrams (3x3, 9x9 and the 6x6 cycle) drawn by the Goban viewer.</td></tr>
    <tr><td><a href="../src/go/wiki/Module_GobanViewer__doc.wikitext"><code>src/go/wiki/Module_GobanViewer__doc.wikitext</code></a></td><td>The documentation page of Module:GobanViewer.</td></tr>
    <tr><td><a href="../src/go/wiki/Module_SGF__doc.wikitext"><code>src/go/wiki/Module_SGF__doc.wikitext</code></a></td><td>The documentation page of Module:SGF.</td></tr>
  </tbody>
</table>

## Chess (`src/chess/`)

<a id="chess"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/chess/css/chess.css"><code>src/chess/css/chess.css</code></a></td><td>Module:ChessViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/chess/data/immortal_game.pgn"><code>src/chess/data/immortal_game.pgn</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/chess/data/opera_game.pgn"><code>src/chess/data/opera_game.pgn</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/chess/demo/article.template.wikitext"><code>src/chess/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/chess/demo/body.html"><code>src/chess/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/chess/demo/spec.lua"><code>src/chess/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/chess/lua/Module_ChessViewer.lua"><code>src/chess/lua/Module_ChessViewer.lua</code></a></td><td>Module:ChessViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/chess/test/test.lua"><code>src/chess/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/chess/test/test.lua</td></tr>
    <tr><td><a href="../src/chess/wiki/Chess_game_viewer.wikitext"><code>src/chess/wiki/Chess_game_viewer.wikitext</code></a></td><td>Template:Chess game viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/chess/wiki/Chess_viewer_demo.wikitext"><code>src/chess/wiki/Chess_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/chess/wiki/Module_ChessViewer__doc.wikitext"><code>src/chess/wiki/Module_ChessViewer__doc.wikitext</code></a></td><td>The documentation page of Module:ChessViewer.</td></tr>
  </tbody>
</table>

## Shogi (`src/shogi/`)

<a id="shogi"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/shogi/css/shogi.css"><code>src/shogi/css/shogi.css</code></a></td><td>Module:ShogiViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/shogi/data/bishop_exchange.usi"><code>src/shogi/data/bishop_exchange.usi</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/shogi/demo/article.template.wikitext"><code>src/shogi/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/shogi/demo/body.html"><code>src/shogi/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/shogi/demo/spec.lua"><code>src/shogi/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/shogi/lua/Module_ShogiViewer.lua"><code>src/shogi/lua/Module_ShogiViewer.lua</code></a></td><td>Module:ShogiViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/shogi/test/test.lua"><code>src/shogi/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/shogi/test/test.lua</td></tr>
    <tr><td><a href="../src/shogi/wiki/Module_ShogiViewer__doc.wikitext"><code>src/shogi/wiki/Module_ShogiViewer__doc.wikitext</code></a></td><td>The documentation page of Module:ShogiViewer.</td></tr>
    <tr><td><a href="../src/shogi/wiki/Shogi_viewer.wikitext"><code>src/shogi/wiki/Shogi_viewer.wikitext</code></a></td><td>Template:Shogi viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/shogi/wiki/Shogi_viewer_demo.wikitext"><code>src/shogi/wiki/Shogi_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
  </tbody>
</table>

## Xiangqi (`src/xiangqi/`)

<a id="xiangqi"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/xiangqi/css/xiangqi.css"><code>src/xiangqi/css/xiangqi.css</code></a></td><td>Module:XiangqiViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/xiangqi/data/central_cannon.txt"><code>src/xiangqi/data/central_cannon.txt</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/xiangqi/demo/article.template.wikitext"><code>src/xiangqi/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/xiangqi/demo/body.html"><code>src/xiangqi/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/xiangqi/demo/spec.lua"><code>src/xiangqi/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/xiangqi/lua/Module_XiangqiViewer.lua"><code>src/xiangqi/lua/Module_XiangqiViewer.lua</code></a></td><td>Module:XiangqiViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/xiangqi/test/test.lua"><code>src/xiangqi/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/xiangqi/test/test.lua</td></tr>
    <tr><td><a href="../src/xiangqi/wiki/Module_XiangqiViewer__doc.wikitext"><code>src/xiangqi/wiki/Module_XiangqiViewer__doc.wikitext</code></a></td><td>The documentation page of Module:XiangqiViewer.</td></tr>
    <tr><td><a href="../src/xiangqi/wiki/Xiangqi_viewer.wikitext"><code>src/xiangqi/wiki/Xiangqi_viewer.wikitext</code></a></td><td>Template:Xiangqi viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext"><code>src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
  </tbody>
</table>

## Janggi (`src/janggi/`)

<a id="janggi"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/janggi/css/janggi.css"><code>src/janggi/css/janggi.css</code></a></td><td>Module:JanggiViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/janggi/data/opening_game.txt"><code>src/janggi/data/opening_game.txt</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/janggi/demo/article.template.wikitext"><code>src/janggi/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/janggi/demo/body.html"><code>src/janggi/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/janggi/demo/spec.lua"><code>src/janggi/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/janggi/lua/Module_JanggiViewer.lua"><code>src/janggi/lua/Module_JanggiViewer.lua</code></a></td><td>Module:JanggiViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/janggi/test/test.lua"><code>src/janggi/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/janggi/test/test.lua</td></tr>
    <tr><td><a href="../src/janggi/wiki/Janggi_viewer.wikitext"><code>src/janggi/wiki/Janggi_viewer.wikitext</code></a></td><td>Template:Janggi viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/janggi/wiki/Janggi_viewer_demo.wikitext"><code>src/janggi/wiki/Janggi_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/janggi/wiki/Module_JanggiViewer__doc.wikitext"><code>src/janggi/wiki/Module_JanggiViewer__doc.wikitext</code></a></td><td>The documentation page of Module:JanggiViewer.</td></tr>
  </tbody>
</table>

## Checkers (`src/checkers/`)

<a id="checkers"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/checkers/css/checkers.css"><code>src/checkers/css/checkers.css</code></a></td><td>Module:CheckersViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/checkers/data/example_game.pdn"><code>src/checkers/data/example_game.pdn</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/checkers/demo/article.template.wikitext"><code>src/checkers/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/checkers/demo/body.html"><code>src/checkers/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/checkers/demo/spec.lua"><code>src/checkers/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/checkers/lua/Module_CheckersViewer.lua"><code>src/checkers/lua/Module_CheckersViewer.lua</code></a></td><td>Module:CheckersViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/checkers/test/test.lua"><code>src/checkers/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/checkers/test/test.lua</td></tr>
    <tr><td><a href="../src/checkers/wiki/Checkers_viewer.wikitext"><code>src/checkers/wiki/Checkers_viewer.wikitext</code></a></td><td>Template:Checkers viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/checkers/wiki/Checkers_viewer_demo.wikitext"><code>src/checkers/wiki/Checkers_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/checkers/wiki/Module_CheckersViewer__doc.wikitext"><code>src/checkers/wiki/Module_CheckersViewer__doc.wikitext</code></a></td><td>The documentation page of Module:CheckersViewer.</td></tr>
  </tbody>
</table>

## Backgammon (`src/backgammon/`)

<a id="backgammon"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/backgammon/css/backgammon.css"><code>src/backgammon/css/backgammon.css</code></a></td><td>Module:BackgammonViewer/styles.css: the TemplateStyles sheet.</td></tr>
    <tr><td><a href="../src/backgammon/data/opening_game.txt"><code>src/backgammon/data/opening_game.txt</code></a></td><td>A record used by the demo.</td></tr>
    <tr><td><a href="../src/backgammon/demo/article.template.wikitext"><code>src/backgammon/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/backgammon/demo/body.html"><code>src/backgammon/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/backgammon/demo/spec.lua"><code>src/backgammon/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/backgammon/lua/Module_BackgammonViewer.lua"><code>src/backgammon/lua/Module_BackgammonViewer.lua</code></a></td><td>Module:BackgammonViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/backgammon/test/test.lua"><code>src/backgammon/test/test.lua</code></a></td><td>Tests: the rules, every click of a game, parameters, errors and escaping. Run: luajit src/backgammon/test/test.lua</td></tr>
    <tr><td><a href="../src/backgammon/wiki/Backgammon_viewer.wikitext"><code>src/backgammon/wiki/Backgammon_viewer.wikitext</code></a></td><td>Template:Backgammon viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/backgammon/wiki/Backgammon_viewer_demo.wikitext"><code>src/backgammon/wiki/Backgammon_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/backgammon/wiki/Module_BackgammonViewer__doc.wikitext"><code>src/backgammon/wiki/Module_BackgammonViewer__doc.wikitext</code></a></td><td>The documentation page of Module:BackgammonViewer.</td></tr>
  </tbody>
</table>

## Mahjong (`src/mahjong/`)

<a id="mahjong"></a>
<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/mahjong/css/mahjong.css"><code>src/mahjong/css/mahjong.css</code></a></td><td>Module:MahjongViewer/styles.css: the TemplateStyles sheet (the tiles are drawn by it: no image).</td></tr>
    <tr><td><a href="../src/mahjong/data/example_round.json"><code>src/mahjong/data/example_round.json</code></a></td><td>A round made up for the demo, in the JSON of Tenhou's replays.</td></tr>
    <tr><td><a href="../src/mahjong/demo/article.template.wikitext"><code>src/mahjong/demo/article.template.wikitext</code></a></td><td>The text of the demo as a wiki page, with a placeholder for each board.</td></tr>
    <tr><td><a href="../src/mahjong/demo/body.html"><code>src/mahjong/demo/body.html</code></a></td><td>The text of the demo article around the boards.</td></tr>
    <tr><td><a href="../src/mahjong/demo/spec.lua"><code>src/mahjong/demo/spec.lua</code></a></td><td>The boards of the demo article (the arguments of each call), for tools/build.lua.</td></tr>
    <tr><td><a href="../src/mahjong/lua/Module_MahjongViewer.lua"><code>src/mahjong/lua/Module_MahjongViewer.lua</code></a></td><td>Module:MahjongViewer: the module (one entry point, main). Its header lists every parameter.</td></tr>
    <tr><td><a href="../src/mahjong/test/test.lua"><code>src/mahjong/test/test.lua</code></a></td><td>Tests: the call notation, the demo round step by step, kans, the checks of a log, the output and escaping. Run: luajit src/mahjong/test/test.lua</td></tr>
    <tr><td><a href="../src/mahjong/wiki/Mahjong_viewer.wikitext"><code>src/mahjong/wiki/Mahjong_viewer.wikitext</code></a></td><td>Template:Mahjong viewer: a one-line wrapper around the module.</td></tr>
    <tr><td><a href="../src/mahjong/wiki/Mahjong_viewer_demo.wikitext"><code>src/mahjong/wiki/Mahjong_viewer_demo.wikitext</code></a></td><td>The demo as a wiki page. Generated by tools/build.lua: never edit.</td></tr>
    <tr><td><a href="../src/mahjong/wiki/Module_MahjongViewer__doc.wikitext"><code>src/mahjong/wiki/Module_MahjongViewer__doc.wikitext</code></a></td><td>The documentation page of Module:MahjongViewer.</td></tr>
  </tbody>
</table>

## Shared code (`src/common/`)

<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../src/common/css/board-common.css"><code>src/common/css/board-common.css</code></a></td><td>Module:BoardCommon/styles.css: the buttons, the rows under the board, the header, the dots.</td></tr>
    <tr><td><a href="../src/common/demo/article.shell.html"><code>src/common/demo/article.shell.html</code></a></td><td>The page around each demo article. Generated pages are made from it.</td></tr>
    <tr><td><a href="../src/common/demo/index.shell.html"><code>src/common/demo/index.shell.html</code></a></td><td>The front page of the demo site, a list of links to each game.</td></tr>
    <tr><td><a href="../src/common/js/board-animate.js"><code>src/common/js/board-animate.js</code></a></td><td>Optional gadget: the pieces of the six games and the mahjong tiles slide to their new places, forward and back.</td></tr>
    <tr><td><a href="../src/common/js/board-drag.js"><code>src/common/js/board-drag.js</code></a></td><td>Optional gadget: play from the board with the rules of chess, shogi, xiangqi, janggi, checkers and backgammon (with a button for the dice): the legal moves are marked, only they are allowed, the turns alternate.</td></tr>
    <tr><td><a href="../src/common/js/board-keys.js"><code>src/common/js/board-keys.js</code></a></td><td>Optional gadget: the arrow keys for the seven games built on Module:BoardCommon.</td></tr>
    <tr><td><a href="../src/common/js/board-resize.js"><code>src/common/js/board-resize.js</code></a></td><td>Optional gadget: every viewer, Go included, resized by dragging the left, right or bottom edge of its board (a double click on an edge gives its own width back).</td></tr>
    <tr><td><a href="../src/common/js/collapsible-shim.js"><code>src/common/js/collapsible-shim.js</code></a></td><td>Demo only: stands in for MediaWiki's collapsible module.</td></tr>
    <tr><td><a href="../src/common/js/theme-toggle.js"><code>src/common/js/theme-toggle.js</code></a></td><td>Demo only: the light / dark switch.</td></tr>
    <tr><td><a href="../src/common/js/vector-stub.css"><code>src/common/js/vector-stub.css</code></a></td><td>Demo only: a stand-in for the Vector skin's page and theme styles.</td></tr>
    <tr><td><a href="../src/common/lua/Module_BoardCommon.lua"><code>src/common/lua/Module_BoardCommon.lua</code></a></td><td>Module:BoardCommon: what chess, shogi, xiangqi, janggi, checkers and backgammon share: arguments, header, stepping, box.</td></tr>
    <tr><td><a href="../src/common/test/harness.lua"><code>src/common/test/harness.lua</code></a></td><td>Test helpers, and a simulator of the collapsible elements (click a button, see what is shown).</td></tr>
    <tr><td><a href="../src/common/test/mw_mock.lua"><code>src/common/test/mw_mock.lua</code></a></td><td>A small mock of the mw library, for running modules under luajit.</td></tr>
    <tr><td><a href="../src/common/wiki/Board_game_viewers.wikitext"><code>src/common/wiki/Board_game_viewers.wikitext</code></a></td><td>User:Fanaro009/Board game viewers: the page that documents all the viewers: modules, docs, templates, demos and scripts.</td></tr>
    <tr><td><a href="../src/common/wiki/Module_BoardCommon__doc.wikitext"><code>src/common/wiki/Module_BoardCommon__doc.wikitext</code></a></td><td>Module:BoardCommon/doc.</td></tr>
  </tbody>
</table>

## Tools and workflow

<table>
  <thead>
    <tr><th>File</th><th>What it is</th></tr>
  </thead>
  <tbody>
    <tr><td><a href="../.github/workflows/ci.yml"><code>.github/workflows/ci.yml</code></a></td><td>CI on every push and pull request: <code>luajit tools/test.lua</code>, then whether the generated files match <code>tools/build.lua</code>.</td></tr>
    <tr><td><a href="../.github/workflows/pages.yml"><code>.github/workflows/pages.yml</code></a></td><td>Publishes site/ with GitHub Pages on every push.</td></tr>
    <tr><td><a href="../tools/build.lua"><code>tools/build.lua</code></a></td><td>Builds the demo site (site/) and the demo wikitext from the real modules: luajit tools/build.lua [game].</td></tr>
    <tr><td><a href="../tools/check_css.sh"><code>tools/check_css.sh</code></a></td><td>Sends a stylesheet to the en.wiki TemplateStyles sanitizer and lists what it drops: sh tools/check_css.sh FILE.</td></tr>
    <tr><td><a href="../tools/preview_demo.lua"><code>tools/preview_demo.lua</code></a></td><td>Runs the Go demo article on en.wiki's parser without saving anything.</td></tr>
    <tr><td><a href="../tools/publish_wiki.lua"><code>tools/publish_wiki.lua</code></a></td><td>Compares the wiki pages with their files and saves the ones that differ (a bot password; see the top of the file).</td></tr>
    <tr><td><a href="../tools/test_play.js"><code>tools/test_play.js</code></a></td><td>Tests, in node, of the rules of board-drag.js (perft counts of chess, shogi, xiangqi and checkers, drops, promotions, captures; backgammon's dice, bar, bearing off and the rule of the larger die).</td></tr>
    <tr><td><a href="../tools/test.lua"><code>tools/test.lua</code></a></td><td>Runs the tests of every game, then check_docs: luajit tools/test.lua.</td></tr>
    <tr><td><a href="../tools/wikiapi.lua"><code>tools/wikiapi.lua</code></a></td><td>What the two wiki tools share: a JSON reader and API calls through curl.</td></tr>
  </tbody>
</table>

## The demo site (`site/`)

*Generated*: `index.html` (the list of demos), `assets/` (the demo's scripts and base styles), and per game
`<game>/article.html` with copies of the stylesheets it links. Nothing in `site/` is written by hand.
