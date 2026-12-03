/*
 * Lets the reader pick up the pieces of the board viewers of src/ (chess, shogi, xiangqi, janggi,
 * checkers, backgammon) and drop them on another square, to try a line. Optional, like the arrow keys and
 * the slide: the viewer works without it. On a wiki it is a gadget (MediaWiki:Gadget-BoardDrag.js) or a
 * user script; see README.md. The Go viewer has no moving pieces and does not need it.
 *
 * It is a sandbox, not a game: a piece goes where it is dropped (to the nearest square, kept on the board),
 * the piece that was there is taken off, and no rule is checked. Any button of the viewer (or an arrow key)
 * puts everything back as the record has it; Escape does it too. The pieces are the viewers' own elements,
 * moved with their left and top, so nothing is added to the page but this stylesheet.
 * The cursor is a pointer over a piece that can be picked up, and a grabbing hand while it is held.
 * ES5, as gadgets are by default.
 */
( function () {
	var PIECE = '.cv-p, .sv-p, .xv-p, .jv-p, .dv-p, .gv-c, .gv-q';
	var KEEPS = '.gv-c, .gv-q'; // backgammon: pieces share a point, none is taken off

	var css = document.createElement( 'style' );
	css.textContent =
		'.bv-grid :is(' + PIECE + '):not(.mw-collapsed){cursor:pointer;touch-action:none;-webkit-user-select:none;user-select:none}' +
		'.bd-held,.bd-holding .bv-grid *{cursor:grabbing!important}';
	document.head.appendChild( css );

	var moved = []; // { el, left, top } what to put back
	var taken = []; // elements taken off a square by a drop
	var held = null;

	function matches( el, selector ) {
		var f = el.matches || el.msMatchesSelector;
		return f ? f.call( el, selector ) : false;
	}
	function closest( el, selector ) {
		while ( el && el.nodeType === 1 && !matches( el, selector ) ) {
			el = el.parentNode;
		}
		return el && el.nodeType === 1 ? el : null;
	}
	function reset() {
		moved.forEach( function ( m ) {
			m.el.style.left = m.left;
			m.el.style.top = m.top;
		} );
		taken.forEach( function ( el ) {
			el.style.display = '';
		} );
		moved = [];
		taken = [];
	}
	function remember( el, left, top ) {
		for ( var i = 0; i < moved.length; i++ ) {
			if ( moved[ i ].el === el ) {
				return;
			}
		}
		moved.push( { el: el, left: left, top: top } );
	}

	document.addEventListener( 'pointerdown', function ( e ) {
		if ( e.button > 0 || held ) {
			return;
		}
		var el = closest( e.target, PIECE );
		var grid = el && closest( el, '.bv-grid' );
		if ( !grid || el.classList.contains( 'mw-collapsed' ) ) {
			return;
		}
		var size = parseFloat( window.getComputedStyle( el ).fontSize );
		var left = parseFloat( el.style.left );
		var top = parseFloat( el.style.top );
		if ( isNaN( size ) || isNaN( left ) || isNaN( top ) ) {
			return;
		}
		e.preventDefault();
		held = { el: el, grid: grid, size: size, left: left, top: top, x: e.clientX, y: e.clientY, id: e.pointerId, styleLeft: el.style.left, styleTop: el.style.top };
		el.style.zIndex = '5';
		el.classList.add( 'bd-held' );
		document.documentElement.classList.add( 'bd-holding' );
		if ( el.setPointerCapture ) {
			el.setPointerCapture( e.pointerId );
		}
	} );

	document.addEventListener( 'pointermove', function ( e ) {
		if ( !held || e.pointerId !== held.id ) {
			return;
		}
		held.el.style.left = held.left + ( e.clientX - held.x ) / held.size + 'em';
		held.el.style.top = held.top + ( e.clientY - held.y ) / held.size + 'em';
	} );

	function drop( e, cancel ) {
		if ( !held || e.pointerId !== held.id ) {
			return;
		}
		var h = held;
		held = null;
		h.el.style.zIndex = '';
		h.el.classList.remove( 'bd-held' );
		document.documentElement.classList.remove( 'bd-holding' );
		var dx = Math.round( ( e.clientX - h.x ) / h.size );
		var dy = Math.round( ( e.clientY - h.y ) / h.size );
		var rect = h.grid.getBoundingClientRect();
		var pr = h.el.getBoundingClientRect();
		var inside = e.clientX >= rect.left && e.clientX <= rect.right && e.clientY >= rect.top && e.clientY <= rect.bottom;
		if ( cancel || !inside || ( dx === 0 && dy === 0 ) ) {
			h.el.style.left = h.styleLeft;
			h.el.style.top = h.styleTop;
			return;
		}
		remember( h.el, h.styleLeft, h.styleTop );
		var left = h.left + dx;
		var top = h.top + dy;
		h.el.style.left = left + 'em';
		h.el.style.top = top + 'em';
		if ( !matches( h.el, KEEPS ) ) {
			var others = h.grid.querySelectorAll( PIECE );
			for ( var i = 0; i < others.length; i++ ) {
				var o = others[ i ];
				if ( o !== h.el && !o.classList.contains( 'mw-collapsed' ) && o.style.display !== 'none' &&
					Math.abs( parseFloat( o.style.left ) - left ) < 0.01 && Math.abs( parseFloat( o.style.top ) - top ) < 0.01 ) {
					o.style.display = 'none';
					taken.push( o );
				}
			}
		}
	}
	document.addEventListener( 'pointerup', function ( e ) {
		drop( e, false );
	} );
	document.addEventListener( 'pointercancel', function ( e ) {
		drop( e, true );
	} );

	// a button of a viewer, or Escape, puts the record back (before the viewer's own handler shows the next position)
	document.addEventListener( 'click', function ( e ) {
		if ( moved.length && closest( e.target, '.bv [class*="mw-customtoggle-"]' ) ) {
			reset();
		}
	}, true );
	document.addEventListener( 'keydown', function ( e ) {
		if ( moved.length && ( e.key === 'Escape' || e.key === 'ArrowLeft' || e.key === 'ArrowRight' || e.key === 'Home' || e.key === 'End' ) ) {
			reset();
		}
	}, true );
}() );
