# Board game viewers for Wikipedia

> See it live on [psygo.github.io/wikipedia_goban](https://psygo.github.io/wikipedia_goban/)

Board game viewers for Wikipedia, as Lua modules (Scribunto) and TemplateStyles sheets: the game record goes in, a board that steps through the game, or a fixed diagram, comes out. Five games, one folder each in `src/`: Go, chess, shogi, xiangqi and checkers. No image, no SVG and no JavaScript of its own: the buttons use MediaWiki's own collapsible elements, and an optional gadget adds the arrow keys. The look copies the viewer of [neofanaro.io](https://neofanaro.io): the kaya wood, the thin edge, the buttons ⏮ « ‹ › » ⏭, every line and piece on whole pixels. See [Docs.md](Docs.md) for how it works.

<table>
  <thead>
    <tr><th>Game</th><th>Record</th><th>Demo</th><th>On Wikipedia</th></tr>
  </thead>
  <tbody>
    <tr><td>Go</td><td>SGF</td><td><a href="https://psygo.github.io/wikipedia_goban/?game=go">go</a></td><td>yes (<code>Module:GobanViewer</code>)</td></tr>
    <tr><td>Chess</td><td>PGN, FEN</td><td><a href="https://psygo.github.io/wikipedia_goban/?game=chess">chess</a></td><td>not yet</td></tr>
    <tr><td>Shogi</td><td>USI, SFEN</td><td><a href="https://psygo.github.io/wikipedia_goban/?game=shogi">shogi</a></td><td>not yet</td></tr>
    <tr><td>Xiangqi</td><td>ICCS moves, FEN</td><td><a href="https://psygo.github.io/wikipedia_goban/?game=xiangqi">xiangqi</a></td><td>not yet</td></tr>
    <tr><td>Checkers</td><td>PDN, FEN</td><td><a href="https://psygo.github.io/wikipedia_goban/?game=checkers">checkers</a></td><td>not yet</td></tr>
  </tbody>
</table>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img alt="A 19×19 Go board in the reader's theme: the 7th Kisei title, game 7, at move 60 of 268, with previous, next and move-number buttons under it" src="docs/screenshot-light.png" width="350">
</picture>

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

Every parameter is listed in [src/go/wiki/Module_GobanViewer__doc.wikitext](src/go/wiki/Module_GobanViewer__doc.wikitext). The other games take `pgn=`/`fen=` (chess), `usi=`/`sfen=` (shogi), `iccs=`/`fen=` (xiangqi) and `pdn=`/`fen=` (checkers); each module's parameters are listed in the header of its file in `src/<game>/lua/`.

## Try the demos

    open site/index.html

`index.html` is a viewer: choose a game, drag the handles on the left and right edges to change the page width, and use the Theme button (system / light / dark). `site/<game>/article.html` is each game's mock article. The site is published with GitHub Pages on every push (see `.github/workflows/pages.yml`).

## The wiki pages (Go)

Needs Scribunto and TemplateStyles. One paste-ready file per wiki page; the modules, the stylesheet, the template and the demo page were first saved on en.wiki in December 2026. The board is made by the Lua module alone; `Template:Goban viewer` is only a one-line wrapper around `{{#invoke:GobanViewer|main}}`, so that articles can write `{{Goban viewer|sgf=…}}`. The gadget is optional: it only adds the arrow keys.

Instead of pasting, `luajit tools/publish_wiki.lua` compares each page with its file, and `--save` saves the ones that differ under your account, with a bot password (set up once; see the top of that file). `--keys` adds the arrow keys as a user script.

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><code>Module:SGF</code></td>
      <td><a href="src/go/lua/Module_SGF.lua"><code>src/go/lua/Module_SGF.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:SGF/doc</code></td>
      <td><a href="src/go/wiki/Module_SGF__doc.wikitext"><code>src/go/wiki/Module_SGF__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer</code></td>
      <td><a href="src/go/lua/Module_GobanViewer.lua"><code>src/go/lua/Module_GobanViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer/doc</code></td>
      <td><a href="src/go/wiki/Module_GobanViewer__doc.wikitext"><code>src/go/wiki/Module_GobanViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer/styles.css</code> (content model: Sanitized CSS)</td>
      <td><a href="src/go/css/goban.css"><code>src/go/css/goban.css</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Template:Goban viewer</code></td>
      <td><a href="src/go/wiki/Goban_viewer.wikitext"><code>src/go/wiki/Goban_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>MediaWiki:Gadget-GobanViewer.js</code> (an interface administrator only, with a line in <code>MediaWiki:Gadgets-definition</code>), or a user script such as <code>User:Fanaro009/GobanViewer.js</code>, loaded from <code>common.js</code></td>
      <td><a href="src/go/js/goban-keys.js"><code>src/go/js/goban-keys.js</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <code>User:Fanaro009/Goban viewer demo</code></td>
      <td><a href="src/go/wiki/Goban_viewer_demo.wikitext"><code>src/go/wiki/Goban_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build.lua</code></td>
    </tr>
  </tbody>
</table>

## Development

    luajit tools/test.lua         # every game's tests (or luajit src/<game>/test/test.lua)
    luajit tools/build.lua        # rebuild the demo site (site/) and the demo wikitext from the real modules
    sh tools/check_css.sh <file>  # check a stylesheet against the en.wiki TemplateStyles sanitizer
    luajit tools/preview_demo.lua # run the Go demo article on en.wiki's parser, without saving: limits and errors
    luajit tools/publish_wiki.lua # compare the Go wiki pages with their files; --save saves them (a bot password)

Tools and tests are Lua (luajit), and the modules stay within Lua 5.1, which Scribunto runs.
