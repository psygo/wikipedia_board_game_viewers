# Board Game Viewers for Wikipedia

> See it live on [psygo.github.io/wikipedia_board_game_viewers](https://psygo.github.io/wikipedia_board_game_viewers/)

Board game viewers for Wikipedia, as Lua modules (Scribunto) and TemplateStyles sheets: the game record goes in, a board that steps through the game, or a fixed diagram, comes out. Eight games, one folder each in `src/`: Go, chess, shogi, xiangqi, janggi, checkers, backgammon and riichi mahjong. No image, no SVG and no JavaScript of its own: the buttons use MediaWiki's own collapsible elements, and optional gadgets add the arrow keys, resizing a viewer by the edges of its board, play from the board (free play in mahjong too) and, for every game but Go, a slide of the pieces (or tiles) when they move. The look copies the viewer of [neofanaro.io](https://neofanaro.io): the kaya wood, the thin edge, the buttons ⏮ « ‹ › » ⏭, every line and piece on whole pixels. See [Docs.md](Docs.md) for how it works, and [docs/index.md](docs/index.md) for every file.

<table>
  <thead>
    <tr><th>Game</th><th>Record</th><th>Demo</th><th>On Wikipedia</th></tr>
  </thead>
  <tbody>
    <tr><td>Go</td><td>SGF</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/go/article.html">go</a></td><td>yes (<code>Module:GobanViewer</code>)</td></tr>
    <tr><td>Chess</td><td>PGN, FEN</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/chess/article.html">chess</a></td><td>yes</td></tr>
    <tr><td>Shogi</td><td>USI, SFEN</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/shogi/article.html">shogi</a></td><td>yes</td></tr>
    <tr><td>Xiangqi</td><td>ICCS moves, FEN</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/xiangqi/article.html">xiangqi</a></td><td>yes</td></tr>
    <tr><td>Janggi</td><td>ICCS moves, FEN</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/janggi/article.html">janggi</a></td><td>yes (<code>Module:JanggiViewer</code>)</td></tr>
    <tr><td>Checkers</td><td>PDN, FEN</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/checkers/article.html">checkers</a></td><td>yes</td></tr>
    <tr><td>Backgammon</td><td>turns with dice, positions</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/backgammon/article.html">backgammon</a></td><td>yes (<code>Module:BackgammonViewer</code>)</td></tr>
    <tr><td>Mahjong (riichi)</td><td>Tenhou JSON logs, one round</td><td><a href="https://psygo.github.io/wikipedia_board_game_viewers/mahjong/article.html">mahjong</a></td><td>yes (<code>Module:MahjongViewer</code>)</td></tr>
  </tbody>
</table>

<table>
  <tr>
    <td align="center"><picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img alt="A 19×19 Go board in the reader's theme: the 7th Kisei title, game 7, at move 60 of 268, with previous, next and move-number buttons under it" src="docs/screenshot-light.png" width="200">
</picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-chess-dark.png">
      <img alt="A chess game: the Opera Box game at move 12" src="docs/screenshot-chess-light.png" width="200">
    </picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-shogi-dark.png">
      <img alt="A shogi game: the bishop exchange" src="docs/screenshot-shogi-light.png" width="200">
    </picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-xiangqi-dark.png">
      <img alt="A xiangqi game: a central cannon opening" src="docs/screenshot-xiangqi-light.png" width="200">
    </picture></td>
  </tr>
  <tr>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-janggi-dark.png">
      <img alt="A janggi game" src="docs/screenshot-janggi-light.png" width="200">
    </picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-checkers-dark.png">
      <img alt="A checkers game" src="docs/screenshot-checkers-light.png" width="200">
    </picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-backgammon-dark.png">
      <img alt="A backgammon game: an opening with a hit and a double" src="docs/screenshot-backgammon-light.png" width="200">
    </picture></td>
    <td align="center"><picture>
      <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-mahjong-dark.png">
      <img alt="A riichi mahjong round at step 40: the four hands face up, the discards in front of each, the dora indicator at the top" src="docs/screenshot-mahjong-light.png" width="200">
    </picture></td>
  </tr>
</table>

## References

- [@psygo/wikipedia_timeline](https://github.com/psygo/wikipedia_timeline)
- [neofanaro.io](https://neofanaro.io)
- [Wikipedia - Fanaro009](https://en.wikipedia.org/wiki/User:Fanaro009)

## Usage

    {{Goban viewer
    |sgf=(;EV[7th Kisei Title]RO[Game 7]PB[Fujisawa Hideyuki]PW[Cho Chikun]KM[5.5]RE[W+1.5]
    ;B[pd];W[cc];B[pq];W[cq] … )
    |align=right
    }}

Every parameter is listed in [src/go/wiki/Module_GobanViewer\_\_doc.wikitext](src/go/wiki/Module_GobanViewer__doc.wikitext). The other games take `pgn=`/`fen=` (chess), `usi=`/`sfen=` (shogi), `iccs=`/`fen=` (xiangqi), `moves=`/`fen=` (janggi), `pdn=`/`fen=` (checkers), `moves=`/`position=` (backgammon) and `log=`/`round=` (mahjong); each module's parameters are listed in the header of its file in `src/<game>/lua/`.

## Try the demos

    open site/index.html

`site/index.html` is a list of links to each game's demo; `site/<game>/article.html` is that game's mock article, with a Theme button (system / light / dark). The site is published with GitHub Pages on every push (see `.github/workflows/pages.yml`).

## The wiki pages

Needs Scribunto and TemplateStyles. One paste-ready file per wiki page; the modules, the stylesheet, the template and the demo page were first saved on en.wiki in December 2026. The board is made by the Lua module alone; `Template:Goban viewer` is only a one-line wrapper around `{{#invoke:GobanViewer|main}}`, so that articles can write `{{Goban viewer|sgf=…}}`. The gadget is optional: it only adds the arrow keys.

Each game has its own set below: the module, its stylesheet and documentation, the template, a demo page under the user's pages and the optional scripts, in `src/<game>/` (all the files are listed in [docs/index.md](docs/index.md)). `Module:BoardCommon` and the scripts of the last table are shared by every game but Go.

Instead of pasting, `luajit tools/publish_wiki.lua` compares each page with its file, and `--save` saves the ones that differ under your account, with a bot password (set up once; see the top of that file). `--keys` adds the arrow keys as a user script.

### Go

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:SGF"><code>Module:SGF</code></a></td>
      <td><a href="src/go/lua/Module_SGF.lua"><code>src/go/lua/Module_SGF.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:SGF/doc"><code>Module:SGF/doc</code></a></td>
      <td><a href="src/go/wiki/Module_SGF__doc.wikitext"><code>src/go/wiki/Module_SGF__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:GobanViewer/styles.css"><code>Module:GobanViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/go/css/goban.css"><code>src/go/css/goban.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:GobanViewer"><code>Module:GobanViewer</code></a></td>
      <td><a href="src/go/lua/Module_GobanViewer.lua"><code>src/go/lua/Module_GobanViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:GobanViewer/doc"><code>Module:GobanViewer/doc</code></a></td>
      <td><a href="src/go/wiki/Module_GobanViewer__doc.wikitext"><code>src/go/wiki/Module_GobanViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Goban_viewer"><code>Template:Goban viewer</code></a></td>
      <td><a href="src/go/wiki/Goban_viewer.wikitext"><code>src/go/wiki/Goban_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Goban_viewer_demo"><code>User:Fanaro009/Goban viewer demo</code></a></td>
      <td><a href="src/go/wiki/Goban_viewer_demo.wikitext"><code>src/go/wiki/Goban_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Ko_fight"><code>User:Fanaro009/Ko fight</code></a></td>
      <td><a href="src/go/wiki/Ko_fight.wikitext"><code>src/go/wiki/Ko_fight.wikitext</code></a></td>
      <td>no: a copy of the article <a href="https://en.wikipedia.org/wiki/Ko_fight">Ko fight</a> whose diagram is a Goban viewer</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Pinwheel_Ko"><code>User:Fanaro009/Pinwheel Ko</code></a></td>
      <td><a href="src/go/wiki/Pinwheel_Ko.wikitext"><code>src/go/wiki/Pinwheel_Ko.wikitext</code></a></td>
      <td>no: a copy of the Sensei's Library page <a href="https://senseis.xmp.net/?PinwheelKo">Pinwheel Ko</a> whose diagrams are Goban viewers</td>
    </tr>
    <tr>
      <td><code>MediaWiki:Gadget-GobanViewer.js</code> (an interface administrator only, with a line in <a href="https://en.wikipedia.org/wiki/MediaWiki:Gadgets-definition"><code>MediaWiki:Gadgets-definition</code></a>), or a user script such as <a href="https://en.wikipedia.org/wiki/User:Fanaro009/GobanViewer.js"><code>User:Fanaro009/GobanViewer.js</code></a>, loaded from <code>common.js</code></td>
      <td><a href="src/go/js/goban-keys.js"><code>src/go/js/goban-keys.js</code></a></td>
      <td>yes: optional, the arrow keys and free play</td>
    </tr>
  </tbody>
</table>

### Chess

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ChessViewer/styles.css"><code>Module:ChessViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/chess/css/chess.css"><code>src/chess/css/chess.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ChessViewer"><code>Module:ChessViewer</code></a></td>
      <td><a href="src/chess/lua/Module_ChessViewer.lua"><code>src/chess/lua/Module_ChessViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ChessViewer/doc"><code>Module:ChessViewer/doc</code></a></td>
      <td><a href="src/chess/wiki/Module_ChessViewer__doc.wikitext"><code>src/chess/wiki/Module_ChessViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Chess_game_viewer"><code>Template:Chess game viewer</code></a></td>
      <td><a href="src/chess/wiki/Chess_game_viewer.wikitext"><code>src/chess/wiki/Chess_game_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Chess_game_viewer_demo"><code>User:Fanaro009/Chess game viewer demo</code></a></td>
      <td><a href="src/chess/wiki/Chess_viewer_demo.wikitext"><code>src/chess/wiki/Chess_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Shogi

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ShogiViewer/styles.css"><code>Module:ShogiViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/shogi/css/shogi.css"><code>src/shogi/css/shogi.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ShogiViewer"><code>Module:ShogiViewer</code></a></td>
      <td><a href="src/shogi/lua/Module_ShogiViewer.lua"><code>src/shogi/lua/Module_ShogiViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:ShogiViewer/doc"><code>Module:ShogiViewer/doc</code></a></td>
      <td><a href="src/shogi/wiki/Module_ShogiViewer__doc.wikitext"><code>src/shogi/wiki/Module_ShogiViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Shogi_viewer"><code>Template:Shogi viewer</code></a></td>
      <td><a href="src/shogi/wiki/Shogi_viewer.wikitext"><code>src/shogi/wiki/Shogi_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Shogi_viewer_demo"><code>User:Fanaro009/Shogi viewer demo</code></a></td>
      <td><a href="src/shogi/wiki/Shogi_viewer_demo.wikitext"><code>src/shogi/wiki/Shogi_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Xiangqi

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:XiangqiViewer/styles.css"><code>Module:XiangqiViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/xiangqi/css/xiangqi.css"><code>src/xiangqi/css/xiangqi.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:XiangqiViewer"><code>Module:XiangqiViewer</code></a></td>
      <td><a href="src/xiangqi/lua/Module_XiangqiViewer.lua"><code>src/xiangqi/lua/Module_XiangqiViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:XiangqiViewer/doc"><code>Module:XiangqiViewer/doc</code></a></td>
      <td><a href="src/xiangqi/wiki/Module_XiangqiViewer__doc.wikitext"><code>src/xiangqi/wiki/Module_XiangqiViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Xiangqi_viewer"><code>Template:Xiangqi viewer</code></a></td>
      <td><a href="src/xiangqi/wiki/Xiangqi_viewer.wikitext"><code>src/xiangqi/wiki/Xiangqi_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Xiangqi_viewer_demo"><code>User:Fanaro009/Xiangqi viewer demo</code></a></td>
      <td><a href="src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext"><code>src/xiangqi/wiki/Xiangqi_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Janggi

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:JanggiViewer/styles.css"><code>Module:JanggiViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/janggi/css/janggi.css"><code>src/janggi/css/janggi.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:JanggiViewer"><code>Module:JanggiViewer</code></a></td>
      <td><a href="src/janggi/lua/Module_JanggiViewer.lua"><code>src/janggi/lua/Module_JanggiViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:JanggiViewer/doc"><code>Module:JanggiViewer/doc</code></a></td>
      <td><a href="src/janggi/wiki/Module_JanggiViewer__doc.wikitext"><code>src/janggi/wiki/Module_JanggiViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Janggi_viewer"><code>Template:Janggi viewer</code></a></td>
      <td><a href="src/janggi/wiki/Janggi_viewer.wikitext"><code>src/janggi/wiki/Janggi_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Janggi_viewer_demo"><code>User:Fanaro009/Janggi viewer demo</code></a></td>
      <td><a href="src/janggi/wiki/Janggi_viewer_demo.wikitext"><code>src/janggi/wiki/Janggi_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Checkers

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:CheckersViewer/styles.css"><code>Module:CheckersViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/checkers/css/checkers.css"><code>src/checkers/css/checkers.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:CheckersViewer"><code>Module:CheckersViewer</code></a></td>
      <td><a href="src/checkers/lua/Module_CheckersViewer.lua"><code>src/checkers/lua/Module_CheckersViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:CheckersViewer/doc"><code>Module:CheckersViewer/doc</code></a></td>
      <td><a href="src/checkers/wiki/Module_CheckersViewer__doc.wikitext"><code>src/checkers/wiki/Module_CheckersViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Checkers_viewer"><code>Template:Checkers viewer</code></a></td>
      <td><a href="src/checkers/wiki/Checkers_viewer.wikitext"><code>src/checkers/wiki/Checkers_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Checkers_viewer_demo"><code>User:Fanaro009/Checkers viewer demo</code></a></td>
      <td><a href="src/checkers/wiki/Checkers_viewer_demo.wikitext"><code>src/checkers/wiki/Checkers_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Backgammon

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BackgammonViewer/styles.css"><code>Module:BackgammonViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/backgammon/css/backgammon.css"><code>src/backgammon/css/backgammon.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BackgammonViewer"><code>Module:BackgammonViewer</code></a></td>
      <td><a href="src/backgammon/lua/Module_BackgammonViewer.lua"><code>src/backgammon/lua/Module_BackgammonViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BackgammonViewer/doc"><code>Module:BackgammonViewer/doc</code></a></td>
      <td><a href="src/backgammon/wiki/Module_BackgammonViewer__doc.wikitext"><code>src/backgammon/wiki/Module_BackgammonViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Backgammon_viewer"><code>Template:Backgammon viewer</code></a></td>
      <td><a href="src/backgammon/wiki/Backgammon_viewer.wikitext"><code>src/backgammon/wiki/Backgammon_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Backgammon_viewer_demo"><code>User:Fanaro009/Backgammon viewer demo</code></a></td>
      <td><a href="src/backgammon/wiki/Backgammon_viewer_demo.wikitext"><code>src/backgammon/wiki/Backgammon_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

### Mahjong (riichi)

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:MahjongViewer/styles.css"><code>Module:MahjongViewer/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/mahjong/css/mahjong.css"><code>src/mahjong/css/mahjong.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:MahjongViewer"><code>Module:MahjongViewer</code></a></td>
      <td><a href="src/mahjong/lua/Module_MahjongViewer.lua"><code>src/mahjong/lua/Module_MahjongViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:MahjongViewer/doc"><code>Module:MahjongViewer/doc</code></a></td>
      <td><a href="src/mahjong/wiki/Module_MahjongViewer__doc.wikitext"><code>src/mahjong/wiki/Module_MahjongViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Template:Mahjong_viewer"><code>Template:Mahjong viewer</code></a></td>
      <td><a href="src/mahjong/wiki/Mahjong_viewer.wikitext"><code>src/mahjong/wiki/Mahjong_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Mahjong_viewer_demo"><code>User:Fanaro009/Mahjong viewer demo</code></a></td>
      <td><a href="src/mahjong/wiki/Mahjong_viewer_demo.wikitext"><code>src/mahjong/wiki/Mahjong_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/User:Fanaro009/MahjongPlay.js"><code>User:Fanaro009/MahjongPlay.js</code></a></td>
      <td><a href="src/mahjong/js/mahjong-play.js"><code>src/mahjong/js/mahjong-play.js</code></a></td>
      <td>yes: an optional script, a gadget or a user script loaded from <code>common.js</code></td>
    </tr>
  </tbody>
</table>

### Shared by the seven games other than Go

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BoardCommon/styles.css"><code>Module:BoardCommon/styles.css</code></a> (content model: Sanitized CSS)</td>
      <td><a href="src/common/css/board-common.css"><code>src/common/css/board-common.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BoardCommon"><code>Module:BoardCommon</code></a></td>
      <td><a href="src/common/lua/Module_BoardCommon.lua"><code>src/common/lua/Module_BoardCommon.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/Module:BoardCommon/doc"><code>Module:BoardCommon/doc</code></a></td>
      <td><a href="src/common/wiki/Module_BoardCommon__doc.wikitext"><code>src/common/wiki/Module_BoardCommon__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, <a href="https://en.wikipedia.org/wiki/User:Fanaro009/Board_game_viewers"><code>User:Fanaro009/Board game viewers</code></a></td>
      <td><a href="src/common/wiki/Board_game_viewers.wikitext"><code>src/common/wiki/Board_game_viewers.wikitext</code></a></td>
      <td>yes: the page that introduces all the viewers</td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/User:Fanaro009/BoardKeys.js"><code>User:Fanaro009/BoardKeys.js</code></a></td>
      <td><a href="src/common/js/board-keys.js"><code>src/common/js/board-keys.js</code></a></td>
      <td>yes: an optional script, a gadget or a user script loaded from <code>common.js</code></td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/User:Fanaro009/BoardAnimate.js"><code>User:Fanaro009/BoardAnimate.js</code></a></td>
      <td><a href="src/common/js/board-animate.js"><code>src/common/js/board-animate.js</code></a></td>
      <td>yes: an optional script, a gadget or a user script loaded from <code>common.js</code></td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/User:Fanaro009/BoardResize.js"><code>User:Fanaro009/BoardResize.js</code></a></td>
      <td><a href="src/common/js/board-resize.js"><code>src/common/js/board-resize.js</code></a></td>
      <td>yes: an optional script, a gadget or a user script loaded from <code>common.js</code></td>
    </tr>
    <tr>
      <td><a href="https://en.wikipedia.org/wiki/User:Fanaro009/BoardDrag.js"><code>User:Fanaro009/BoardDrag.js</code></a></td>
      <td><a href="src/common/js/board-drag.js"><code>src/common/js/board-drag.js</code></a></td>
      <td>yes: an optional script, a gadget or a user script loaded from <code>common.js</code></td>
    </tr>
  </tbody>
</table>

## Development

    luajit tools/test.lua         # every game's tests (or luajit src/<game>/test/test.lua)
    luajit tools/build.lua        # rebuild the demo site (site/) and the demo wikitext from the real modules
    sh tools/check_css.sh <file>  # check a stylesheet against the en.wiki TemplateStyles sanitizer
    luajit tools/preview_demo.lua # run the Go demo article on en.wiki's parser, without saving: limits and errors
    luajit tools/publish_wiki.lua # compare the Go wiki pages with their files; --save saves them (a bot password)

Tools and tests are Lua (luajit), and the modules stay within Lua 5.1, which Scribunto runs. CI (`.github/workflows/ci.yml`) runs the tests on every push and pull request, and fails if the generated files differ from what `tools/build.lua` makes.
