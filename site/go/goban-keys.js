/*
 * Arrow keys for Module:GobanViewer, and play from its board. Optional: the viewer works without it (clicks,
 * and Tab, Enter and Space on the buttons). On a wiki it is a gadget (MediaWiki:Gadget-GobanViewer.js) or a user
 * script; see README.md. The play is described at the second part of the file.
 *
 * Once a button of a viewer has been clicked, or has the focus, the left and right arrow keys step
 * back and forth: they click the ‹ or › of the caption shown. With Shift they move ten moves: they
 * click « or » if the viewer has them (long games do not), else ‹ or › ten times, or up to the end.
 * After every click on a button of the bar, or Enter or Space on it, the focus moves to the same
 * button of the new caption: the button used lives in the caption that has just been hidden. So the
 * keys keep working.
 *
 * The browser draws its focus ring around a button focused that way. After a click with the mouse the
 * viewer gets the class gbv-mouse, under which the stylesheet draws no ring; the Tab key takes it away,
 * so that someone moving with the keyboard sees where the focus is.
 *
 * MediaWiki's collapsible module stops clicks on its togglers from bubbling, handles Enter and Space
 * itself (without a click), and moves no focus: both listeners are on the capture phase, and the focus
 * moves once the module has handled the event. Its toggling is synchronous, so ten clicks in a row
 * step ten moves.
 * ES5, as gadgets are by default.
 */
( function () {
	if ( typeof document === 'undefined' ) {
		return; // in node, for the tests of the rules below
	}
	var KINDS = [ 'first', 'back', 'prev', 'next', 'fwd', 'last' ];
	var JUMP = 10; // moves for Shift and an arrow, where there is no « or »

	function kindOf( button ) {
		for ( var i = 0; i < KINDS.length; i++ ) {
			if ( button.classList.contains( 'gbv-' + KINDS[ i ] ) ) {
				return KINDS[ i ];
			}
		}
		return null;
	}

	function shown( frame ) {
		return frame.querySelector( '.gbv-nav:not(.mw-collapsed)' );
	}

	// once the event has been handled: the same kind of button in the caption shown, else ‹ or ›
	function refocusLater( button ) {
		var frame = button.closest( '.gbv-frame' );
		var kind = kindOf( button );
		if ( !frame || !kind || !button.closest( '.gbv-bar' ) ) {
			return;
		}
		setTimeout( function () {
			var nav = shown( frame );
			var next = nav && ( nav.querySelector( '.gbv-' + kind + ':not(.gbv-off)' ) ||
				nav.querySelector( '.gbv-prev:not(.gbv-off), .gbv-next:not(.gbv-off)' ) );
			if ( next ) {
				next.focus();
			}
		}, 0 );
	}

	// the button of that kind in the caption shown, if it is on
	function live( frame, kind ) {
		var nav = shown( frame );
		var button = nav && nav.querySelector( '.gbv-' + kind );
		return button && !button.classList.contains( 'gbv-off' ) ? button : null;
	}

	// a press of the mouse (or a finger) in the viewer: no focus ring until the Tab key is used
	document.addEventListener( 'pointerdown', function ( e ) {
		var frame = e.target.closest && e.target.closest( '.gbv-frame' );
		if ( frame ) {
			frame.classList.add( 'gbv-mouse' );
		}
	}, true );

	document.addEventListener( 'click', function ( e ) {
		var button = e.target.closest && e.target.closest( '.gbv-btn' );
		if ( !button ) {
			return;
		}
		var frame = button.closest( '.gbv-frame' );
		if ( frame && e.detail > 0 ) { // a click of the mouse (or a tap), not one from a key
			frame.classList.add( 'gbv-mouse' );
		}
		if ( e.isTrusted ) { // not a click made by the autoplay (below), which must not move the focus or the page
			refocusLater( button );
		}
	}, true );

	document.addEventListener( 'keydown', function ( e ) {
		if ( e.key === 'Tab' ) {
			var marked = document.querySelectorAll( '.gbv-mouse' );
			for ( var i = 0; i < marked.length; i++ ) {
				marked[ i ].classList.remove( 'gbv-mouse' );
			}
		}
		var button = e.target.closest && e.target.closest( '.gbv-btn' );
		if ( !button ) {
			return;
		}
		if ( e.key === 'Enter' || e.key === ' ' ) {
			refocusLater( button );
			return;
		}
		if ( ( e.key !== 'ArrowLeft' && e.key !== 'ArrowRight' ) || e.altKey || e.ctrlKey || e.metaKey ) {
			return;
		}
		var frame = button.closest( '.gbv-frame' );
		if ( !frame || !shown( frame ) ) {
			return;
		}
		e.preventDefault();
		frame.classList.add( 'gbv-mouse' );
		var back = e.key === 'ArrowLeft';
		var step = back ? 'prev' : 'next';
		var jump = e.shiftKey && live( frame, back ? 'back' : 'fwd' );
		if ( jump ) {
			jump.click();
			return;
		}
		for ( var n = e.shiftKey ? JUMP : 1; n > 0; n-- ) {
			var one = live( frame, step );
			if ( !one ) {
				break;
			}
			one.click();
		}
	}, true );
}() );

/*
 * Play: click a point of the board to play there, from the position shown, with the rules of Go: the stones
 * left without a liberty are taken, a move that would leave its own stones without one is not allowed
 * (suicide), nor one that takes back a single stone at once (ko). The turns alternate, a Pass button (in the second row,
 * with the # button) passes, a faint stone under the pointer shows where the next one would go, and the loop arrow next to it
 * (always there, on once the reader has played), a button of the viewer, an arrow key or Escape goes back to the record.
 *
 * What it reads from the page, written by Module:GobanViewer: on the grid, data-go="cols rows c0 r0 m" (the
 * size of the board, the first column and row drawn, a part of the board being possibly shown, and the margin of
 * the coordinates, at the left); the stones shown, from their left and top (in tiles); who plays next, from the
 * caption shown: its data-pl, else the other colour of its ring of the last move (on a fixed board, the grid's
 * data-pl). The stones played are drawn in a layer over the grid, with the viewer's own classes (gbv-b, gbv-w,
 * gbv-lmb, gbv-lmw), while those of the record are hidden.
 */
( function () {
	// the rules, on a board of cols x rows points (index r * cols + c), each 'B', 'W' or nothing
	var GO = {
		neighbours: function ( cols, rows, i ) {
			var c = i % cols, r = ( i - c ) / cols, out = [];
			if ( c > 0 ) {
				out.push( i - 1 );
			}
			if ( c < cols - 1 ) {
				out.push( i + 1 );
			}
			if ( r > 0 ) {
				out.push( i - cols );
			}
			if ( r < rows - 1 ) {
				out.push( i + cols );
			}
			return out;
		},
		// the stones of the group at i, and its liberties
		group: function ( b, cols, rows, i ) {
			var color = b[ i ], stones = [ i ], seen = {}, libs = {}, n = 0, k, j, nb;
			seen[ i ] = true;
			for ( k = 0; k < stones.length; k++ ) {
				nb = GO.neighbours( cols, rows, stones[ k ] );
				for ( j = 0; j < nb.length; j++ ) {
					if ( !b[ nb[ j ] ] ) {
						if ( !libs[ nb[ j ] ] ) {
							libs[ nb[ j ] ] = true;
							n++;
						}
					} else if ( b[ nb[ j ] ] === color && !seen[ nb[ j ] ] ) {
						seen[ nb[ j ] ] = true;
						stones.push( nb[ j ] );
					}
				}
			}
			return { stones: stones, libs: n };
		},
		// a stone of `color` at i: { b, taken (the points taken), ko (the point that cannot be taken back at
		// once, or -1) }, or null when the move is not allowed
		play: function ( b, cols, rows, color, i, ko ) {
			if ( b[ i ] || i === ko ) {
				return null;
			}
			var nb = b.slice(), taken = [], near = GO.neighbours( cols, rows, i ), j, g, mine;
			nb[ i ] = color;
			for ( j = 0; j < near.length; j++ ) {
				if ( nb[ near[ j ] ] && nb[ near[ j ] ] !== color ) {
					g = GO.group( nb, cols, rows, near[ j ] );
					if ( !g.libs ) {
						g.stones.forEach( function ( q ) {
							nb[ q ] = undefined;
							taken.push( q );
						} );
					}
				}
			}
			mine = GO.group( nb, cols, rows, i );
			if ( !mine.libs ) {
				return null;
			}
			return { b: nb, taken: taken, ko: taken.length === 1 && mine.stones.length === 1 && mine.libs === 1 ? taken[ 0 ] : -1 };
		}
	};
	if ( typeof module !== 'undefined' && module.exports ) {
		module.exports = GO;
	}
	if ( typeof document === 'undefined' ) {
		return;
	}

	var css = document.createElement( 'style' );
	css.textContent =
		'.gpl-on .gbv-grid>.gbv-b,.gpl-on .gbv-grid>.gbv-w,.gpl-on .gbv-nav>.gbv-lmb,.gpl-on .gbv-nav>.gbv-lmw,.gpl-on .gbv-nav>.gbv-k{visibility:hidden}' +
		'.gpl-layer{position:absolute;left:0;top:0;width:100%;height:100%;pointer-events:none}' +
		'.gbv-grid[data-go]{cursor:pointer}' +
		'.gpl-ghost{opacity:.45;pointer-events:none}' +
		'.gpl-msg{margin:.4em 0;text-align:center;font-size:.9rem}' +
		'.gpl-msg button{margin-left:.6em;font:inherit;cursor:pointer}' +
		// the Pass button and the loop arrow back to the record, in the second row: buttons like those of the bar (.gbv-btn), with
		// no frame; the arrow is off (gbv-off) until the play has left the record
		'.gpl-back,.gpl-pass{padding:0;border:0;background:none;font-family:inherit}' +
		'.gpl-back svg{width:1.1rem;height:1.1rem}' +
		'.gpl-back path{fill:none;stroke:currentColor;stroke-width:2.6;stroke-linecap:round}' +
		'.gpl-back path+path{fill:currentColor;stroke:none}';
	document.head.appendChild( css );

	var active = [];
	function name( color ) {
		return color === 'B' ? 'Black' : 'White';
	}
	// the button back to the record: a loop arrow (an open circle, clockwise), drawn in SVG
	function backButton( onclick ) {
		var NS = 'http://www.w3.org/2000/svg', b = document.createElement( 'button' ), svg = document.createElementNS( NS, 'svg' ), arc, head;
		b.type = 'button';
		b.className = 'gbv-btn gpl-back gbv-off';
		b.disabled = true;
		b.title = 'Back to the record';
		b.setAttribute( 'aria-label', 'Back to the record' );
		svg.setAttribute( 'viewBox', '0 0 24 24' );
		svg.setAttribute( 'aria-hidden', 'true' );
		arc = document.createElementNS( NS, 'path' );
		arc.setAttribute( 'd', 'M18.06 8.5A7 7 0 1 1 12 5' );
		head = document.createElementNS( NS, 'path' );
		head.setAttribute( 'd', 'M11 1.6L15.6 5 11 8.4Z' );
		svg.appendChild( arc );
		svg.appendChild( head );
		b.appendChild( svg );
		b.onclick = onclick;
		return b;
	}
	var LETTERS = 'ABCDEFGHJKLMNOPQRST';
	// says to the tree of history=yes (below) what the reader played: the move, the side (l: White, d: Black) and the position
	function say( S, side, label ) {
		var st = S.st, e = document.createEvent( 'CustomEvent' );
		e.initCustomEvent( 'gbvtree:play', true, false, { label: label, side: side, snap: {
			b: st.b.slice(), turn: st.turn, ko: st.ko, caps: { B: st.caps.B, W: st.caps.W }, last: st.last, passes: st.passes
		} } );
		S.box.dispatchEvent( e );
	}
	function el( tag, cls, parent ) {
		var e = document.createElement( tag );
		e.className = cls;
		if ( parent ) {
			parent.appendChild( e );
		}
		return e;
	}
	function boardOf( grid ) {
		if ( grid.__gpl !== undefined ) {
			return grid.__gpl;
		}
		var d = ( grid.getAttribute( 'data-go' ) || '' ).split( ' ' ).map( Number );
		grid.__gpl = d.length === 5 ? {
			grid: grid, box: grid.closest( '.gbv' ), frame: grid.closest( '.gbv-frame' ), cols: d[ 0 ], rows: d[ 1 ], c0: d[ 2 ], r0: d[ 3 ], m: d[ 4 ],
			w: parseFloat( grid.style.width ), h: parseFloat( grid.style.height ), layer: null, ghost: null
		} : null;
		return grid.__gpl;
	}
	// the position shown by the record, and who plays next
	function read( S ) {
		var b = [], nav = S.frame.querySelector( '.gbv-nav:not(.mw-collapsed)' ), turn;
		Array.prototype.forEach.call( S.grid.querySelectorAll( ':scope > .gbv-b:not(.mw-collapsed), :scope > .gbv-w:not(.mw-collapsed)' ), function ( s ) {
			var c = parseFloat( s.style.left ) - S.m + S.c0, r = parseFloat( s.style.top ) + S.r0;
			b[ r * S.cols + c ] = s.classList.contains( 'gbv-b' ) ? 'B' : 'W';
		} );
		turn = nav ? nav.getAttribute( 'data-pl' ) || ( nav.querySelector( ':scope > .gbv-lmb' ) ? 'W' : ( nav.querySelector( ':scope > .gbv-lmw' ) ? 'B' : 'B' ) ) :
			S.grid.getAttribute( 'data-pl' ) || 'B';
		// the record's last move stays marked until a stone is played
		var lm = nav && nav.querySelector( ':scope > .gbv-lmb, :scope > .gbv-lmw' ), last = -1, lc, lr;
		if ( lm ) {
			lc = Math.round( parseFloat( lm.style.left ) - S.m + S.c0 );
			lr = Math.round( parseFloat( lm.style.top ) + S.r0 );
			last = lr * S.cols + lc;
			if ( !b[ last ] ) {
				last = -1;
			}
		}
		return { b: b, turn: turn, ko: -1, caps: { B: 0, W: 0 }, last: last, passes: 0 };
	}
	// the point under the pointer, or -1
	function pointAt( S, e ) {
		var r = S.grid.getBoundingClientRect(), sz = parseFloat( window.getComputedStyle( S.grid ).fontSize ),
			x = Math.floor( ( e.clientX - r.left ) / sz ), y = Math.floor( ( e.clientY - r.top ) / sz );
		if ( x < S.m || x >= S.w || y < 0 || y >= S.h - S.m ) {
			return -1;
		}
		return ( y + S.r0 ) * S.cols + x - S.m + S.c0;
	}
	function place( S, node, i ) {
		var c = i % S.cols, r = ( i - c ) / S.cols;
		node.style.left = c - S.c0 + S.m + 'em';
		node.style.top = r - S.r0 + 'em';
		return node;
	}
	function draw( S ) {
		var st = S.st, i;
		S.layer.textContent = '';
		for ( i = 0; i < S.cols * S.rows; i++ ) {
			if ( st.b[ i ] ) {
				place( S, el( 'span', 'gbv-' + st.b[ i ].toLowerCase(), S.layer ), i );
			}
		}
		if ( st.last >= 0 ) {
			place( S, el( 'span', 'gbv-lm' + st.b[ st.last ].toLowerCase(), S.layer ), st.last );
		}
		S.msg.textContent = 'Captures: Black ' + st.caps.B + ', White ' + st.caps.W +
			( st.passes ? ' · ' + name( st.turn === 'B' ? 'W' : 'B' ) + ' passed' : '' );
		// the play has left the record (a stone or a pass): the loop arrow back to it is on
		tools( S, true );
	}
	// a pass: from the position shown, the other side to play
	function pass( S ) {
		if ( !S.layer ) {
			start( S );
		}
		S.st.turn = S.st.turn === 'B' ? 'W' : 'B';
		S.st.ko = S.st.last = -1;
		S.st.passes++;
		draw( S );
		ghost( S, -1 );
		say( S, S.st.turn === 'B' ? 'l' : 'd', 'pass' );
	}
	// the second row of the viewer (toolbar=yes: the module draws it, with the # button): the Pass button and the loop arrow back
	// to the record are always there; the arrow is on once the reader has played
	function tools( S, on ) {
		var row = S.frame.querySelector( '.gbv-tools' );
		if ( !row ) {
			return;
		}
		if ( !S.btn ) {
			// a copy of the viewer made after the buttons were drawn (a timeline's views) already has them: they are taken up again
			S.pass = row.querySelector( '.gpl-pass' ) || row.appendChild( document.createElement( 'button' ) );
			S.pass.type = 'button';
			S.pass.className = 'gbv-btn gpl-pass';
			S.pass.textContent = 'P';
			S.pass.title = 'Pass: the other side plays next';
			S.pass.setAttribute( 'aria-label', 'Pass' );
			S.pass.onclick = function () {
				pass( S );
			};
			S.btn = row.querySelector( '.gpl-back' ) || row.appendChild( backButton( function () {
				reset( S );
			} ) );
			S.btn.onclick = function () {
				reset( S );
			};
		}
		S.btn.disabled = !on;
		S.btn.classList[ on ? 'remove' : 'add' ]( 'gbv-off' );
	}
	function start( S ) {
		S.st = read( S );
		S.layer = el( 'span', 'gpl-layer', S.grid );
		S.msg = el( 'div', 'gpl-msg', S.frame );
		S.msg.setAttribute( 'aria-live', 'polite' );
		S.box.classList.add( 'gpl-on' );
		active.push( S );
	}
	function reset( S ) {
		if ( !S.layer ) {
			return;
		}
		S.layer.parentNode.removeChild( S.layer );
		S.msg.parentNode.removeChild( S.msg );
		S.layer = S.msg = S.st = null;
		tools( S, false );
		S.box.classList.remove( 'gpl-on' );
		active.splice( active.indexOf( S ), 1 );
		var e = document.createEvent( 'CustomEvent' );
		e.initCustomEvent( 'gbvtree:reset', true, false, {} );
		S.box.dispatchEvent( e );
	}
	function resetAll() {
		active.slice().forEach( reset );
	}
	function ghost( S, i ) {
		var st = S.st || read( S ), ok = i >= 0 && GO.play( st.b, S.cols, S.rows, st.turn, i, st.ko );
		if ( !ok ) {
			if ( S.ghost ) {
				S.ghost.style.display = 'none';
			}
			return;
		}
		if ( !S.ghost ) {
			// in a box of its own: not a stone of the grid, which the record's are (read, and hidden in play)
			S.ghost = el( 'span', '', el( 'span', 'gpl-layer', S.grid ) );
		}
		S.ghost.className = 'gbv-' + st.turn.toLowerCase() + ' gpl-ghost';
		S.ghost.style.display = '';
		place( S, S.ghost, i );
	}

	document.addEventListener( 'pointerdown', function ( e ) {
		var grid = e.button > 0 ? null : e.target.closest && e.target.closest( '.gbv-grid[data-go]' ), S = grid && boardOf( grid ), i, st, res;
		if ( !S ) {
			return;
		}
		i = pointAt( S, e );
		st = S.st || read( S );
		res = i >= 0 && GO.play( st.b, S.cols, S.rows, st.turn, i, st.ko );
		if ( !res ) {
			return;
		}
		e.preventDefault();
		if ( !S.layer ) {
			start( S );
		}
		st = S.st;
		st.caps[ st.turn ] += res.taken.length;
		st.b = res.b;
		st.ko = res.ko;
		st.last = i;
		st.passes = 0;
		st.turn = st.turn === 'B' ? 'W' : 'B';
		draw( S );
		ghost( S, -1 );
		say( S, ( st.turn === 'B' ? 'l' : 'd' ), LETTERS.charAt( i % S.cols ) + ( S.rows - ( i - i % S.cols ) / S.cols ) );
	} );
	var hovered = null;
	document.addEventListener( 'pointermove', function ( e ) {
		var grid = e.target.closest && e.target.closest( '.gbv-grid[data-go]' ), S = grid && boardOf( grid );
		if ( hovered && hovered !== S ) {
			ghost( hovered, -1 );
		}
		hovered = S;
		if ( S && e.pointerType !== 'touch' ) {
			ghost( S, pointAt( S, e ) );
		}
	} );
	// the tree of history=yes: a click on a node of the play shows its position, one on a node of the record ends the play
	document.addEventListener( 'gbvtree:show', function ( e ) {
		var grid = e.target.querySelector && e.target.querySelector( '.gbv-grid[data-go]' ), S = grid && boardOf( grid ), sn = e.detail && e.detail.snap;
		if ( !S || !sn ) {
			return;
		}
		if ( !S.layer ) {
			start( S );
		}
		S.st = { b: sn.b.slice(), turn: sn.turn, ko: sn.ko, caps: { B: sn.caps.B, W: sn.caps.W }, last: sn.last, passes: sn.passes };
		draw( S );
	} );
	document.addEventListener( 'gbvtree:revert', function ( e ) {
		var grid = e.target.querySelector && e.target.querySelector( '.gbv-grid[data-go]' ), S = grid && boardOf( grid );
		if ( S ) {
			reset( S );
		}
	} );
	// a button of a viewer, the arrow keys or Escape: back to the record (before the viewer shows another position)
	document.addEventListener( 'click', function ( e ) {
		if ( active.length && e.target.closest && e.target.closest( '.gbv [class*="mw-customtoggle-"]' ) ) {
			resetAll();
		}
	}, true );
	document.addEventListener( 'keydown', function ( e ) {
		if ( active.length && ( e.key === 'Escape' || e.key === 'ArrowLeft' || e.key === 'ArrowRight' || e.key === 'Home' || e.key === 'End' ) ) {
			resetAll();
		}
	}, true );

	// the second row's buttons are drawn from the start (the loop arrow off), on the boards that can be played
	function setup( root ) {
		var list = ( root || document ).querySelectorAll( '.gbv-grid[data-go]' ), i, S;
		for ( i = 0; i < list.length; i++ ) {
			S = boardOf( list[ i ] );
			if ( S ) {
				tools( S, false );
			}
		}
	}
	if ( document.readyState === 'loading' ) {
		document.addEventListener( 'DOMContentLoaded', function () {
			setup();
		} );
	} else {
		setup();
	}
	if ( window.mw && mw.hook ) {
		mw.hook( 'wikipage.content' ).add( function ( $c ) {
			setup( $c && $c[ 0 ] );
		} );
	}
}() );

/*
 * Autoplay, for a viewer written with autoplay=n (Module:GobanViewer writes data-autoplay="n" and data-delay="ms"
 * on its .gbv): once the viewer is on the screen, the game plays by itself from the first move to the last, a
 * pause at the end, then again from the first, n times in all. Then it stops and a button, Play again, starts it
 * over. A click of the reader on any button of the viewer stops it at once (the reader has taken over, the
 * button stays). Readers who prefer reduced motion get no autoplay, only the button. It steps with the viewer's
 * own buttons (the first move, then next, as a click), so what is drawn is what the reader's clicks would draw.
 * ES5.
 */
( function () {
	if ( typeof document === 'undefined' ) {
		return;
	}
	var PAUSE = 2000; // ms at the end of a run, before the next one
	var reduce = window.matchMedia && window.matchMedia( '(prefers-reduced-motion: reduce)' ).matches;

	var css = document.createElement( 'style' );
	css.textContent =
		'.gbv-replay{display:block;margin:.3em auto;padding:.25em .9em;font:inherit;font-size:.875rem;cursor:pointer}' +
		'.gbv-replay[hidden]{display:none}';
	document.head.appendChild( css );

	function press( frame, kind ) {
		var nav = frame.querySelector( '.gbv-nav:not(.mw-collapsed)' );
		var b = nav && nav.querySelector( '.gbv-' + kind + ':not(.gbv-off)' );
		if ( b ) {
			b.click();
		}
		return !!b;
	}

	// back to the first position: by ⏮, or by ‹ where a long game has no ⏮
	function rewind( frame ) {
		var n = 0;
		if ( !press( frame, 'first' ) ) {
			while ( n++ < 5000 && press( frame, 'prev' ) ) { /* step back */ }
		}
	}

	function setup( box ) {
		var frame = box.querySelector( '.gbv-frame' ), runs = parseInt( box.getAttribute( 'data-autoplay' ), 10 ),
			delay = parseInt( box.getAttribute( 'data-delay' ), 10 ) || 700, timer = 0, left = 0, again, started = false;
		if ( !frame || !( runs > 0 ) || box.getAttribute( 'data-ap' ) ) {
			return;
		}
		box.setAttribute( 'data-ap', '1' );
		again = document.createElement( 'button' );
		again.type = 'button';
		again.className = 'gbv-replay';
		again.textContent = '▶ Play again';
		again.hidden = true;
		frame.parentNode.insertBefore( again, frame.nextSibling );

		function stop( showButton ) {
			clearTimeout( timer );
			timer = 0;
			again.hidden = !showButton;
		}
		function step() {
			timer = 0;
			if ( press( frame, 'next' ) ) {
				timer = setTimeout( step, delay );
			} else if ( --left > 0 ) { // at the end: a pause, then the first move again
				timer = setTimeout( function () {
					rewind( frame );
					timer = setTimeout( step, delay );
				}, PAUSE );
			} else {
				stop( true );
			}
		}
		function run() {
			again.hidden = true;
			left = runs;
			rewind( frame );
			clearTimeout( timer );
			timer = setTimeout( step, delay );
		}
		again.addEventListener( 'click', run );
		// the reader's own click on a button of the viewer (not ours: those are not trusted) ends the autoplay
		frame.addEventListener( 'click', function ( e ) {
			if ( e.isTrusted && timer && e.target.closest && e.target.closest( '.gbv-btn' ) ) {
				stop( true );
			}
		}, true );

		if ( reduce ) {
			again.hidden = false;
			return;
		}
		function begin() {
			if ( !started ) {
				started = true;
				timer = setTimeout( function () {
					left = runs;
					step();
				}, delay );
			}
		}
		if ( window.IntersectionObserver ) {
			var io = new IntersectionObserver( function ( entries ) {
				for ( var i = 0; i < entries.length; i++ ) {
					if ( entries[ i ].isIntersecting ) {
						io.disconnect();
						begin();
					}
				}
			}, { threshold: 0.6 } );
			io.observe( box );
		} else {
			begin();
		}
	}

	function scan( root ) {
		var list = ( root || document ).querySelectorAll( '.gbv[data-autoplay]' );
		for ( var i = 0; i < list.length; i++ ) {
			setup( list[ i ] );
		}
	}
	if ( document.readyState === 'loading' ) {
		document.addEventListener( 'DOMContentLoaded', function () {
			scan();
		} );
	} else {
		scan();
	}
	if ( window.mw && mw.hook ) {
		mw.hook( 'wikipage.content' ).add( function ( $c ) {
			scan( $c && $c[ 0 ] );
		} );
	}
}() );

/*
 * Download button: a viewer made with download=yes keeps its record in data-record (and the extension of the
 * file in data-ext). This adds a button at the end of the viewer that saves it as a file, in the format the
 * viewer was given: the record itself, with no conversion. Without this script the viewer is the same, with no
 * button.
 */
( function () {
	var BOX = '.gbv';
	var STYLE = '.gbv-dl{display:block;margin:.4em 0 0 auto;padding:.15em .7em;font:inherit;font-size:.85em;cursor:pointer}';
	if ( typeof document === 'undefined' || typeof window === 'undefined' || !document.querySelectorAll || !window.Blob || !window.URL || !URL.createObjectURL ) {
		return;
	}

	function save( box ) {
		var text = box.getAttribute( 'data-record' );
		var ext = box.getAttribute( 'data-ext' ) || 'txt';
		var blob = new Blob( [ text ], { type: 'text/plain;charset=utf-8' } );
		var url = URL.createObjectURL( blob );
		var a = document.createElement( 'a' );
		a.href = url;
		a.download = 'game.' + ext;
		a.style.display = 'none';
		document.body.appendChild( a );
		a.click();
		document.body.removeChild( a );
		setTimeout( function () {
			URL.revokeObjectURL( url );
		}, 1000 );
	}

	function setup( box ) {
		if ( box.getAttribute( 'data-dl' ) ) {
			return;
		}
		box.setAttribute( 'data-dl', '1' );
		var b = document.createElement( 'button' );
		b.type = 'button';
		b.className = 'gbv-dl';
		b.textContent = '\u2193 .' + ( box.getAttribute( 'data-ext' ) || 'txt' );
		b.title = 'Download the record as a .' + ( box.getAttribute( 'data-ext' ) || 'txt' ) + ' file';
		b.addEventListener( 'click', function () {
			save( box );
		} );
		( box.querySelector( '.gbv-box' ) || box ).appendChild( b );
	}

	var style = document.createElement( 'style' );
	style.textContent = STYLE;
	document.head.appendChild( style );

	function scan( root ) {
		var list = ( root || document ).querySelectorAll( BOX + '[data-record]' );
		for ( var i = 0; i < list.length; i++ ) {
			setup( list[ i ] );
		}
	}
	if ( document.readyState === 'loading' ) {
		document.addEventListener( 'DOMContentLoaded', function () {
			scan();
		} );
	} else {
		scan();
	}
	if ( window.mw && mw.hook ) {
		mw.hook( 'wikipage.content' ).add( function ( $c ) {
			scan( $c && $c[ 0 ] );
		} );
	}
}() );

/*
 * History: the tree of a viewer made with history=yes (gbv-hist). With this script a node is a button that goes to
 * its position, by pressing the buttons of the viewer (‹ ›), and the node of the position shown is marked as the
 * reader steps. And the tree grows with the reader's play (the play script of the viewer says each move in a
 * gbvtree:play event): a move that is not the record's next one is a branch, drawn in a lane of its own at the right
 * of the line it leaves, and a click on a node of it shows the position of the play there (gbvtree:show); a click on
 * a node of the record ends the play (gbvtree:revert). Without this script the column is the list of the moves.
 */
( function () {
	var BOX = '.gbv';
	var P = 'gbv';
	var ROW = 1.9, STEP = 4.4, X0 = 0.9, MAXPLAY = 400; // em of the column: a row, a lane, the first lane's line
	if ( typeof document === 'undefined' || typeof window === 'undefined' || !document.querySelectorAll || !document.addEventListener ) {
		return;
	}

	// the number of the position shown: the id of the visible bar ends with n<number>
	function shown( box ) {
		var nav = box.querySelector( '.' + P + '-nav:not(.mw-collapsed)' );
		var m = nav && nav.id ? /n(\d+)$/.exec( nav.id ) : null;
		return m ? parseInt( m[ 1 ], 10 ) : -1;
	}

	function fire( box, type, detail ) {
		var e = document.createEvent( 'CustomEvent' );
		e.initCustomEvent( type, true, false, detail || {} );
		box.dispatchEvent( e );
	}

	// the tree of a viewer: the nodes of the record (the main line, written by the module) and those of the play
	function model( box ) {
		if ( box.__tree !== undefined ) {
			return box.__tree;
		}
		var row = box.querySelector( '.' + P + '-hist' ), t = null, re = new RegExp( '\\s*\\b' + P + '-hcur\\b' );
		if ( row ) {
			t = { box: box, row: row, main: [], all: [], cur: null, playing: false, lanes: false };
			Array.prototype.forEach.call( row.querySelectorAll( '.' + P + '-hn' ), function ( el ) {
				var s = parseInt( el.getAttribute( 'data-s' ), 10 );
				t.main[ s ] = { s: s, id: -1, el: el.cloneNode( true ), text: el.textContent, cls: el.className.replace( re, '' ), kids: [], parent: s > 0 ? t.main[ s - 1 ] : null, snap: null };
				if ( s > 0 && t.main[ s - 1 ] ) {
					t.main[ s - 1 ].kids.push( t.main[ s ] );
				}
			} );
			if ( !t.main[ 0 ] ) {
				t = null;
			} else {
				t.numbered = !!( t.main[ 1 ] && /^\d+\.\s/.test( t.main[ 1 ].text ) ); // Go: "12. Q16"
			}
		}
		box.__tree = t;
		return t;
	}

	function nodeOf( t, el ) {
		var b = el.getAttribute( 'data-b' );
		return b !== null ? t.all[ parseInt( b, 10 ) ] : t.main[ parseInt( el.getAttribute( 'data-s' ), 10 ) ];
	}

	// the lanes a subtree needs at the right of its own lane: the line goes on in the node's lane, and the branches (its
	// other children) take the lanes after those of the line's own branches
	function span( n ) {
		var k0 = n.kids[ 0 ] ? span( n.kids[ 0 ] ) : 0, o = k0 + 1, w = k0, i;
		n.off = [];
		for ( i = 1; i < n.kids.length; i++ ) {
			n.off[ i ] = o;
			w = o + span( n.kids[ i ] );
			o = w + 1;
		}
		return ( n.sp = w );
	}
	// the rows are the depth of the node: a branch starts on the row of the node that goes on, in a lane at its right
	function place( n, lane, row, order ) {
		var i;
		while ( n ) {
			n.lane = lane;
			n.row = row++;
			order.push( n );
			for ( i = 1; i < n.kids.length; i++ ) {
				place( n.kids[ i ], lane + n.off[ i ], row, order );
			}
			n = n.kids[ 0 ];
		}
	}
	// a line (vertical or horizontal; a slanted one if it ever has to be) from the dot of a node to the dot of its child
	function line( t, x1, y1, x2, y2 ) {
		var d = document.createElement( 'span' ), dx = x2 - x1, dy = y2 - y1;
		d.className = P + '-hline';
		d.style.left = 'calc(' + x1 + 'em - ' + ( dx === 0 ? 1 : 0 ) + 'px)';
		d.style.top = 'calc(' + y1 + 'em' + ( dx === 0 ? '' : ' - 1px' ) + ')';
		if ( dx === 0 ) {
			d.style.width = '2px';
			d.style.height = dy + 'em';
		} else {
			d.style.width = Math.sqrt( dx * dx + dy * dy ) + 'em';
			d.style.height = '2px';
			d.style.transformOrigin = '0 50%';
			d.style.transform = 'rotate(' + Math.atan2( dy, dx ) + 'rad)';
		}
		t.row.appendChild( d );
	}

	// draws the column again from the tree, by lanes
	function render( t ) {
		var order = [], i, n, p, el, x = function ( l ) {
			return X0 + l * STEP;
		}, y = function ( r ) {
			return ( r + 0.5 ) * ROW;
		};
		span( t.main[ 0 ] );
		place( t.main[ 0 ], 0, 0, order );
		order.sort( function ( a, b ) {
			return a.row - b.row || a.lane - b.lane;
		} );
		t.row.textContent = '';
		if ( !t.lanes ) {
			t.lanes = true;
			t.row.className += ' ' + P + '-hlanes';
		}
		for ( i = 1; i < order.length; i++ ) {
			n = order[ i ];
			p = n.parent;
			if ( n.lane !== p.lane ) {
				// a branch: out of the parent's line half way down to the next node (clear of the parent's label), across, then down
				line( t, x( p.lane ), ( p.row + 1 ) * ROW, x( n.lane ), ( p.row + 1 ) * ROW );
				line( t, x( n.lane ), ( p.row + 1 ) * ROW, x( n.lane ), y( n.row ) );
			} else {
				line( t, x( p.lane ), y( p.row ), x( n.lane ), y( n.row ) );
			}
		}
		for ( i = 0; i < order.length; i++ ) {
			n = order[ i ];
			// a node of the record: a copy of the one the module wrote (data-s, its text); one of the play: made here
			if ( n.id < 0 ) {
				el = n.el.cloneNode( true );
			} else {
				el = document.createElement( 'span' );
				el.setAttribute( 'data-b', n.id );
				el.setAttribute( 'role', 'button' );
				el.setAttribute( 'tabindex', '0' );
				el.textContent = ( t.numbered ? depth( n ) + '. ' : '' ) + n.text;
			}
			el.className = n.cls;
			el.style.top = n.row * ROW + 'em';
			el.style.left = n.lane * STEP + 'em';
			t.row.appendChild( el );
		}
	}

	// the moves from the start to a node
	function depth( n ) {
		var d = 0;
		while ( n && n.parent ) {
			d++;
			n = n.parent;
		}
		return d;
	}

	// the number in the bar shown follows the play (the moves from the start); the bar it changed last (t.bar) gets the
	// record's number back once it is hidden or the play has ended
	function renumber( box, t ) {
		var nav = box.querySelector( '.' + P + '-nav:not(.mw-collapsed)' ), b = nav && nav.querySelector( '.' + P + '-bar b' );
		if ( t.bar && ( t.bar !== b || !t.playing ) ) {
			t.bar.textContent = t.bar.getAttribute( 'data-n0' );
			t.bar = null;
		}
		if ( b && t.playing ) {
			if ( b.getAttribute( 'data-n0' ) === null ) {
				b.setAttribute( 'data-n0', b.textContent );
			}
			b.textContent = depth( t.cur );
			t.bar = b;
		}
	}

	// marks the node of the position shown (or of the play), and returns its element
	function mark( box ) {
		var t = model( box ), list, i, on, cur = null;
		if ( !t ) {
			return null;
		}
		if ( !t.playing ) {
			t.cur = t.main[ shown( box ) ] || t.cur;
		}
		list = t.row.querySelectorAll( '.' + P + '-hn' );
		for ( i = 0; i < list.length; i++ ) {
			on = nodeOf( t, list[ i ] ) === t.cur;
			if ( on ) {
				cur = list[ i ];
			}
			if ( on !== list[ i ].classList.contains( P + '-hcur' ) ) {
				list[ i ].classList.toggle( P + '-hcur', on );
			}
		}
		renumber( box, t );
		return cur;
	}

	function go( box, target ) {
		var n = 0, s = shown( box ), kind, nav, b;
		while ( s !== target && s >= 0 && n++ < 3000 ) {
			kind = s < target ? 'next' : 'prev';
			nav = box.querySelector( '.' + P + '-nav:not(.mw-collapsed)' );
			b = nav && nav.querySelector( '.' + P + '-' + kind + ':not(.' + P + '-off)' );
			if ( !b ) {
				break;
			}
			b.click();
			s = shown( box );
		}
	}

	function choose( box, el ) {
		var t = model( box );
		visit( box, t && nodeOf( t, el ) );
	}
	function visit( box, n ) {
		var t = model( box );
		if ( !n ) {
			return;
		}
		if ( n.snap ) {
			fire( box, P + 'tree:show', { snap: n.snap } );
			t.playing = true;
			t.cur = n;
		} else {
			fire( box, P + 'tree:revert' ); // the play, if any, ends (and says so: the tree is no longer playing)
			t.playing = false;
			go( box, n.s );
			t.cur = n;
		}
		mark( box );
	}

	// the class of the dot of a move: the opposite of its parent's (at the start, the record's first move's)
	function sideOf( t, p, d ) {
		var from, m;
		if ( d.side ) {
			return ' ' + P + '-h' + d.side;
		}
		from = p.s === 0 && t.main[ 1 ] ? t.main[ 1 ].cls : p.cls;
		m = new RegExp( P + '-h([ld])(?:\\s|$)' ).exec( from );
		if ( !m ) {
			return '';
		}
		return ' ' + P + '-h' + ( p.s === 0 ? m[ 1 ] : ( m[ 1 ] === 'l' ? 'd' : 'l' ) );
	}

	var lastBox = null; // the viewer the reader played in last

	// the arrow keys walk the tree once the reader has played: ← to the node before, → to the one after (the first branch)
	window.addEventListener( 'keydown', function ( e ) {
		var el = e.target, box, t, n;
		if ( ( e.key !== 'ArrowLeft' && e.key !== 'ArrowRight' ) || e.altKey || e.ctrlKey || e.metaKey || e.shiftKey ) {
			return;
		}
		if ( el && el.closest && el.closest( 'input, textarea, select, [contenteditable]' ) ) {
			return;
		}
		box = el && el.closest ? el.closest( BOX ) : null;
		if ( !box && lastBox && ( el === document.body || el === document.documentElement ) ) {
			box = lastBox;
		}
		t = box && model( box );
		if ( !t || !t.all.length ) {
			return;
		}
		e.preventDefault();
		e.stopPropagation();
		var frame = box.querySelector( '.' + P + '-frame' ) || box;
		frame.classList.add( P + '-mouse' );
		n = e.key === 'ArrowLeft' ? t.cur.parent : t.cur.kids[ 0 ];
		if ( n ) {
			visit( box, n );
		}
	}, true );

	function last( s ) {
		var w = ( s || '' ).replace( /\s+$/, '' ).split( /\s+/ );
		return w[ w.length - 1 ];
	}

	document.addEventListener( P + 'tree:play', function ( e ) {
		var box = e.target.closest ? e.target.closest( BOX ) : null, t = box && model( box ), d = e.detail || {}, p, i, n, kid;
		if ( !t || !d.label ) {
			return;
		}
		if ( !t.playing ) {
			t.cur = t.main[ shown( box ) ] || t.main[ 0 ];
			t.playing = true;
		}
		lastBox = box;
		p = t.cur;
		kid = p.kids[ 0 ];
		// the record's next move played again: the play stays on the line of the record
		if ( kid && !kid.snap && last( kid.text ) === d.label ) {
			t.cur = kid;
			mark( box );
			return;
		}
		for ( i = 0; i < p.kids.length; i++ ) {
			if ( p.kids[ i ].snap && p.kids[ i ].text === d.label ) {
				p.kids[ i ].snap = d.snap;
				t.cur = p.kids[ i ];
				mark( box );
				return;
			}
		}
		if ( t.all.length >= MAXPLAY ) {
			return;
		}
		n = { s: -1, id: t.all.length, text: d.label, el: null, cls: P + '-hn' + sideOf( t, p, d ), kids: [], parent: p, snap: d.snap };
		t.all.push( n );
		p.kids.push( n );
		t.cur = n;
		render( t );
		mark( box );
		var cur = t.row.querySelector( '.' + P + '-hcur' );
		if ( cur && t.row.scrollHeight > t.row.clientHeight ) {
			t.row.scrollTop = Math.max( 0, cur.offsetTop - t.row.clientHeight / 2 );
		}
	} );
	// the play ended (the loop arrow, a button, a key): the position shown is the record's
	document.addEventListener( P + 'tree:reset', function ( e ) {
		var box = e.target.closest ? e.target.closest( BOX ) : null, t = box && model( box );
		if ( t ) {
			t.playing = false;
			mark( box );
		}
	} );

	function setup( box ) {
		var row = box.querySelector( '.' + P + '-hist' );
		// set up once: a property, not an attribute (data-hs is the module's treesize, and a copy of the viewer, which
		// copies attributes, is set up again)
		if ( !row || row.__setup ) {
			return;
		}
		row.__setup = true;
		model( box );
		row.addEventListener( 'click', function ( e ) {
			var t = e.target.closest ? e.target.closest( '.' + P + '-hn' ) : null;
			if ( t && row.contains( t ) ) {
				choose( box, t );
			}
		} );
		row.addEventListener( 'keydown', function ( e ) {
			var t = e.target;
			if ( ( e.key === 'Enter' || e.key === ' ' ) && t.classList && t.classList.contains( P + '-hn' ) ) {
				e.preventDefault();
				e.stopPropagation();
				choose( box, t );
			}
		} );
		if ( window.MutationObserver ) {
			new MutationObserver( function ( records ) {
				var i, cur;
				for ( i = 0; i < records.length && row.contains( records[ i ].target ); i++ ) {
					// only the marks of the tree itself (mark() below): nothing to do
				}
				if ( i === records.length ) {
					return;
				}
				cur = mark( box );
				// keep the node of the position shown in view, inside the row only
				if ( cur && row.scrollHeight > row.clientHeight ) {
					var top = cur.offsetTop - ( cur.offsetParent === row ? 0 : row.offsetTop );
					if ( top < row.scrollTop || top + cur.offsetHeight > row.scrollTop + row.clientHeight ) {
						row.scrollTop = Math.max( 0, top - row.clientHeight / 2 );
					}
				}
			} ).observe( box, { attributes: true, subtree: true, attributeFilter: [ 'class' ] } );
		}
	}

	function scan( root ) {
		var list = ( root || document ).querySelectorAll( BOX );
		for ( var i = 0; i < list.length; i++ ) {
			setup( list[ i ] );
		}
	}
	if ( document.readyState === 'loading' ) {
		document.addEventListener( 'DOMContentLoaded', function () {
			scan();
		} );
	} else {
		scan();
	}
	if ( window.mw && mw.hook ) {
		mw.hook( 'wikipage.content' ).add( function ( $c ) {
			scan( $c && $c[ 0 ] );
		} );
	}
}() );
