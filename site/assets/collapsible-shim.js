/*
 * Prototype-only stand-in for MediaWiki's jquery.makeCollapsible, for what Module:GobanViewer uses:
 * custom collapsibles (id="mw-customcollapsible-X") toggled by custom togglers (any element with the
 * class mw-customtoggle-X). On Wikipedia the real module does this (core loads it on any page with
 * the class mw-collapsible), so nothing from this file goes to the wiki.
 *
 * Behaviour copied from the real module (resources/src/jquery/jquery.makeCollapsible.js):
 *  - the togglers of a collapsible are found with $( '.mw-customtoggle-X' ), one collapsible at a
 *    time: an element with several such classes toggles every one of them on one click;
 *  - togglers get the class mw-customtoggle, tabindex 0 and aria-expanded="true" (never updated for
 *    custom togglers);
 *  - a click, or Enter or Space (keydown), toggles; a click on a link inside a toggler does not;
 *  - collapsing adds the class mw-collapsed and sets hidden="until-found" (or "hidden" in browsers
 *    without it) on the collapsible itself; expanding removes both;
 *  - an element with the class mw-collapsed starts collapsed; every collapsible gets mw-made-collapsible.
 * Not copied: a collapsible without any toggler gets a [hide] button there (the module's tests check
 * that this never happens) and here only a console warning.
 */
( function () {
	var hiddenValue = 'onbeforematch' in document.body ? 'until-found' : 'hidden';

	function toggle( el, collapse ) {
		el.classList.toggle( 'mw-collapsed', collapse );
		if ( collapse ) {
			el.setAttribute( 'hidden', hiddenValue );
		} else {
			el.removeAttribute( 'hidden' );
		}
	}

	document.querySelectorAll( '.mw-collapsible[id^="mw-customcollapsible-"]' ).forEach( function ( el ) {
		var togglers = document.getElementsByClassName( el.id.replace( 'mw-customcollapsible', 'mw-customtoggle' ) );
		if ( !togglers.length ) {
			console.warn( 'collapsible without a toggler (MediaWiki would add a [hide] button):', el.id );
			return;
		}
		Array.prototype.forEach.call( togglers, function ( t ) {
			t.classList.add( 'mw-customtoggle' );
			t.tabIndex = 0;
			t.setAttribute( 'aria-expanded', 'true' );
			function act( e ) {
				if ( e.type === 'keydown' && e.key !== 'Enter' && e.key !== ' ' ) {
					return;
				}
				if ( e.type === 'click' && e.target.nodeName === 'A' && e.target.getAttribute( 'href' ) ) {
					return;
				}
				e.preventDefault();
				e.stopPropagation();
				toggle( el, !el.classList.contains( 'mw-collapsed' ) );
			}
			t.addEventListener( 'click', act );
			t.addEventListener( 'keydown', act );
		} );
		el.classList.add( 'mw-made-collapsible' );
		if ( el.classList.contains( 'mw-collapsed' ) ) {
			toggle( el, true );
		}
	} );
}() );
