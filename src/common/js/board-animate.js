/*
 * Moves the pieces of the board viewers of src/ (chess, shogi, xiangqi, janggi, checkers, backgammon, mahjong)
 * with a short slide, instead of making one disappear and another appear. Optional, like the arrow keys:
 * the viewer works without it. On a wiki it is a gadget (MediaWiki:Gadget-BoardAnimate.js) or a user
 * script; see README.md. The Go viewer has no moving pieces and does not need it.
 *
 * The modules draw every position of a game as pieces that a button shows or hides (MediaWiki's collapsible
 * elements): a piece that moves is one element hidden and another, of the same kind, shown. When a click
 * hides some pieces and shows others, this pairs each shown piece with the nearest hidden one of the same
 * kind (the same classes and the same character) on the same board and slides it from there to its own
 * square. It works in both directions, forward and back, and with a hit checker going to the bar. A piece
 * left without a partner of its kind is then paired with the nearest of its side (its colour class, or shogi's
 * sv-g): so a promotion slides too, and changes as it goes. A shogi piece dropped comes from its place in the
 * hand column, and goes back to it when the drop is undone. A captured piece stays under the one that takes it
 * and fades out as that one arrives (taken back, it fades in).
 * Mahjong draws a hand as one element: when a step swaps it for the next, the tiles of the two are compared, those
 * that stay put are left alone and the others are paired like pieces (a tile discarded slides from the hand to the
 * discards, the tile drawn into its place in the hand, its neighbours by one place).
 * A click that changes many pieces (⏮ ⏭) is not animated. Nothing is animated
 * for readers who prefer reduced motion.
 *
 * The slide is the Web Animations API on the CSS property translate, so it does not touch the pieces' own
 * transform (the shogi pieces of the second player are turned around by it) or their position.
 * ES5, as gadgets are by default.
 */
( function () {
	var PIECE = '.cv-p, .sv-p, .xv-p, .jv-p, .dv-p, .gv-c, .mj-t';
	var HAND = '.mj-hd'; // mahjong: a hand, one element whose tiles are compared with the hand it replaces
	var STONE = '.gbv-b, .gbv-w'; // the Go viewer's: they do not slide, but they can make a sound
	var DURATION = 300; // ms, unless the viewer says otherwise with animation= (its data-anim, in ms; 0: none)
	var MAX = 6; // pieces shown by one click, beyond which nothing is animated
	var MAXTILES = 16; // the same for mahjong, whose tiles move along in a sorted hand
	var EASE = 'cubic-bezier( 0.645, 0.045, 0.355, 1 )'; // ease-in-out cubic, as Lishogi's pieces move

	if ( !window.MutationObserver || !document.documentElement.animate ) {
		return;
	}
	var reduce = window.matchMedia && window.matchMedia( '(prefers-reduced-motion: reduce)' );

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
	// what a piece is: its classes (without the collapsible ones) and its character
	function kindOf( el ) {
		return el.className.replace( /\bmw-[\w-]+/g, '' ).replace( /\s+/g, ' ' ).trim() + '|' + el.textContent;
	}
	// whose it is: the class of its colour (shogi: sv-g, the second player's, or none), and what sort of piece
	var SIDE = /\b(?:cv|dv|gv)-[wb]\b|\bxv-[rb]\b|\bjv-(?:cho|han)\b|\bsv-g\b/;
	function sideOf( el ) {
		var m = SIDE.exec( el.className );
		return el.className.split( ' ' )[ 0 ] + ( m ? m[ 0 ] : '' );
	}
	// where it is, in px from the corner of the grid: the modules place pieces with left and top in em, and their
	// margins centre them in their cell (shogi: by the size of the piece) or stack them (backgammon: by the level)
	function placeOf( el ) {
		var cs = window.getComputedStyle( el ); // computed, so known for a hidden piece too
		var size = parseFloat( cs.fontSize );
		var x = parseFloat( el.style.left );
		var y = parseFloat( el.style.top );
		var hand = handOf( el );
		if ( hand ) { // a tile in a mahjong hand: placed from the hand's corner, on its top
			x += parseFloat( hand.style.left );
			y = ( isNaN( y ) ? 0 : y ) + parseFloat( hand.style.top );
		}
		if ( isNaN( x ) || isNaN( y ) || isNaN( size ) ) {
			return null;
		}
		return { x: x * size + ( parseFloat( cs.marginLeft ) || 0 ), y: y * size + ( parseFloat( cs.marginTop ) || 0 ) };
	}

	function slide( el, dx, dy, duration ) {
		el.style.zIndex = '3';
		var done = function () {
			el.style.zIndex = '';
			el.style.willChange = '';
		};
		// its own layer for the length of the slide, so that the board under it is not painted again at every frame
		el.style.willChange = 'translate';
		var a = el.animate(
			[ { translate: dx + 'px ' + dy + 'px' }, { translate: '0px 0px' } ],
			{ duration: duration, easing: EASE }
		);
		a.onfinish = done;
		a.oncancel = done;
	}


	// The sound, for the viewers that have sound=yes (their data-sound): a short tap made with the Web Audio API, no
	// file to load; a lower, longer one when a piece is taken. Off unless the viewer asks for it.
	var audio = null;
	function tap( when, low, strong ) {
		var Ctx = window.AudioContext || window.webkitAudioContext;
		if ( !Ctx ) {
			return;
		}
		audio = audio || new Ctx();
		if ( audio.state === 'suspended' && audio.resume ) {
			audio.resume();
		}
		var t = audio.currentTime + when / 1000;
		var len = Math.floor( audio.sampleRate * ( strong ? 0.09 : 0.05 ) );
		var buf = audio.createBuffer( 1, len, audio.sampleRate );
		var data = buf.getChannelData( 0 );
		for ( var i = 0; i < len; i++ ) {
			data[ i ] = ( Math.random() * 2 - 1 ) * Math.pow( 1 - i / len, 3 );
		}
		var noise = audio.createBufferSource();
		noise.buffer = buf;
		var band = audio.createBiquadFilter();
		band.type = 'bandpass';
		band.frequency.value = low;
		band.Q.value = 1.2;
		var gain = audio.createGain();
		gain.gain.value = strong ? 0.9 : 0.6;
		noise.connect( band );
		band.connect( gain );
		gain.connect( audio.destination );
		noise.start( t );
		var knock = audio.createOscillator();
		var level = audio.createGain();
		knock.frequency.setValueAtTime( low / 4, t );
		knock.frequency.exponentialRampToValueAtTime( low / 8, t + 0.06 );
		level.gain.setValueAtTime( strong ? 0.5 : 0.3, t );
		level.gain.exponentialRampToValueAtTime( 0.001, t + ( strong ? 0.12 : 0.07 ) );
		knock.connect( level );
		level.connect( audio.destination );
		knock.start( t );
		knock.stop( t + 0.14 );
	}
	// shown and hidden are the pieces of one click: a move shows one and hides one, a capture hides another
	// (Go: a stone shown, with or without the stones it takes); the click on ⏮ ⏭ (many pieces) is silent
	function sound( shown, hidden ) {
		var all = shown.concat( hidden );
		if ( !all.length || all.length > 2 * MAX ) {
			return;
		}
		var box = closest( all[ 0 ], '.bv, .gbv' );
		if ( !box || box.getAttribute( 'data-sound' ) !== 'yes' ) {
			return;
		}
		var go = matches( all[ 0 ], STONE );
		var ms = parseInt( box.getAttribute( 'data-anim' ), 10 );
		ms = isNaN( ms ) ? DURATION : ms;
		var late = go || ( reduce && reduce.matches ) ? 0 : ms * 0.7;
		// mahjong takes nothing: a draw or a call shows more tiles than it hides, and that is no capture
		var taken = go ? all.length > 1 : !box.classList.contains( 'mj' ) && shown.length !== hidden.length;
		tap( late, taken ? 700 : 1400, taken );
	}

	// The collapsible module toggles the elements of a button in separate listeners, and the browser runs the
	// observer between them: so the records are gathered, and handled once the click is over.
	var pending = [];
	var scheduled = false;

	function collect( records ) {
		records.forEach( function ( r ) {
			if ( r.target.nodeType === 1 && ( matches( r.target, PIECE ) || matches( r.target, STONE ) || matches( r.target, HAND ) ) ) {
				pending.push( { el: r.target, was: ( r.oldValue || '' ).split( /\s+/ ).indexOf( 'mw-collapsed' ) >= 0 } );
			}
		} );
		if ( pending.length && !scheduled ) {
			scheduled = true;
			// before the next frame is painted, so that no frame shows a piece on its new square before it slides
			var run = function () {
				var batch = pending;
				pending = [];
				scheduled = false;
				changed( batch );
			};
			if ( window.requestAnimationFrame ) {
				window.requestAnimationFrame( run );
			} else {
				setTimeout( run, 0 );
			}
		}
	}

	function changed( batch ) {
		var shown = [];
		var hidden = [];
		var seen = [];
		batch.forEach( function ( r ) {
			var el = r.el;
			if ( seen.indexOf( el ) >= 0 ) {
				return; // the first record of an element tells how it was
			}
			seen.push( el );
			var is = el.classList.contains( 'mw-collapsed' );
			if ( r.was && !is ) {
				shown.push( el );
			} else if ( !r.was && is ) {
				hidden.push( el );
			}
		} );
		sound( shown, hidden );
		var max = MAX;
		if ( shown.concat( hidden ).some( function ( el ) { return matches( el, HAND ); } ) ) {
			opened( shown, hidden );
			max = MAXTILES;
		}
		var first = shown[ 0 ] || hidden[ 0 ];
		if ( ( reduce && reduce.matches ) || !first || shown.length > max || hidden.length > max + 1 || matches( first, STONE ) ) {
			return;
		}
		var usedShown = [];
		var usedHidden = [];
		var movers = [];
		// the pairs of a shown and a hidden piece that are alike (same: kindOf or sideOf), nearest first
		function pairsBy( same ) {
			var pairs = [];
			shown.forEach( function ( s ) {
				var to = placeOf( s );
				var grid = closest( s, '.bv-grid' );
				if ( !to || !grid || usedShown.indexOf( s ) >= 0 ) {
					return;
				}
				var key = same( s );
				hidden.forEach( function ( h ) {
					var from = placeOf( h );
					if ( from && usedHidden.indexOf( h ) < 0 && closest( h, '.bv-grid' ) === grid && same( h ) === key ) {
						var dx = from.x - to.x;
						var dy = from.y - to.y;
						// a piece of the same side on the very square is not the one that moved
						if ( same === sideOf && h.style.left === s.style.left && h.style.top === s.style.top ) {
							return;
						}
						pairs.push( { s: s, h: h, dx: dx, dy: dy, d: dx * dx + dy * dy } );
					}
				} );
			} );
			return pairs.sort( function ( a, b ) {
				return a.d - b.d;
			} );
		}
		pairsBy( kindOf ).concat( pairsBy( sideOf ) ).forEach( function ( p ) {
			if ( usedShown.indexOf( p.s ) < 0 && usedHidden.indexOf( p.h ) < 0 ) {
				usedShown.push( p.s );
				usedHidden.push( p.h );
				var ms = msOf( p.s );
				if ( p.d > 0 && ms > 0 ) {
					slide( p.s, p.dx, p.dy, ms );
					movers.push( { s: p.s, h: p.h, ms: ms, to: placeOf( p.s ), from: placeOf( p.h ) } );
				}
			}
		} );
		// a piece taken: it stays under the one that takes it, and fades when that one arrives; taken back, it
		// comes back as the other leaves
		movers.forEach( function ( m ) {
			shown.forEach( function ( s ) {
				if ( usedShown.indexOf( s ) < 0 && closest( s, '.bv-grid' ) === closest( m.s, '.bv-grid' ) && near( placeOf( s ), m.from ) ) {
					usedShown.push( s );
					fade( s, 0, 1, 0, m.ms * 0.5 );
				}
			} );
			hidden.forEach( function ( h ) {
				if ( usedHidden.indexOf( h ) < 0 && closest( h, '.bv-grid' ) === closest( m.s, '.bv-grid' ) && near( placeOf( h ), m.to ) ) {
					usedHidden.push( h );
					ghost( h, m.ms );
				}
			} );
		} );
		// shogi: a piece dropped comes from its place in the hand column, and an undone drop goes back to it
		shown.forEach( function ( s ) {
			var from = usedShown.indexOf( s ) < 0 && handPiece( s ), ms = msOf( s ), a, b;
			if ( from && ms ) {
				a = from.getBoundingClientRect();
				b = s.getBoundingClientRect();
				slide( s, a.left - b.left, a.top - b.top, ms );
			}
		} );
		hidden.forEach( function ( h ) {
			var to = usedHidden.indexOf( h ) < 0 && handPiece( h ), ms = msOf( h ), copy, a, b;
			if ( to && ms ) {
				copy = ghost( h, ms );
				a = copy.getBoundingClientRect();
				b = to.getBoundingClientRect();
				copy.style.zIndex = '3';
				copy.animate( [ { translate: '0px 0px' }, { translate: ( b.left - a.left ) + 'px ' + ( b.top - a.top ) + 'px' } ], { duration: ms, easing: EASE, fill: 'forwards' } );
			}
		} );
	}
	// the mahjong hand a tile is in, or null
	function handOf( el ) {
		var up = el.parentNode;
		return up && up.nodeType === 1 && matches( up, HAND ) ? up : null;
	}
	// mahjong: the hands of a click, shown and hidden, give way to their tiles; a tile at the same place and of the
	// same kind in the hand hidden and the hand shown at the same place (the same player's) has not moved
	function opened( shown, hidden ) {
		var showing = shown.filter( function ( el ) { return matches( el, HAND ); } );
		var hiding = hidden.filter( function ( el ) { return matches( el, HAND ); } );
		function tiles( hand ) {
			return Array.prototype.slice.call( hand.children ).filter( function ( t ) { return matches( t, PIECE ); } );
		}
		function out( list, el ) {
			list.splice( list.indexOf( el ), 1 );
		}
		showing.forEach( function ( hs ) {
			var a = tiles( hs ), b = [], i, j;
			for ( i = 0; i < hiding.length; i++ ) {
				if ( hiding[ i ].style.left === hs.style.left && hiding[ i ].style.top === hs.style.top && hiding[ i ].parentNode === hs.parentNode ) {
					b = tiles( hiding[ i ] );
					out( hidden, hiding[ i ] );
					hiding.splice( i, 1 );
					break;
				}
			}
			for ( i = a.length - 1; i >= 0; i-- ) {
				for ( j = 0; j < b.length; j++ ) {
					if ( b[ j ].style.left === a[ i ].style.left && kindOf( b[ j ] ) === kindOf( a[ i ] ) ) {
						a.splice( i, 1 );
						b.splice( j, 1 );
						break;
					}
				}
			}
			out( shown, hs );
			Array.prototype.push.apply( shown, a );
			Array.prototype.push.apply( hidden, b );
		} );
		hiding.forEach( function ( hh ) {
			out( hidden, hh );
			Array.prototype.push.apply( hidden, tiles( hh ) );
		} );
	}
	// the slide time of the piece's viewer, in ms
	function msOf( el ) {
		var box = closest( el, '.bv' ), ms = box ? parseInt( box.getAttribute( 'data-anim' ), 10 ) : NaN;
		return isNaN( ms ) ? DURATION : ms;
	}
	// a shogi piece's place in the hand column shown (the viewer draws a place for every kind, faded when there is
	// none), or null
	function handPiece( el ) {
		var grid = matches( el, '.sv-p' ) && closest( el, '.bv-grid' ), cols, i, j, places, kind;
		if ( !grid ) {
			return null;
		}
		cols = grid.querySelectorAll( '.sv-hw' );
		kind = kindOf( el );
		for ( i = 0; i < cols.length; i++ ) {
			if ( !cols[ i ].classList.contains( 'mw-collapsed' ) ) {
				places = cols[ i ].querySelectorAll( '.sv-hs > .sv-p' );
				for ( j = 0; j < places.length; j++ ) {
					if ( kindOf( places[ j ] ) === kind ) {
						return places[ j ];
					}
				}
			}
		}
		return null;
	}
	function near( a, b ) {
		return a && b && Math.abs( a.x - b.x ) < 1 && Math.abs( a.y - b.y ) < 1;
	}
	function fade( el, from, to, delay, duration ) {
		el.animate( [ { opacity: from }, { opacity: to } ], { duration: duration, delay: delay, easing: 'ease-out' } );
	}
	// a copy of a piece that has just been hidden, kept on its square for the length of the slide, then faded out
	function ghost( el, ms ) {
		var copy = el.cloneNode( true );
		copy.className = copy.className.replace( /\bmw-[\w-]+/g, '' );
		copy.removeAttribute( 'id' );
		copy.style.pointerEvents = 'none';
		copy.setAttribute( 'aria-hidden', 'true' );
		el.parentNode.insertBefore( copy, el );
		var a = copy.animate( [ { opacity: 1 }, { opacity: 1, offset: 0.6 }, { opacity: 0 } ], { duration: ms, easing: 'ease-out' } );
		var remove = function () {
			if ( copy.parentNode ) {
				copy.parentNode.removeChild( copy );
			}
		};
		a.onfinish = remove;
		a.oncancel = remove;
		return copy;
	}

	new MutationObserver( collect ).observe( document.body, {
		attributes: true,
		attributeFilter: [ 'class' ],
		attributeOldValue: true,
		subtree: true
	} );
}() );
