# wikipedia_goban

A Go board for Wikipedia as two Lua modules (Scribunto) plus TemplateStyles: `Module:SGF` reads a game record, `Module:GobanViewer` draws it, either as a viewer that steps through the moves or as a fixed diagram. No image, no SVG, and no JavaScript of its own; an optional gadget adds the arrow keys. It copies the look and the buttons of neofanaro.io's viewer in its dark theme: plain stones on kaya.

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
+ `lua/Gadget-GobanViewer.js`: the optional arrow keys, for `MediaWiki:Gadget-GobanViewer.js` or a user script. Generated copy of `prototype/goban-keys.js`; never edit.
+ `lua/test/`: `test.lua` runs `test_sgf.lua` and `test_viewer.lua` with a small mock of the `mw` library (`mw_mock.lua`). Run `luajit lua/test/test.lua` from the project root.
+ `data/`: the SGF records of the demo. `example_9x9.sgf` was made for the demo and is not a real game.
+ `prototype/`: standalone HTML.
  + `index.html`: viewer. Shows `article.html` in an iframe with draggable left and right handles and a theme button.
  + `article.html`: mock article with five boards. Generated, never edit.
  + `goban.css`: the real stylesheet.
  + `collapsible-shim.js`: stands in for core's `jquery.makeCollapsible`, with only the behaviour the module relies on. Nothing from it goes to the wiki.
  + `goban-keys.js`: the arrow keys (see below). The demo loads it.
  + `vector-stub.css`, `theme-toggle.js`: copied from `wikipedia_barchart`. The theme button sets the class on `<html>` that Vector 2022 sets (`skin-theme-clientpref-os`, `-day`, `-night`), so the stylesheet's dark-theme rules work in the prototype as on the wiki.
+ `tools/build_demo.lua`: runs the real module under luajit and writes `prototype/article.html` from `tools/article.template.html`, then copies the stylesheet and the key script to `lua/`. It also writes `drafts/Goban_viewer_demo.wikitext` from `tools/article.template.wikitext`: the same five boards as a wiki page, each a whole `{{Goban viewer}}` call with its record inside `<nowiki>`. Run it after any change to the module, the stylesheet, either template or `data/`.
+ `drafts/Goban_viewer_demo.wikitext`: the demo article, to paste into a user subpage. Generated, never edit.
+ `tools/preview_demo.lua`: previews the demo article on en.wiki without saving anything (see Checks).
+ `tools/publish_wiki.lua`: compares the wiki pages with their files, and saves them (see Publishing).
+ `tools/wikiapi.lua`: what the two wiki tools share: a JSON reader and API calls through curl.
+ `tools/check_css.sh`: sends the stylesheet to the en.wiki sanitizer and lists what it drops (see below).
+ `.github/workflows/pages.yml`: deploys `prototype/` to GitHub Pages on every push to `main`.

## How stepping works without a script

`jquery.makeCollapsible` is loaded by core on every page that has an element with the class `mw-collapsible`. Its "custom" variant hides or shows an element with `id="mw-customcollapsible-X"` whenever an element with the class `mw-customtoggle-X` is clicked. The module builds the whole game out of that:

+ Every stone that is not on the board for the whole game is a custom collapsible with its own id (`…-s12`). Stones that never change are drawn plainly.
+ Every position has its caption, a custom collapsible (`…-n12`): the bar of buttons with the move number, who played where, the captures, the comment, and the marks of that move (the last-move ring, labels). Only the current caption is expanded.
+ A button is a custom toggler whose class list names exactly what differs between two positions: both captions, and every stone shown in one and not the other. The › of position 12 toggles caption 12, caption 13, the stone played at move 13 and any stones it captured. One click and the board is at position 13. ⏮ « » ⏭ are the same, between position 12 and the first, the one 10 moves back or on, and the last.
+ A button is an empty span with a class for its kind (`gbv-first`, `gbv-back`, `gbv-prev`, `gbv-next`, `gbv-fwd`, `gbv-last`); the stylesheet draws its icon with borders (triangles of 8 by 10 pixels, bars of 2 by 10), and its `title` is its name for screen readers. One that cannot be used (‹ at the start) is a plain span with `gbv-off`.
+ A caption takes no box of its own (`display: contents`): its bar, status and comment are rows of the frame, after the board, and the stylesheet orders them around the one # button (`order`), which is outside the captions: bar, #, status, comment, as in the reference viewer.
+ An element can carry several `mw-customtoggle-*` classes. Core looks up the togglers of each collapsible with `$( '.mw-customtoggle-X' )`, one collapsible at a time, so one click toggles all of them. This was checked in core's source (`resources/src/jquery/jquery.makeCollapsible.js`).
+ The # button toggles an empty collapsible, `gbv-flag`, placed before the board and the captions. The stylesheet reads its state with the `~` combinator to show or hide the move numbers, and to hide the last-move ring while they are shown: the number marks the last move, as in the reference. A mark of the record on the last move also takes the ring's place.
+ Every collapsible needs at least one toggler, or core adds a [hide] button to it. The tests check this for every board.
+ Collapsing adds the class `mw-collapsed` and sets `hidden="until-found"`. The stylesheet hides `.gbv .mw-collapsed` with `display: none`. That also gives the right first position before the script runs, and the only one without JavaScript, since the module writes `mw-collapsed` on everything that starts hidden. It also keeps the browser's find-in-page out of hidden captions. Core listens for `beforematch` and would expand a found caption by itself, leaving two captions shown.
+ Core sets `content: none !important` on `::before` of custom collapsibles, so the stylesheet never uses `::before` on stones or captions.
+ Without JavaScript (`html.client-nojs`) the buttons are hidden and the reader sees the position given by `move`.

## Arrow keys (optional)

+ Core gives a custom toggler `tabindex="0"`, and handles Enter and Space on it, but no other key, and moves no focus. The button used lives in the caption that has just been hidden, so without help the focus is lost after every step.
+ `prototype/goban-keys.js`, a short ES5 script, adds both, as the reference viewer does: once a button has been clicked (or has the focus), ← and → click the ‹ or › of the caption shown, and after every click, Enter or Space on a button of the bar, the focus moves to the same button of the new caption (else to ‹ or ›). With Shift, ← and → move ten moves: they click « or » where the viewer has them (by `jump` moves, ten by default), else ‹ or › ten times, or up to the end, since core toggles synchronously. Arrow keys elsewhere on the page are left alone, and so is an arrow with Ctrl, Alt or Cmd.
+ The browser draws its focus ring around the button the script focuses, even after a click of the mouse (Chromium counts a focus moved by a script after a key as keyboard focus). TemplateStyles rejects `:focus-visible`, so the script does the browser's work: a click of the mouse (`detail > 0`) marks the viewer `gbv-mouse`, under which the stylesheet sets `outline: none` on focused buttons, and the Tab key takes the mark away, so that someone moving with the keyboard sees the ring. Without the script no ring shows after a click: the button clicked is hidden at once.
+ Core stops clicks on its togglers from bubbling (`stopPropagation`) and handles Enter and Space without a click, so the script listens on the capture phase and moves the focus once core is done (`setTimeout`).
+ A wiki runs no script for readers but its gadgets: on en.wiki that takes an interface administrator (the page `MediaWiki:Gadget-GobanViewer.js` and a line in `MediaWiki:Gadgets-definition`, e.g. `* GobanViewer[ResourceLoader|default]|GobanViewer.js`). Anyone can use it as a user script: save it as a user subpage and load it from `common.js` with `mw.loader.load`. Without it, everything but the arrow keys works.

## Board geometry

+ The board's font size is one intersection (a tile): everything inside is placed in whole `em`, so the board is a grid of absolutely positioned spans (lines, star points, stones, marks). The module gives a line only its tile (`top:3em`); the stylesheet draws it from end to end of the grid.
+ The tile is a whole number of pixels, so that nothing is placed on a fraction of a pixel. The viewer (`.gbv`) is a size container, and the module sets on it `--t: round(down, Xcqw, 1px)`, X = 100 divided by the width of the wood in tiles; the board and the marks of the captions take `font-size: var(--t)`. These are inline styles, because TemplateStyles rejects `container-type`, `cqw`, custom properties and `var()` in `font-size` (see below). A browser without `round()` (Chrome before 125) draws the board at the size of the text.
+ Before, the tile was a fraction of a pixel (17.64 px), so each line, star point and stone was rounded to pixels on its own, and lines of 1px sat half a pixel off the centre of the stones: the misplacement that showed at some intersections.
+ Now everything is centred on the same pixel. Let h = `round(down, 0.5em, 1px)`. A line is 1px at h from the corner of its tile; a stone, star point or ring is 2R + 1px across with R = `round(x - 0.5px, 1px)`, at h − R: its centre is h + 0.5px, the centre of the line, whether the tile is odd or even. Sizes: stones 0.92 of a tile, star points 0.18, the last-move ring 0.36, as in the reference.
+ The edge of the board is T = `clamp(2px, round(down, 0.086em, 1px), 9px)` thick: the reference's 2.75/32 of a tile rounded down, and at least 2px, so 2px on a tile under 35px (the reference's is 2.2px on the default tile of 26px), 3px up to 46px, 4px up to 58px. It covers the pixel where the other lines end, and grows outwards from it: I = `round(down, (T - 1px) / 2, 1px)` inside, O = `round(up, (T - 1px) / 2, 1px)` outside, which the module tells by a class per side (`gbv-et`, `gbv-eb`, `gbv-el`, `gbv-er`); it runs O beyond the lines across it, so the corners are square, and a stone on the edge stays centred on its line. Until December 2026 it was the nearest odd number of pixels, at least 3px, centred on that pixel: 3px on the default board, made thinner. Checked on the five boards and on tiles from 15 to 119px, at one and two pixels per px.
+ No half pixels: Chromium draws boxes on whole CSS pixels even on a screen of two pixels per px (a 0.5px line is drawn 1px; only shadows and transforms go finer), so lines of half a pixel would put the stones half a pixel off again.
+ The reference draws its lines 1/32 of a cell wide in `#1a1208`, which at the default size (a tile of 26 to 33px) is about a whole pixel at full ink: here, a whole pixel of `#1a1208`. (At the old size, a tile of 17px, the reference's lines were half a pixel at half ink, and the lines here were `#6b4f2d`.) The module writes the edge lines last, so they are drawn over the ends of the others.
+ The wood (the board's padding) is 0.125 tile around the grid, so 0.625 tile from the outer lines, as in the reference (20 px for a cell of 32); a cut side (`region`) has 0.625 tile more, as its lines run on half a tile to the edge of the crop. The module marks the cut sides with the classes `gbv-cutl`, `gbv-cutr`, `gbv-cutt`, `gbv-cutb` (not `gbv-cr`: that is the circle mark), and the padding is rounded down to whole pixels too.
+ Coordinates (`coords=yes`, off by default) take one whole tile on the left and at the bottom.
+ The marks of a position are drawn inside its caption, which is outside the board, so the module gives them the board's font size and positions as well. Their origin is the frame's, which is as wide as the board (`width: fit-content`; the rows under it take `width: 0; min-width: 100%`, so as not to widen it), and the stylesheet moves them by the wood (`translate`, rounded the same way).
+ Default width: 2.1em per tile of wood (about 40em for 19×19, a tile of 26px in Vector's text, close to the reference's 27). It was 1.4em, and made 1.5 times larger in December 2026. `max-width: 100%` keeps it in the column; under 960px floats are cancelled (640px at the old size), so that a floated 19×19 keeps about 300px of text beside it. `width` (or `size`) takes em, px (a plain number is px) or %; since the tile is rounded down, the board can be a few pixels narrower than the viewer, and is centred in it.

## The look

+ The reference is neofanaro.io's viewer in its dark theme: a picture of kaya wood, with plain stones (black `#161616`; white `#f5f5f5` with a rim of `#161616`, 1/32 of a cell). TemplateStyles allows no `url()` but to upload.wikimedia.org, and the picture cannot go to Commons without a known source and licence, so the wood is gradients sampled from it: a linear gradient of the wood's colour across the board, low repeating gradients for the grain (periods of 7, 11, 23 and 41 px, so that they do not line up), soft radial blotches. The stones are plain colours, the white rim `clamp(1px, round(0.031em, 1px), 3px)`. (The kaya theme's slate and shell stones were radial gradients until December 2026.)
+ The board has rounded corners (0.25rem). Above it, the title, the players and the facts are in the size of the article's text (111% of the viewer's 90%), 0.4em apart. The players are a grid of two columns, a stone and the name in bold, black first. The facts line gives the date, komi, result and the length of the game.
+ The players' stones, and those of the capture counter, have a rim inside them as the reference draws them: white on the black stone, `#161616` on the white one, 1px where the stone is the colour of the page and half a pixel where it stands out (light theme: black 0.5px, white 1px; dark theme: black 1px, white 0.5px). With the same rim in both themes, the dark rim of the white stone was lost on a dark page and the stone looked smaller. The rim is an inset `box-shadow`, not a border: Chromium draws a border under a pixel as one device pixel, a whole px on a screen of one pixel per px. The dark theme is read from Vector's and Minerva's classes on `<html>`: `skin-theme-clientpref-night`, or `skin-theme-clientpref-os` with `prefers-color-scheme: dark`; print stays light.
+ The buttons are those of the reference: 2rem square (narrower on a narrow board), rounded, the page's colour, a hover and an active background from Codex tokens, 40% opacity when off. Pass and Reset are left out: there is no playing on the board without a script.

## What the sanitizers allow

Two sanitizers apply. They were probed on en.wiki in December 2026.

**TemplateStyles** (the stylesheet). `tools/check_css.sh` sends the stylesheet as a TemplateSandbox preview (`templatesandboxtitle`, `templatesandboxcontentmodel=sanitized-css`), which renders the `<templatestyles>` tag as if the page were saved and lists every error. A plain `action=parse` with `contentmodel=sanitized-css` reports only the last error of each kind, which hid most of the problems at first.

+ Rejected: `container-type` and the `container` shorthand, the `cqw` and `cqi` units, `@container`, custom property declarations, `var()` in `font-size`, `var()` in the `border-color` longhand, `:has()`, `:focus-visible`, `text-wrap`, `pointer-events`, gradient colour stops with two positions (`#000 0 1px`), `url()` to any host but upload.wikimedia.org.
+ Accepted: `var()` in `color`, `background`, `outline` and the `border` shorthand; `vw`, `clamp()`, `min()`, `round()` (also inside `calc()` and `translate()`), `aspect-ratio`, `inset`, the `~` combinator, `:not()`, `[hidden]`, `radial-gradient()`, `repeating-linear-gradient()`, several background layers, `width: fit-content`, `display: contents`, `order`, `gap`, grids, `@media (min-resolution: 2dppx)` and `@media screen and (prefers-color-scheme: dark)`, selectors on `html.client-nojs` and `html.skin-theme-*`, `!important`. A declaration may be repeated as a fallback (a plain one before one with `round()`).

**The wikitext sanitizer** (the module's HTML).

+ Inline `style` attributes may use custom properties, `var()`, `cqw`, `calc()`, `round()`, `container-type` and `aspect-ratio`. So what TemplateStyles rejects goes inline.
+ It strips the `hidden` attribute and escapes `__` in class names.
+ A newline in the module's output becomes a paragraph, so the HTML is written on one line.

## Size

The post-expand include size of a page is limited to 2,097,152 bytes, and a long game is the largest thing on its page.

+ The 7th Kisei game 7 (268 moves) is 206,469 bytes, about 770 bytes per move: one stone (about 120 bytes) and one caption with its two class lists. A test fails if it passes 10% of the limit (209,715 bytes). Through `{{Goban viewer}}` a board counts twice, since the post-expand include size counts each level of nesting: the `#invoke` output, then the template's expansion that holds it. So the Kisei game takes 412,938 bytes, 20% of the limit, and three long games fit on a page. A direct `#invoke` counts once. The move number between the arrows is a plain `<b>`, which is 22 bytes shorter than a span with a class: 5.9 KB on this game.
+ The first version was 572 KB. It was cut by moving the marks into the captions instead of giving each mark its own collapsible, by having one # button instead of one per caption, by shortening ids (`g` + 4 hex digits, from a hash of the arguments), and by dropping wrappers and repeated classes.
+ « » buttons (`jump=10`) cost about 900 bytes per move: 416,494 bytes for the same game. ⏮ ⏭ cost more: each lists every stone that differs from the first or the last position, so their size grows with the square of the game's length (about 900 KB more for this game). No other way was found: a toggler can only name collapsibles, and core has no "show this, hide the others".
+ So the module spends a budget: a board gets ⏮ ⏭ and « » while it stays under 200,000 bytes, else only « », else neither. The Kisei game (206 KB with ‹ › alone) gets neither; the problem (11 moves) and the 9×9 game (17 moves) of the demo get all of them, at 25 and 38 KB. `jump=N` keeps « » whatever their size; `jump=no` leaves them out.
+ Diagrams and figures are small: 4 to 16 KB in the demo.
+ On en.wiki (December 2026), the saved demo article, five boards with the Kisei game, uses 558,714 bytes of post-expand include size (27% of the limit), 0.08 to 0.12 s of Lua time (of 10 s) and 3.4 MB of Lua memory (of 50 MB). The expensive parser function count is 5 of 500, one per board. The first previews called `#invoke` directly and saw half the size; `tools/preview_demo.lua` now keeps the template calls and gives the same figure as the saved page.

## Escaping

+ Every text from the record (names, comments, labels, the event) goes through `mw.text.nowiki`. A record cannot add wikitext, links or HTML.
+ The parameters `title`, `black`, `white`, `date`, `result` and `caption` are wikitext and pass through unchanged, so `black=[[Honinbo Shusaku]]` works.
+ Nothing from the arguments reaches a `style`, `id` or `class` attribute unvalidated: `width` must be a number with `em`, `px` or `%`, `id` letters and digits, `region` and `align` from fixed forms.

## Checks

+ `luajit lua/test/test.lua`: 3,461 checks. Besides the parser and the rules (captures, suicide, setup stones, passes), it simulates core's collapsible module on the generated HTML: it clicks through all 268 moves of the Kisei game forward and back, with jumps and in a mixed walk, and walks the 9×9 game with every button, and checks after each click that exactly one caption is shown and that the stones shown are the position of that move. It also checks unique ids, a toggler for every collapsible, and the size budget.
+ `sh tools/check_css.sh`: the stylesheet against the en.wiki sanitizer.
+ `luajit tools/preview_demo.lua`: the demo article on en.wiki's own parser and Scribunto, with nothing saved. A TemplateSandbox preview (`templatesandboxtitle=Module:GobanViewer`, `templatesandboxcontentmodel=Scribunto`) runs the page as if the module held the text sent along. It stands in for one page only, so `Module:SGF` is inlined into the module text. The boards keep their template calls: the saved template's `#invoke` reaches the text sent along, so the size is counted as in an article. The stylesheet is the saved one. It prints the limit report and any other error, and writes `sandbox/preview/page.html`: the parser's HTML with the prototype's stylesheet and shim. That page was clicked through in the browser like the prototype, with the same results.
+ What the wiki parser changed in the module's HTML: it drops `aria-disabled` (not on the sanitizer's list, so the module no longer writes it) and keeps everything else (inline `container-type`, `cqw`, the custom property `--t` and `round()`, `role`, `aria-label`, `aria-hidden`, `title`, the toggler classes). With the stylesheet page present, the `<style>` tag goes straight before the board, with no empty paragraph.
+ In a browser: the demo was clicked through in headless Chromium (Playwright): stepping, every button, the arrow keys, Enter on a focused button, the # button, light and dark themes, a 400px viewport. No console warnings from the shim. A script measured every stone, star point and last-move ring of the five boards, at one and two pixels per px: each on whole pixels from the board's corner and centred on its lines.
+ With the real `jquery.makeCollapsible` (December 2026): the saved demo page on en.wiki was loaded in headless Chromium, its boards replaced with the new output, stylesheet and key script, and `wikipage.content` fired so that core made them. Core made 598 collapsibles and added no [hide] link; stepping, the arrow keys, Enter, the # button and ⏮ « » ⏭ worked, with no errors on the page.

## Publishing

+ `luajit tools/publish_wiki.lua` reads every page from en.wiki and compares it with its file (trailing white space aside, which MediaWiki drops on save): same, missing, or how many lines differ, with a copy of the live text in `sandbox/publish/live/` to diff, and who made the last edit. No login, nothing saved.
+ `--save` logs in with a bot password (Special:BotPasswords; grants "Edit existing pages", "Create, edit, and move pages", and "Edit your user CSS/JSON/JavaScript" for `--keys`) and saves the pages that differ, in the order of the README table, then logs out. Edits are made with `basetimestamp` and `starttimestamp`, so an edit made meanwhile is a conflict rather than overwritten; `nocreate` or `createonly` as the comparison found the page.
+ After saving, it purges the pages of the list it did not edit (anonymously: a purge needs no login). A page keeps the copy the wiki rendered with the old module and stylesheet until it is edited or purged: when only the stylesheet and the module changed, the demo page looked unchanged.
+ It refuses when the files have uncommitted changes or the commit is not pushed (the edit summary names the commit), and when someone else made the last edit of a page that would change, until that edit has been checked and `--force` given.
+ The password is read from the macOS Keychain (`security add-generic-password -s wikipedia_goban -a 'NAME@BOTNAME' -w`) or from `WIKI_BOT_USER` and `WIKI_BOT_PASSWORD`, and goes to curl on its standard input: it is in no command line and no file. The cookie jar is created private in `sandbox/publish/` and deleted after the logout.
+ `--keys`: saves the key script as `User:NAME/GobanViewer.js` and appends the `mw.loader.load` line to `User:NAME/common.js` if it is not there. A gadget needs an interface administrator; a user script does not.
+ The first comparison caught an edit by someone else: Jonesey95 had created `Module:GobanViewer/doc` as a stub with `{{Module rating|alpha}}` and `{{uncategorized}}`, since every template needs a category. Both doc pages now have the rating and a category in `<includeonly>` (`Category:Goban templates` for the viewer, which reaches the template page through the shared doc; `Category:Go (game) templates` for the parser), and the viewer's doc has `{{Uses TemplateStyles}}`. Checked with the parse API: no errors, and the expected categories on `Module:GobanViewer`, `Template:Goban viewer` and `Module:SGF`.
+ First save with the tool: seven edits on 2 December 2026 (the new doc page of `Module:SGF`, the stylesheet, the module, its doc, the demo page, the user script and the line in `common.js`). The saved demo page parses with five boards and no errors.

## Known limits

+ Without the key script, focus is lost after a step: the button used lives in the caption that has just collapsed, so a keyboard user has to Tab again.
+ Core sets `aria-expanded="true"` on every custom toggler and never updates it, which is meaningless for these buttons.
+ Two boards made from identical calls on one page get the same ids, and their buttons would drive both. The `id` parameter tells them apart.
+ Only the main line of a record is shown: no variations.
+ ⏮ ⏭ and « » only on records short enough (see Size).

## Next steps

+ The gadget, if an interface administrator agrees; until then the arrow keys are a user script. (The pages themselves are saved with `luajit tools/publish_wiki.lua --save --keys` after each pushed change.)
+ Variations could be extra captions with their own togglers, at the cost of size.
