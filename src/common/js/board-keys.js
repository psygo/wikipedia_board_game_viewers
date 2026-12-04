/*
 * Arrow keys for the board viewers of src/ built on Module:BoardCommon (every game but Go). Optional: the viewer works without it (clicks, and Tab, Enter and
 * Space on the buttons). On a wiki it is a gadget (MediaWiki:Gadget-BoardKeys.js) or a user script;
 * see README.md.
 *
 * Once a button of a viewer has been clicked, or has the focus, the left and right arrow keys step
 * back and forth: they click the ‹ or › of the caption shown. With Shift they move ten moves: they
 * click « or » if the viewer has them (long games may not), else ‹ or › ten times, or up to the end.
 * After every click on a button of the bar, or Enter or Space on it, the focus moves to the same
 * button of the new caption: the button used lives in the caption that has just been hidden. So the
 * keys keep working.
 *
 * The browser draws its focus ring around a button focused that way. After a click with the mouse the
 * viewer gets the class bv-mouse, under which the stylesheet draws no ring; the Tab key takes it away,
 * so that someone moving with the keyboard sees where the focus is.
 *
 * MediaWiki's collapsible module stops clicks on its togglers from bubbling, handles Enter and Space
 * itself (without a click), and moves no focus: both listeners are on the capture phase, and the focus
 * moves once the module has handled the event. Its toggling is synchronous, so ten clicks in a row
 * step ten moves.
 * ES5, as gadgets are by default.
 */
( function () {
	var KINDS = [ 'first', 'back', 'prev', 'next', 'fwd', 'last' ];
	var JUMP = 10; // moves for Shift and an arrow, where there is no « or »

	function kindOf( button ) {
		for ( var i = 0; i < KINDS.length; i++ ) {
			if ( button.classList.contains( 'bv-' + KINDS[ i ] ) ) {
				return KINDS[ i ];
			}
		}
		return null;
	}

	function shown( frame ) {
		return frame.querySelector( '.bv-nav:not(.mw-collapsed)' );
	}

	// once the event has been handled: the same kind of button in the caption shown, else ‹ or ›
	function refocusLater( button ) {
		var frame = button.closest( '.bv-frame' );
		var kind = kindOf( button );
		if ( !frame || !kind || !button.closest( '.bv-bar' ) ) {
			return;
		}
		setTimeout( function () {
			var nav = shown( frame );
			var next = nav && ( nav.querySelector( '.bv-' + kind + ':not(.bv-off)' ) ||
				nav.querySelector( '.bv-prev:not(.bv-off), .bv-next:not(.bv-off)' ) );
			if ( next ) {
				next.focus();
			}
		}, 0 );
	}

	// the button of that kind in the caption shown, if it is on
	function live( frame, kind ) {
		var nav = shown( frame );
		var button = nav && nav.querySelector( '.bv-' + kind );
		return button && !button.classList.contains( 'bv-off' ) ? button : null;
	}

	// a press of the mouse (or a finger) in the viewer: no focus ring until the Tab key is used
	document.addEventListener( 'pointerdown', function ( e ) {
		var frame = e.target.closest && e.target.closest( '.bv-frame' );
		if ( frame ) {
			frame.classList.add( 'bv-mouse' );
		}
	}, true );

	document.addEventListener( 'click', function ( e ) {
		var button = e.target.closest && e.target.closest( '.bv-btn' );
		if ( !button ) {
			return;
		}
		var frame = button.closest( '.bv-frame' );
		if ( frame && e.detail > 0 ) { // a click of the mouse (or a tap), not one from a key
			frame.classList.add( 'bv-mouse' );
		}
		refocusLater( button );
	}, true );

	document.addEventListener( 'keydown', function ( e ) {
		if ( e.key === 'Tab' ) {
			var marked = document.querySelectorAll( '.bv-mouse' );
			for ( var i = 0; i < marked.length; i++ ) {
				marked[ i ].classList.remove( 'bv-mouse' );
			}
		}
		var button = e.target.closest && e.target.closest( '.bv-btn' );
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
		var frame = button.closest( '.bv-frame' );
		if ( !frame || !shown( frame ) ) {
			return;
		}
		e.preventDefault();
		frame.classList.add( 'bv-mouse' );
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
 * Download button: a viewer made with download=yes keeps its record in data-record (and the extension of the
 * file in data-ext). This adds a button at the end of the viewer that saves it as a file, in the format the
 * viewer was given: the record itself, with no conversion. Without this script the viewer is the same, with no
 * button.
 */
( function () {
	var BOX = '.bv';
	var STYLE = '.bv-dl{display:block;margin:.4em 0 0 auto;padding:.15em .7em;font:inherit;font-size:.85em;cursor:pointer}';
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
		b.className = 'bv-dl';
		b.textContent = '\u2193 .' + ( box.getAttribute( 'data-ext' ) || 'txt' );
		b.title = 'Download the record as a .' + ( box.getAttribute( 'data-ext' ) || 'txt' ) + ' file';
		b.addEventListener( 'click', function () {
			save( box );
		} );
		box.appendChild( b );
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
 * History: the tree of a viewer made with history=yes (bv-hist). With this script a node is a button that goes to
 * its position, by pressing the buttons of the viewer (‹ ›), and the node of the position shown is marked as the
 * reader steps. And the tree grows with the reader's play (the play script of the viewer says each move in a
 * bvtree:play event): a move that is not the record's next one is a branch, drawn in a lane of its own at the right
 * of the line it leaves, and a click on a node of it shows the position of the play there (bvtree:show); a click on
 * a node of the record ends the play (bvtree:revert). Without this script the column is the list of the moves.
 */
( function () {
	var BOX = '.bv';
	var P = 'bv';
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
