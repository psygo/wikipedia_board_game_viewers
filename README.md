# Wikipedia Goban

> See it live on [psygo.github.io/wikipedia_goban](https://psygo.github.io/wikipedia_goban/)

A Goban viewer for Wikipedia.

Two Lua modules (Scribunto) and a TemplateStyles sheet: `Module:SGF` reads a game record, `Module:GobanViewer` draws it, as a viewer that steps through the moves or as a fixed diagram (a position, or a numbered figure as in books). The board copies the viewer of [neofanaro.io](https://neofanaro.io) in its dark theme: kaya wood, plain stones, the thicker edge and the same buttons, ⏮ « ‹ › » ⏭ and #, with every line and stone on whole pixels. No image, no SVG and no JavaScript of its own: the buttons use MediaWiki's own collapsible elements, and an optional gadget adds the arrow keys. See [Docs.md](Docs.md) for how it works, and for design notes and next steps.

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

Every parameter is listed in [lua/Module_GobanViewer__doc.wikitext](lua/Module_GobanViewer__doc.wikitext).

## Try the prototype

    open prototype/index.html

`index.html` is a viewer: drag the handles on the left and right edges to change the page width, and use the Theme button (system / light / dark). `article.html` is the mock article itself, with five boards. The prototype is published with GitHub Pages on every push (see `.github/workflows/pages.yml`).

## The wiki pages

Needs Scribunto and TemplateStyles. One paste-ready file per wiki page; the modules, the stylesheet, the template and the demo page were first saved on en.wiki in December 2026. The board is made by the Lua module alone; `Template:Goban viewer` is only a one-line wrapper around `{{#invoke:GobanViewer|main}}`, so that articles can write `{{Goban viewer|sgf=…}}`. The gadget is optional: it only adds the arrow keys.

Instead of pasting, `luajit tools/publish_wiki.lua` compares each page with its file, and `--save` saves the ones that differ under your account, with a bot password (set up once; see the top of that file). `--keys` adds the arrow keys as a user script.

<table>
  <thead>
    <tr><th>Page</th><th>File</th><th>Edit by hand?</th></tr>
  </thead>
  <tbody>
    <tr>
      <td><code>Module:SGF</code></td>
      <td><a href="lua/Module_SGF.lua"><code>lua/Module_SGF.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:SGF/doc</code></td>
      <td><a href="lua/Module_SGF__doc.wikitext"><code>lua/Module_SGF__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer</code></td>
      <td><a href="lua/Module_GobanViewer.lua"><code>lua/Module_GobanViewer.lua</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer/doc</code></td>
      <td><a href="lua/Module_GobanViewer__doc.wikitext"><code>lua/Module_GobanViewer__doc.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>Module:GobanViewer/styles.css</code> (content model: Sanitized CSS)</td>
      <td><a href="lua/GobanViewer__styles.css"><code>lua/GobanViewer__styles.css</code></a></td>
      <td>no: copy of <code>prototype/goban.css</code></td>
    </tr>
    <tr>
      <td><code>Template:Goban viewer</code></td>
      <td><a href="lua/template/Goban_viewer.wikitext"><code>lua/template/Goban_viewer.wikitext</code></a></td>
      <td>yes</td>
    </tr>
    <tr>
      <td><code>MediaWiki:Gadget-GobanViewer.js</code> (an interface administrator only, with a line in <code>MediaWiki:Gadgets-definition</code>), or a user script such as <code>User:Fanaro009/GobanViewer.js</code>, loaded from <code>common.js</code></td>
      <td><a href="lua/Gadget-GobanViewer.js"><code>lua/Gadget-GobanViewer.js</code></a></td>
      <td>no: copy of <code>prototype/goban-keys.js</code></td>
    </tr>
    <tr>
      <td>a user subpage, e.g. <code>User:Fanaro009/Goban viewer demo</code></td>
      <td><a href="drafts/Goban_viewer_demo.wikitext"><code>drafts/Goban_viewer_demo.wikitext</code></a></td>
      <td>no: the demo article, made by <code>tools/build_demo.lua</code></td>
    </tr>
  </tbody>
</table>

## Development

    luajit lua/test/test.lua      # the tests: parser, rules, and every click of a 268-move game
    luajit tools/build_demo.lua   # rebuild prototype/article.html, the demo article, and the copies in lua/ of the stylesheet and the key script
    sh tools/check_css.sh         # check the stylesheet against the en.wiki TemplateStyles sanitizer
    luajit tools/preview_demo.lua # run the demo article on en.wiki's parser, without saving: limits and errors
    luajit tools/publish_wiki.lua # compare the wiki pages with their files; --save saves them (a bot password)

Tools and tests are Lua (luajit), and the modules stay within Lua 5.1, which Scribunto runs.
