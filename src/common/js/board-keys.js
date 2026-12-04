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
 * History: the column of nodes of a viewer made with history=yes (bv-hist). With this script a node is a button that
 * goes to its position, by pressing the buttons of the viewer (‹ ›), and the node of the position shown is
 * marked as the reader steps. Without it the row is the list of the moves.
 */
( function () {
	var BOX = '.bv';
	var P = 'bv';
	if ( typeof document === 'undefined' || typeof window === 'undefined' || !document.querySelectorAll || !document.addEventListener ) {
		return;
	}

	// the number of the position shown: the id of the visible bar ends with n<number>
	function shown( box ) {
		var nav = box.querySelector( '.' + P + '-nav:not(.mw-collapsed)' );
		var m = nav && nav.id ? /n(\d+)$/.exec( nav.id ) : null;
		return m ? parseInt( m[ 1 ], 10 ) : -1;
	}

	function mark( box ) {
		var s = shown( box ), list = box.querySelectorAll( '.' + P + '-hn' ), i, on, cur = null;
		for ( i = 0; i < list.length; i++ ) {
			on = parseInt( list[ i ].getAttribute( 'data-s' ), 10 ) === s;
			if ( on ) {
				cur = list[ i ];
			}
			if ( on !== list[ i ].classList.contains( P + '-hcur' ) ) {
				list[ i ].classList.toggle( P + '-hcur', on );
			}
		}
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
		mark( box );
	}

	function setup( box ) {
		var row = box.querySelector( '.' + P + '-hist' );
		if ( !row || row.getAttribute( 'data-hs' ) ) {
			return;
		}
		row.setAttribute( 'data-hs', '1' );
		row.addEventListener( 'click', function ( e ) {
			var t = e.target.closest ? e.target.closest( '.' + P + '-hn' ) : null;
			if ( t && row.contains( t ) ) {
				go( box, parseInt( t.getAttribute( 'data-s' ), 10 ) );
			}
		} );
		row.addEventListener( 'keydown', function ( e ) {
			var t = e.target;
			if ( ( e.key === 'Enter' || e.key === ' ' ) && t.classList && t.classList.contains( P + '-hn' ) ) {
				e.preventDefault();
				e.stopPropagation();
				go( box, parseInt( t.getAttribute( 'data-s' ), 10 ) );
			}
		} );
		if ( window.MutationObserver ) {
			new MutationObserver( function () {
				var cur = mark( box );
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
