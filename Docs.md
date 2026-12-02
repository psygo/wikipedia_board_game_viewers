# wikipedia_goban

A Go board for Wikipedia as two Lua modules (Scribunto) plus TemplateStyles: `Module:SGF` reads a game record, `Module:GobanViewer` draws it, either as a viewer that steps through the moves or as a fixed diagram. No image, no SVG, and no JavaScript of its own.

## Why

+ The existing `Module:Goban` on en.wiki draws a static position from one code per point. It cannot read SGF, play captures or step through a game.
+ A game record is the natural input: every Go program writes SGF, and the header gives the players, date, komi and result.
+ Wikipedia runs no custom JavaScript for readers without a gadget, so stepping has to come from something core already loads. That is `jquery.makeCollapsible` (see below).
+ Same approach as the sibling projects `wiki_timeline` and `wikipedia_barchart`: a Lua module, a stylesheet that TemplateStyles accepts, and a standalone HTML demo on GitHub Pages. The board logic (captures, coordinates, marks) was ported from the SVG viewer of neofanaro.io.

## Layout

+ `lua/Module_SGF.lua`: paste into `Module:SGF`. The parser, for any module to `require`; its API is in the file header and in `lua/Module_SGF__doc.wikitext`.
+ `lua/Module_GobanViewer.lua`: paste into `Module:GobanViewer`. One entry point, `main`. Parameters are in the file header and in `lua/Module_GobanViewer__doc.wikitext`.
+ `lua/Module_SGF__doc.wikitext`, `lua/Module_GobanViewer__doc.wikitext`: paste into `Module:SGF/doc` and `Module:GobanViewer/doc`.
+ `lua/template/Goban_viewer.wikitext`: the `{{Goban viewer}}` wrapper, documented by `Module:GobanViewer/doc`.
+ `lua/GobanViewer__styles.css`: paste into `Module:GobanViewer/styles.css`. Generated copy of `prototype/goban.css`; never edit.
+ `lua/test/`: `test.lua` runs `test_sgf.lua` and `test_viewer.lua` with a small mock of the `mw` library (`mw_mock.lua`). Run `luajit lua/test/test.lua` from the project root.
+ `data/`: the SGF records of the demo. `example_9x9.sgf` was made for the demo and is not a real game.
+ `prototype/`: standalone HTML.
  + `index.html`: viewer. Shows `article.html` in an iframe with draggable left and right handles and a theme button.
  + `article.html`: mock article with five boards. Generated, never edit.
  + `goban.css`: the real stylesheet.
  + `collapsible-shim.js`: stands in for core's `jquery.makeCollapsible`, with only the behaviour the module relies on. Nothing from it goes to the wiki.
  + `vector-stub.css`, `theme-toggle.js`: copied from `wikipedia_barchart`.
+ `tools/build_demo.lua`: runs the real module under luajit and writes `prototype/article.html` from `tools/article.template.html`, then copies the stylesheet to `lua/`. It also writes `drafts/Goban_viewer_demo.wikitext` from `tools/article.template.wikitext`: the same five boards as a wiki page, each a whole `{{Goban viewer}}` call with its record inside `<nowiki>`. Run it after any change to the module, the stylesheet, either template or `data/`.
+ `drafts/Goban_viewer_demo.wikitext`: the demo article, to paste into a user subpage. Generated, never edit.
+ `tools/preview_demo.lua`: previews the demo article on en.wiki without saving anything (see Checks).
+ `tools/check_css.sh`: sends the stylesheet to the en.wiki sanitizer and lists what it drops (see below).
+ `.github/workflows/pages.yml`: deploys `prototype/` to GitHub Pages on every push to `main`.

## How stepping works without a script

`jquery.makeCollapsible` is loaded by core on every page that has an element with the class `mw-collapsible`. Its "custom" variant hides or shows an element with `id="mw-customcollapsible-X"` whenever an element with the class `mw-customtoggle-X` is clicked. The module builds the whole game out of that:

+ Every stone that is not on the board for the whole game is a custom collapsible with its own id (`…-s12`). Stones that never change are drawn plainly.
+ Every position has its caption, a custom collapsible (`…-n12`): the buttons, the move number, who played where, the captures, the comment, and the marks of that move (the last-move ring, labels). Only the current caption is expanded.
+ A button is a custom toggler whose class list names exactly what differs between two positions: both captions, and every stone shown in one and not the other. The › of position 12 toggles caption 12, caption 13, the stone played at move 13 and any stones it captured. One click and the board is at position 13.
+ An element can carry several `mw-customtoggle-*` classes. Core looks up the togglers of each collapsible with `$( '.mw-customtoggle-X' )`, one collapsible at a time, so one click toggles all of them. This was checked in core's source (`resources/src/jquery/jquery.makeCollapsible.js`).
+ The # button toggles an empty collapsible, `gbv-flag`, placed before the board and the captions. The stylesheet reads its state with the `~` combinator to show or hide the move numbers, and to turn the last-move ring red while they are shown.
+ Every collapsible needs at least one toggler, or core adds a [hide] button to it. The tests check this for every board.
+ Collapsing adds the class `mw-collapsed` and sets `hidden="until-found"`. The stylesheet hides `.gbv .mw-collapsed` with `display: none`. That also gives the right first position before the script runs, and the only one without JavaScript, since the module writes `mw-collapsed` on everything that starts hidden. It also keeps the browser's find-in-page out of hidden captions. Core listens for `beforematch` and would expand a found caption by itself, leaving two captions shown.
+ Core sets `content: none !important` on `::before` of custom collapsibles, so the stylesheet never uses `::before` on stones or captions.
+ Without JavaScript (`html.client-nojs`) the buttons are hidden and the reader sees the position given by `move`.

## Board geometry

+ The board's font size is one intersection: everything inside is placed in whole `em`, so the board is a grid of absolutely positioned spans (lines, star points, stones, marks) with no measurements in the stylesheet.
+ The frame is a size container (`container-type: inline-size`) and the board's font size is `100 / columns` cqw, so the board fills its frame and shrinks with the column. Both are inline styles, because TemplateStyles rejects them (see below). A browser without container queries falls back to `font-size: 1.4em` from the stylesheet.
+ Coordinates take a margin of 0.8 intersection on the left and bottom. A cut side (`region`) draws its lines to the edge of the crop instead of a border.
+ The marks of a position are drawn inside its caption, which is outside the board, so the module gives them the board's font size and positions as well.
+ Default width: 1.4em per intersection (about 28em for 19×19). `max-width: 100%` keeps it in the column; under 640px floats are cancelled.

## What the sanitizers allow

Two sanitizers apply. They were probed on en.wiki in December 2026.

**TemplateStyles** (the stylesheet). `tools/check_css.sh` sends the stylesheet as a TemplateSandbox preview (`templatesandboxtitle`, `templatesandboxcontentmodel=sanitized-css`), which renders the `<templatestyles>` tag as if the page were saved and lists every error. A plain `action=parse` with `contentmodel=sanitized-css` reports only the last error of each kind, which hid most of the problems at first.

+ Rejected: `container-type` and the `container` shorthand, the `cqw` and `cqi` units, `@container`, custom property declarations, `var()` in `font-size`, `var()` in the `border-color` longhand, `:has()`, `:focus-visible`, `text-wrap`, `pointer-events`.
+ Accepted: `var()` in `color`, `background`, `outline` and the `border` shorthand; `vw`, `clamp()`, `min()`, `aspect-ratio`, `inset`, the `~` combinator, `[hidden]`, `radial-gradient()`, selectors on `html.client-nojs` and `html.skin-theme-*`, `!important`.

**The wikitext sanitizer** (the module's HTML).

+ Inline `style` attributes may use custom properties, `var()`, `cqw`, `calc()`, `container-type` and `aspect-ratio`. So what TemplateStyles rejects goes inline.
+ It strips the `hidden` attribute and escapes `__` in class names.
+ A newline in the module's output becomes a paragraph, so the HTML is written on one line.

## Size

The post-expand include size of a page is limited to 2,097,152 bytes, and a long game is the largest thing on its page.

+ The 7th Kisei game 7 (268 moves) is 206,466 bytes, about 770 bytes per move: one stone (about 120 bytes) and one caption with its two class lists. A test fails if it passes 10% of the limit (209,715 bytes).
+ The first version was 572 KB. It was cut by moving the marks into the captions instead of giving each mark its own collapsible, by having one # button instead of one per caption, by shortening ids (`g` + 4 hex digits, from a hash of the arguments), and by dropping wrappers and repeated classes.
+ « » buttons (`jump=10`) cost about 900 bytes per move: 413,036 bytes for the same game. That is why they are off by default.
+ Diagrams and figures are small: 4 to 16 KB in the demo.
+ On en.wiki (previewed with `tools/preview_demo.lua`, December 2026), the whole demo article, five boards with the Kisei game, used 248,093 bytes of post-expand include size (12% of the limit), 0.04 s of Lua time (of 10 s) and 3.3 MB of Lua memory (of 50 MB). The expensive parser function count was 5 of 500, one per board.

## Escaping

+ Every text from the record (names, comments, labels, the event) goes through `mw.text.nowiki`. A record cannot add wikitext, links or HTML.
+ The parameters `title`, `black`, `white`, `date`, `result` and `caption` are wikitext and pass through unchanged, so `black=[[Honinbo Shusaku]]` works.
+ Nothing from the arguments reaches a `style`, `id` or `class` attribute unvalidated: `width` must be a number with `em`, `px` or `%`, `id` letters and digits, `region` and `align` from fixed forms.

## Checks

+ `luajit lua/test/test.lua`: 3,354 checks. Besides the parser and the rules (captures, suicide, setup stones, passes), it simulates core's collapsible module on the generated HTML: it clicks through all 268 moves of the Kisei game forward and back, with jumps and in a mixed walk, and checks after each click that exactly one caption is shown and that the stones shown are the position of that move. It also checks unique ids, a toggler for every collapsible, and the size budget.
+ `sh tools/check_css.sh`: the stylesheet against the en.wiki sanitizer.
+ `luajit tools/preview_demo.lua`: the demo article on en.wiki's own parser and Scribunto, with nothing saved. A TemplateSandbox preview (`templatesandboxtitle=Module:GobanViewer`, `templatesandboxcontentmodel=Scribunto`) runs the page as if the module held the text sent along. It stands in for one page only, so `Module:SGF` is inlined into the module text, the boards call `#invoke` instead of the template, and the stylesheet page is reported missing (expected). It prints the limit report and any other error, and writes `sandbox/preview/page.html`: the parser's HTML with the prototype's stylesheet and shim. That page was clicked through in the browser like the prototype, with the same results.
+ What the wiki parser changed in the module's HTML: it drops `aria-disabled` (not on the sanitizer's list, so the module no longer writes it) and keeps everything else (inline `container-type` and `cqw`, `role`, `aria-label`, `aria-hidden`, `title`, the toggler classes). With the stylesheet page present, the `<style>` tag goes straight before the board, with no empty paragraph.
+ In a browser: the demo was clicked through in headless Chromium (Playwright): stepping, Enter on a focused button, the # button, light and dark themes, a 400px viewport. No console warnings from the shim.

## Known limits

+ Focus is lost after a click. The button clicked lives in the caption that just collapsed, so a keyboard user has to Tab again to reach the new caption's button.
+ Core sets `aria-expanded="true"` on every custom toggler and never updates it, which is meaningless for these buttons.
+ Two boards made from identical calls on one page get the same ids, and their buttons would drive both. The `id` parameter tells them apart.
+ Only the main line of a record is shown: no variations.
+ Not saved on a wiki yet. The modules ran on en.wiki's Scribunto in a preview, but the real `makeCollapsible` has only been stood in for by the shim.

## Next steps

+ Save the pages (see the README) and open the demo article, to click through it with the real collapsible module.
+ Variations could be extra captions with their own togglers, at the cost of size.
