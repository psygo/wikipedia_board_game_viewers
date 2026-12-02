/*
 * Arrow keys for Module:GobanViewer. Optional: the viewer works without it (clicks, and Tab, Enter and
 * Space on the buttons). On a wiki it is a gadget (MediaWiki:Gadget-GobanViewer.js) or a user script;
 * see README.md.
 *
 * Once a button of a viewer has been clicked, or has the focus, the left and right arrow keys step
 * back and forth: they click the ‹ or › of the caption shown. After every click on a button of the
 * bar, or Enter or Space on it, the focus moves to the same button of the new caption: the button
 * used lives in the caption that has just been hidden. So the keys keep working.
 *
 * MediaWiki's collapsible module stops clicks on its togglers from bubbling, handles Enter and Space
 * itself (without a click), and moves no focus: both listeners are on the capture phase, and the focus
 * moves once the module has handled the event.
 * ES5, as gadgets are by default.
 */
( function () {
	var KINDS = [ 'first', 'back', 'prev', 'next', 'fwd', 'last' ];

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

	document.addEventListener( 'click', function ( e ) {
		var button = e.target.closest && e.target.closest( '.gbv-btn' );
		if ( button ) {
			refocusLater( button );
		}
	}, true );

	document.addEventListener( 'keydown', function ( e ) {
		var button = e.target.closest && e.target.closest( '.gbv-btn' );
		if ( !button ) {
			return;
		}
		if ( e.key === 'Enter' || e.key === ' ' ) {
			refocusLater( button );
			return;
		}
		if ( ( e.key !== 'ArrowLeft' && e.key !== 'ArrowRight' ) || e.altKey || e.ctrlKey || e.metaKey || e.shiftKey ) {
			return;
		}
		var frame = button.closest( '.gbv-frame' );
		var nav = frame && shown( frame );
		if ( !nav ) {
			return;
		}
		e.preventDefault();
		var step = nav.querySelector( e.key === 'ArrowLeft' ? '.gbv-prev' : '.gbv-next' );
		if ( step && !step.classList.contains( 'gbv-off' ) ) {
			step.click();
		}
	}, true );
}() );
