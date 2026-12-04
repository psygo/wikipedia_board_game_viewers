/*
 * Resizing the board viewers of src/ (every game, Go included) by their outer edges. Optional, like the arrow
 * keys: the viewer works without it, at the size its width= gives. On a wiki it is a gadget
 * (MediaWiki:Gadget-BoardResize.js) or a user script; see README.md.
 *
 * Near the left, right or bottom edge of a board the pointer becomes a resize cursor; dragging that edge
 * changes the width of the viewer's box, and the board follows, as its size is set from the box's width (a
 * container query: the cell is round( down, k cqw, 1px ), so it stays on whole pixels). An edge dragged
 * outwards makes the viewer bigger, inwards smaller; the edge follows the pointer when the box is centred (both
 * edges move) or anchored on the other side (a viewer floated right, dragged by its left edge). The bottom edge
 * keeps the board's proportions. A double click on an edge gives the viewer its own width back. The width
 * stays between 200 px and the column (the box has max-width: 100%), and is not remembered.
 *
 * The edge is a band of the board's wood, inside its border: the pieces' cells are left alone, so pressing a
 * piece to play (board-drag.js, goban-keys.js) is not taken for a resize.
 *
 * ES5, as gadgets are by default.
 */
( function () {
	var BOX = '.bv, .gbv'; // the viewers built on Module:BoardCommon, and the Go viewer
	var BOARD = '.bv-board, .gbv-board';
	var BAND = 8; // px: how deep the edge is, at most (no deeper than the board's wood, at least 5 px)
	var MIN = 200; // px: the narrowest a viewer can be made

	// The width the viewer may grow to: that of the element around it, but not of one that is only as wide as the
	// viewer (an inline-block or floated frame, such as the box of a picture in a timeline): its parent's, then.
	function roomOf( box ) {
		var p = box.parentNode;
		while ( p && p.nodeType === 1 && p.getBoundingClientRect && p.parentNode && p.parentNode.nodeType === 1 ) {
			var cs = window.getComputedStyle( p );
			if ( cs.display.indexOf( 'inline' ) === 0 || cs.cssFloat !== 'none' || cs.width === 'min-content' || /min-content|fit-content/.test( p.style.width ) ) {
				p = p.parentNode;
			} else {
				break;
			}
		}
		return p && p.getBoundingClientRect ? p.getBoundingClientRect().width : Infinity;
	}

	if ( !window.addEventListener || !document.documentElement.closest ) {
		return;
	}

	var css = document.createElement( 'style' );
	css.textContent =
		'.br-ew,.br-ew *{cursor:ew-resize!important}' +
		'.br-ns,.br-ns *{cursor:ns-resize!important}' +
		'.br-sizing,.br-sizing *{-webkit-user-select:none;user-select:none}';
	document.head.appendChild( css );

	var drag = null, hover = null, swallow = false;

	// the edge of the board under the pointer: 'left', 'right', 'bottom' or null
	function edgeAt( board, e ) {
		var r = board.getBoundingClientRect(), cs = getComputedStyle( board );
		var band = Math.max( 5, Math.min( BAND, parseFloat( cs.paddingLeft ) || 0 ) );
		var x = e.clientX, y = e.clientY;
		if ( x < r.left || x > r.right || y < r.top || y > r.bottom ) {
			return null;
		}
		if ( x - r.left < band ) {
			return 'left';
		}
		if ( r.right - x < band ) {
			return 'right';
		}
		if ( r.bottom - y < band ) {
			return 'bottom';
		}
		return null;
	}
	function boardOf( e ) {
		var board = e.target.closest && e.target.closest( BOARD );
		var box = board && board.closest( BOX );
		return box ? { board: board, box: box } : null;
	}
	// where the box stays put when its width changes: 'left', 'right' or 'center'
	function anchorOf( box ) {
		var cs = getComputedStyle( box ), l = parseFloat( cs.marginLeft ) || 0, r = parseFloat( cs.marginRight ) || 0;
		if ( cs.cssFloat === 'right' || cs.float === 'right' ) {
			return 'right';
		}
		if ( cs.cssFloat !== 'left' && cs.float !== 'left' && l > 1 && Math.abs( l - r ) <= 1 ) {
			return 'center';
		}
		return 'left';
	}
	// a viewer too narrow for the pills of captured pieces beside its buttons has them below (the class bv-lo; data-need is
	// the room they take, in rem, as the module works it out)
	function roomy( box ) {
		var need = parseFloat( box.getAttribute( 'data-need' ) ), rem = parseFloat( getComputedStyle( document.documentElement ).fontSize ) || 16;
		if ( need ) {
			box.classList.toggle( 'bv-lo', box.getBoundingClientRect().width < need * rem );
		}
	}
	function mark( el, edge ) {
		if ( !el ) {
			return;
		}
		el.classList.remove( 'br-ew', 'br-ns' );
		if ( edge ) {
			el.classList.add( edge === 'bottom' ? 'br-ns' : 'br-ew' );
		}
	}

	document.addEventListener( 'pointermove', function ( e ) {
		var w, dx, dy;
		if ( drag ) {
			dx = e.clientX - drag.x;
			dy = e.clientY - drag.y;
			if ( drag.edge === 'bottom' ) {
				w = drag.w + dy * drag.ratio; // the board's width for its new height
			} else {
				w = drag.w + ( drag.edge === 'left' ? -dx : dx ) * ( drag.anchor === 'center' ? 2 : 1 );
			}
			w = Math.max( MIN, Math.min( drag.max, Math.round( w ) ) );
			if ( Math.abs( dx ) > 2 || Math.abs( dy ) > 2 ) {
				drag.moved = true;
			}
			drag.box.style.width = w + 'px';
			roomy( drag.box );
			return;
		}
		var hit = boardOf( e ), edge = hit && edgeAt( hit.board, e );
		if ( hover && ( !hit || hover !== hit.board ) ) {
			mark( hover, null );
			hover = null;
		}
		if ( hit ) {
			mark( hit.board, edge );
			hover = edge ? hit.board : null;
		}
	} );

	// on the capture phase: a press on an edge does not reach the scripts that let the reader play
	document.addEventListener( 'pointerdown', function ( e ) {
		var hit, edge, r;
		if ( e.button > 0 || drag ) {
			return;
		}
		hit = boardOf( e );
		edge = hit && edgeAt( hit.board, e );
		if ( !edge ) {
			return;
		}
		e.preventDefault();
		e.stopPropagation();
		r = hit.board.getBoundingClientRect();
		var parent = roomOf( hit.box );
		drag = {
			box: hit.box, edge: edge, x: e.clientX, y: e.clientY, w: hit.box.getBoundingClientRect().width,
			ratio: r.width / r.height, anchor: anchorOf( hit.box ), max: Math.max( MIN, parent ), moved: false, id: e.pointerId
		};
		if ( hit.box.getAttribute( 'data-width' ) === null ) {
			hit.box.setAttribute( 'data-width', hit.box.style.width ); // its own width, for the double click
		}
		document.documentElement.classList.add( 'br-sizing', edge === 'bottom' ? 'br-ns' : 'br-ew' );
	}, true );

	function end() {
		if ( !drag ) {
			return;
		}
		// the click that ends a drag (it comes right after, if any) is not a click on the board
		swallow = drag.moved;
		setTimeout( function () {
			swallow = false;
		}, 0 );
		drag = null;
		document.documentElement.classList.remove( 'br-sizing', 'br-ns', 'br-ew' );
	}
	document.addEventListener( 'pointerup', end, true );
	document.addEventListener( 'pointercancel', end, true );
	document.addEventListener( 'click', function ( e ) {
		if ( swallow ) {
			swallow = false;
			e.preventDefault();
			e.stopPropagation();
		}
	}, true );

	// a double click on an edge: the viewer's own width again
	document.addEventListener( 'dblclick', function ( e ) {
		var hit = boardOf( e ), own;
		if ( hit && edgeAt( hit.board, e ) ) {
			own = hit.box.getAttribute( 'data-width' );
			if ( own !== null ) {
				hit.box.style.width = own;
				roomy( hit.box );
			}
			e.preventDefault();
		}
	}, true );
}() );
