# Wikipedia Goban

> See it live on [psygo.github.io/wikipedia_goban](https://psygo.github.io/wikipedia_goban/)

A Goban viewer for Wikipedia.

Two Lua modules (Scribunto) and a TemplateStyles sheet: `Module:SGF` reads a game record, `Module:GobanViewer` draws it, as a viewer that steps through the moves or as a fixed diagram (a position, or a numbered figure as in books). No image, no SVG and no JavaScript of its own: the buttons use MediaWiki's own collapsible elements. See [Docs.md](Docs.md) for how it works, and for design notes and next steps.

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

## Try the modules (untested on a wiki)

Needs Scribunto and TemplateStyles. One paste-ready file per wiki page (none of these pages exists on en.wiki yet):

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
  </tbody>
</table>

## Development

    luajit lua/test/test.lua      # the tests: parser, rules, and every click of a 268-move game
    luajit tools/build_demo.lua   # rebuild prototype/article.html and lua/GobanViewer__styles.css
    sh tools/check_css.sh         # check the stylesheet against the en.wiki TemplateStyles sanitizer

Tools and tests are Lua (luajit), and the modules stay within Lua 5.1, which Scribunto runs.
