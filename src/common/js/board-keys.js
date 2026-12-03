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
