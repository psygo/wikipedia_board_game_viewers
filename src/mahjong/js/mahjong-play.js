/*
 * Free play for the mahjong viewer of src/mahjong/: the reader plays on from any step of a round. Optional, like the
 * other scripts: the viewer works without it. On a wiki it is a gadget (MediaWiki:Gadget-MahjongPlay.js) or a user script;
 * see README.md.
 *
 * Click a tile, then click it again: the first click starts the play from the step shown (a layer over the table with
 * every hand face up, as in the record) and lifts the tile; the second discards it. Buttons under the table do the rest:
 * the next player draws, a player calls pon, chi or kan on the discard, or declares ron or tsumo when the hand is complete.
 * The loop arrow in the second row of buttons, under those that step (or any button of the viewer, an arrow key, Escape) goes back to the record.
 *
 * The wall: a log holds the tiles drawn up to the end of the round, not the ones that would have come after a different
 * discard, so the draws of the play come from the tiles not on the table (the hands, the melds, the discards and the dora
 * indicators are all known: the 136 tiles less those), shuffled. The count of tiles left is the record's.
 *
 * Simplified: the three players around the discarder may call, in any order and one at a time; a call is allowed on any
 * tile (no furiten, no riichi lock), riichi and closed or added kans are not offered, a hand wins when it is complete
 * (four sets and a pair, seven pairs or thirteen orphans) whatever its yaku, and nothing is scored.
 *
 * What it reads is written by Module:MahjongViewer (play=yes, the default): every step as a hidden element
 * (class bv-pos, data-pos: numbers, documented in the module). ES5, as gadgets are by default.
 */
( function () {
	var SUIT = [ '', 'm', 'p', 's', 'z' ];
	var NUMERAL = [ '一', '二', '三', '四', '五', '六', '七', '八', '九' ];
	var HONOR = [ '東', '南', '西', '北', '白', '發', '中' ];
	var WINDS = [ 'East', 'South', 'West', 'North' ];
	var KIND = [ '', 'pon', 'chi', 'kan', 'kan', 'kan' ];
	var HOW = [ '', 'y', 'k', 'x' ];

	/* ------------------------------------------------------------------------------------------ the rules */
	// a tile is 11 to 19 (characters), 21 to 29 (circles), 31 to 39 (bamboo), 41 to 47 (winds, dragons), 51 to 53 (red fives)
	function kindOf( t ) {
		return t > 50 ? ( t - 50 ) * 10 + 5 : t;
	}
	// 0 to 33
	function index( t ) {
		var k = kindOf( t ), s = Math.floor( k / 10 ), n = k % 10;
		return s === 4 ? 27 + n - 1 : ( s - 1 ) * 9 + n - 1;
	}
	function sortKey( t ) {
		return t > 50 ? kindOf( t ) - 0.5 : t;
	}
	function byKey( a, b ) {
		return sortKey( a ) - sortKey( b );
	}
	function name( t ) {
		var k = kindOf( t ), s = Math.floor( k / 10 ), n = k % 10;
		return s === 4 ? [ 'East', 'South', 'West', 'North', 'white', 'green', 'red' ][ n - 1 ] : n + SUIT[ s ];
	}
	function counts( tiles ) {
		var c = [], i;
		for ( i = 0; i < 34; i++ ) {
			c[ i ] = 0;
		}
		tiles.forEach( function ( t ) {
			c[ index( t ) ]++;
		} );
		return c;
	}
	// can what is left in c be split in sets (three alike, or three in a row)?
	function setsOk( c, i ) {
		var ok;
		while ( i < 34 && c[ i ] === 0 ) {
			i++;
		}
		if ( i >= 34 ) {
			return true;
		}
		if ( c[ i ] >= 3 ) {
			c[ i ] -= 3;
			ok = setsOk( c, i );
			c[ i ] += 3;
			if ( ok ) {
				return true;
			}
		}
		if ( i < 27 && i % 9 <= 6 && c[ i + 1 ] > 0 && c[ i + 2 ] > 0 ) {
			c[ i ]--;
			c[ i + 1 ]--;
			c[ i + 2 ]--;
			ok = setsOk( c, i );
			c[ i ]++;
			c[ i + 1 ]++;
			c[ i + 2 ]++;
			return ok;
		}
		return false;
	}
	// a complete hand: the tiles (14 less 3 for each meld), four sets (less the melds) and a pair, or seven pairs, or thirteen orphans
	function isWin( tiles, melds ) {
		var c = counts( tiles ), i, pairs = 0, orphans = 0, extra = false;
		if ( tiles.length !== 14 - 3 * melds ) {
			return false;
		}
		for ( i = 0; i < 34; i++ ) {
			if ( c[ i ] >= 2 ) {
				c[ i ] -= 2;
				if ( setsOk( c, 0 ) ) {
					c[ i ] += 2;
					return true;
				}
				c[ i ] += 2;
			}
		}
		if ( melds === 0 ) {
			for ( i = 0; i < 34; i++ ) {
				pairs += c[ i ] === 2 ? 1 : 0;
			}
			if ( pairs === 7 ) {
				return true;
			}
			[ 0, 8, 9, 17, 18, 26, 27, 28, 29, 30, 31, 32, 33 ].forEach( function ( j ) {
				orphans += c[ j ] > 0 ? 1 : 0;
				extra = extra || c[ j ] === 2;
			} );
			return orphans === 13 && extra;
		}
		return false;
	}

	/* ------------------------------------------------------------------------------------------ the state */
	// from a step's data (numbers: see the module)
	function parse( text ) {
		var a = JSON.parse( text ), st = {
			dealer: a[ 0 ], next: a[ 1 ], left: a[ 2 ], sticks: a[ 3 ], shown: a[ 4 ], over: a[ 5 ] === 1, ld: a[ 6 ] >= 0 ? { p: a[ 6 ], t: a[ 7 ] } : null,
			dora: a[ 8 ].slice(), g: { LW: a[ 9 ][ 0 ], W: a[ 9 ][ 1 ], TH: a[ 9 ][ 2 ], SIDE: a[ 9 ][ 3 ], GAP: a[ 9 ][ 4 ], MGAP: a[ 9 ][ 5 ], ROW: a[ 9 ][ 6 ], BH: a[ 9 ][ 7 ], TOP: a[ 9 ][ 8 ] },
			players: [], wall: null, result: null
		}, p, q, m, i, mm;
		for ( p = 0; p < 4; p++ ) {
			q = a[ 10 + p ];
			m = [];
			q[ 2 ].forEach( function ( x ) {
				mm = { kind: KIND[ x[ 0 ] ], width: x[ 1 ], offset: x[ 2 ], places: [] };
				for ( i = 3; i < x.length; i += 3 ) {
					mm.places.push( [ x[ i ], x[ i + 1 ], HOW[ x[ i + 2 ] ] ] );
				}
				m.push( mm );
			} );
			st.players.push( {
				hand: q[ 0 ].slice(), drawn: q[ 1 ] || 0, melds: m,
				pond: q[ 3 ].map( function ( d ) {
					return [ d % 100, d % 200 >= 100 ? 'y' : '', d >= 200 ? 'g' : '' ];
				} ),
				score: q[ 4 ], riichi: q[ 5 ] === 1
			} );
		}
		return st;
	}
	function seat( st, p ) {
		return WINDS[ ( p - st.dealer + 4 ) % 4 ];
	}
	// the player who holds a tile to discard (14 tiles counting a kan as three), or -1
	function actor( st ) {
		var p, pl;
		for ( p = 0; p < 4; p++ ) {
			pl = st.players[ p ];
			if ( pl.hand.length + ( pl.drawn ? 1 : 0 ) + 3 * pl.melds.length === 14 ) {
				return p;
			}
		}
		return -1;
	}
	// the tiles that are not on the table, shuffled: the wall of the play
	function buildWall( st, random ) {
		var have = {}, pool = [], k, n, i, j, tmp;
		function known( t ) {
			have[ t ] = ( have[ t ] || 0 ) + 1;
		}
		st.players.forEach( function ( pl ) {
			pl.hand.forEach( known );
			if ( pl.drawn ) {
				known( pl.drawn );
			}
			pl.melds.forEach( function ( m ) {
				m.places.forEach( function ( pc ) {
					known( pc[ 1 ] );
				} );
			} );
			pl.pond.forEach( function ( d ) {
				known( d[ 0 ] );
			} );
		} );
		st.dora.slice( 0, st.shown ).forEach( known );
		[ 11, 21, 31, 41 ].forEach( function ( base ) {
			for ( k = 0; k < 9 && ( base < 41 || k < 7 ); k++ ) {
				n = base + k;
				// the red five is one of the four fives of its suit
				for ( i = 0; i < ( n % 10 === 5 && base < 41 ? 3 : 4 ); i++ ) {
					pool.push( n );
				}
				if ( n % 10 === 5 && base < 41 ) {
					pool.push( 50 + ( n - n % 10 ) / 10 );
				}
			}
		} );
		pool = pool.filter( function ( t ) {
			if ( have[ t ] > 0 ) {
				have[ t ]--;
				return false;
			}
			return true;
		} );
		for ( i = pool.length - 1; i > 0; i-- ) {
			j = Math.floor( ( random || Math.random )() * ( i + 1 ) );
			tmp = pool[ i ];
			pool[ i ] = pool[ j ];
			pool[ j ] = tmp;
		}
		return pool;
	}
	function takeFromWall( st, random ) {
		if ( !st.wall ) {
			st.wall = buildWall( st, random );
		}
		return st.wall.pop() || 0;
	}
	function settle( pl ) {
		if ( pl.drawn ) {
			pl.hand.push( pl.drawn );
			pl.hand.sort( byKey );
			pl.drawn = 0;
		}
	}

	// what can be done now, as { label, key, run( random ) }
	function options( st ) {
		var out = [], a = actor( st ), pl, q, c, t, k, n, step;
		if ( st.over ) {
			return out;
		}
		if ( a >= 0 ) {
			pl = st.players[ a ];
			if ( isWin( pl.hand.concat( pl.drawn ? [ pl.drawn ] : [] ), pl.melds.length ) ) {
				out.push( { label: seat( st, a ) + ': tsumo', run: function () {
					st.over = true;
					st.result = seat( st, a ) + ' wins by tsumo';
				} } );
			}
			return out;
		}
		if ( st.ld ) {
			t = st.ld.t;
			k = kindOf( t );
			for ( step = 1; step <= 3; step++ ) {
				q = ( st.ld.p + step ) % 4;
				c = st.players[ q ];
				if ( isWin( c.hand.concat( [ t ] ), c.melds.length ) ) {
					out.push( { label: seat( st, q ) + ': ron', run: ron( st, q ) } );
				}
				n = c.hand.filter( function ( x ) {
					return kindOf( x ) === k;
				} );
				if ( n.length >= 2 ) {
					out.push( { label: seat( st, q ) + ': pon', run: call( st, q, 'pon', n.slice( 0, 2 ) ) } );
				}
				if ( n.length >= 3 ) {
					out.push( { label: seat( st, q ) + ': kan', run: call( st, q, 'kan', n.slice( 0, 3 ) ) } );
				}
				if ( step === 1 && k < 40 ) {
					chiOptions( st, q, t ).forEach( function ( own ) {
						out.push( { label: seat( st, q ) + ': chi ' + own.map( name ).join( ' ' ), run: call( st, q, 'chi', own ) } );
					} );
				}
			}
		}
		if ( st.next >= 0 ) {
			out.push( st.left > 0 ? { label: seat( st, st.next ) + ' draws', run: function ( random ) {
				var pl2 = st.players[ st.next ];
				pl2.drawn = takeFromWall( st, random );
				st.left--;
				st.ld = null;
				st.next = -1;
			} } : { label: 'Exhaustive draw', run: function () {
				st.over = true;
				st.result = 'Exhaustive draw';
			} } );
		}
		return out;
	}
	// the pairs of tiles of the hand that make a run with the tile t
	function chiOptions( st, q, t ) {
		var hand = st.players[ q ].hand, k = kindOf( t ), out = [], seen = {};
		function find( kind ) {
			var i;
			for ( i = 0; i < hand.length; i++ ) {
				if ( kindOf( hand[ i ] ) === kind ) {
					return hand[ i ];
				}
			}
			return 0;
		}
		[ [ -2, -1 ], [ -1, 1 ], [ 1, 2 ] ].forEach( function ( d ) {
			var lo = k + d[ 0 ], hi = k + d[ 1 ], a, b;
			if ( Math.floor( lo / 10 ) !== Math.floor( k / 10 ) || Math.floor( hi / 10 ) !== Math.floor( k / 10 ) || lo % 10 < 1 || hi % 10 > 9 ) {
				return;
			}
			a = find( lo );
			b = find( hi );
			if ( a && b && !seen[ a + ',' + b ] ) {
				seen[ a + ',' + b ] = true;
				out.push( [ a, b ] );
			}
		} );
		return out;
	}
	function ron( st, q ) {
		return function () {
			st.over = true;
			st.result = seat( st, q ) + ' wins by ron from ' + seat( st, st.ld.p );
		};
	}
	// a call on the last discard: the tiles of the hand that go with it, laid down as the record lays a call
	function call( st, q, what, own ) {
		return function ( random ) {
			var pl = st.players[ q ], from = st.players[ st.ld.p ], t = st.ld.t, g = st.g, places = [], x = 0, k = 1, n = own.length, at, d, i, offset = 0, idx;
			from.pond.pop();
			own.forEach( function ( o ) {
				idx = pl.hand.indexOf( o );
				pl.hand.splice( idx, 1 );
			} );
			own = own.slice().sort( byKey );
			if ( what === 'chi' ) {
				places = [ [ 0, t, 'y' ], [ g.SIDE, own[ 0 ], '' ], [ g.SIDE + 1, own[ 1 ], '' ] ];
				x = g.SIDE + 2;
			} else {
				d = ( st.ld.p - q + 4 ) % 4; // 3 on the left, 2 across, 1 on the right
				at = d === 3 ? 1 : ( d === 2 ? 2 : n + 1 );
				x = 0;
				for ( i = 1; i <= n + 1; i++ ) {
					if ( i === at ) {
						places.push( [ x, t, 'y' ] );
						x += g.SIDE;
					} else {
						places.push( [ x, own[ k - 1 ], '' ] );
						k++;
						x += 1;
					}
				}
			}
			pl.melds.forEach( function ( m ) {
				offset += m.width + g.MGAP;
			} );
			pl.melds.push( { kind: what, places: places, width: x, offset: offset } );
			st.ld = null;
			st.next = -1;
			if ( what === 'kan' ) {
				// a tile from the dead wall, and the next dora indicator turned
				pl.drawn = takeFromWall( st, random );
				st.left--;
				if ( st.shown < 5 ) {
					st.dora[ st.shown ] = takeFromWall( st, random );
					st.shown++;
				}
			}
		};
	}
	// discard the tile at i in the hand of p, or the tile drawn (i = -1)
	function discard( st, p, i ) {
		var pl = st.players[ p ], t, g = '';
		if ( i < 0 ) {
			t = pl.drawn;
			pl.drawn = 0;
			g = 'g';
		} else {
			t = pl.hand.splice( i, 1 )[ 0 ];
			settle( pl );
		}
		pl.pond.push( [ t, '', g ] );
		st.ld = { p: p, t: t };
		st.next = ( p + 1 ) % 4;
	}

	/* ------------------------------------------------------------------------------------------ for the tests */
	var API = {
		kindOf: kindOf, index: index, isWin: isWin, parse: parse, actor: actor, options: options, discard: discard,
		buildWall: buildWall, name: name, seat: seat
	};
	if ( typeof module !== 'undefined' && module.exports ) {
		module.exports = API;
	}
	if ( typeof document === 'undefined' ) {
		return;
	}

	/* ------------------------------------------------------------------------------------------ the page */
	var css = document.createElement( 'style' );
	css.textContent =
		'.mjp-on .bv-grid>.mj-t,.mjp-on .bv-grid>.mj-hd,.mjp-on .bv-grid>.mj-sc,.mjp-on .bv-grid>.mj-rs,.mjp-on .bv-grid>.mj-h{visibility:hidden}' +
		'.mjp-layer{position:absolute;left:0;top:0;width:100%;height:100%;-webkit-user-select:none;user-select:none}' +
		'.mjp-a{cursor:pointer}' +
		'.mjp-sel{margin-top:-.35em}' +
		'.mjp-msg{display:flex;flex-wrap:wrap;gap:.4em;justify-content:center;margin:.4em 0;font-size:.9rem}' +
		'.mjp-msg:empty{display:none}' +
		'.mjp-msg span{width:100%;text-align:center}' +
		'.mjp-msg button{font:inherit;cursor:pointer}' +
		'.bv-bc{position:relative}' +
		'.mjp-back{padding:0;border:0;background:none}' +
		'.mjp-back svg{width:1.1rem;height:1.1rem}' +
		'.mjp-back path{fill:none;stroke:currentColor;stroke-width:2.6;stroke-linecap:round}' +
		'.mjp-back path+path{fill:currentColor;stroke:none}';
	document.head.appendChild( css );

	var active = [];

	function closest( el, selector ) {
		var f;
		while ( el && el.nodeType === 1 ) {
			f = el.matches || el.msMatchesSelector;
			if ( f.call( el, selector ) ) {
				return el;
			}
			el = el.parentNode;
		}
		return null;
	}
	function num( x ) {
		return String( Math.round( x * 100 ) / 100 );
	}
	function thousands( n ) {
		var s = String( Math.abs( n ) ).replace( /\B(?=(\d{3})+$)/g, ',' );
		return ( n < 0 ? '−' : '' ) + s;
	}
	function el( tag, cls, parent ) {
		var e = document.createElement( tag );
		e.className = cls;
		if ( parent ) {
			parent.appendChild( e );
		}
		return e;
	}
	// a tile (or its back, t = 0) at x, y in tiles; flags: 'y' on its side, 'g' the tile drawn
	function tile( parent, t, flags, x, y ) {
		var k, s, n, e, f;
		if ( !t ) {
			e = el( 'span', 'mj-t mj-x', parent );
		} else {
			k = kindOf( t );
			s = Math.floor( k / 10 );
			n = k % 10;
			e = el( 'span', 'mj-t mj-' + SUIT[ s ] + n + ( t > 50 ? ' mj-0' : '' ) + ( flags.indexOf( 'g' ) >= 0 ? ' mj-g' : '' ) + ( flags.indexOf( 'y' ) >= 0 ? ' mj-y' : '' ), parent );
			f = s === 1 ? NUMERAL[ n - 1 ] : ( s === 4 ? HONOR[ n - 1 ] : '' );
			if ( f ) {
				el( 'i', '', e ).textContent = f;
			}
		}
		e.style.left = num( x ) + 'em';
		e.style.top = num( y ) + 'em';
		return e;
	}
	// the arrow back to the record: an open circle, clockwise
	function backButton( onclick ) {
		var NS = 'http://www.w3.org/2000/svg', b = document.createElement( 'button' ), svg = document.createElementNS( NS, 'svg' ), arc, head;
		b.type = 'button';
		b.className = 'bv-btn mjp-back bv-off';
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

	// the loop arrow in the second row of the viewer (toolbar=yes): always there, on once the reader has played
	function arrow( S, on ) {
		var row = S.box.querySelector( '.bv-tools' );
		if ( !row ) {
			return;
		}
		if ( !S.btn ) {
			// a copy of the viewer made after the arrow was drawn (a timeline's views) already has it: it is taken up again
			S.btn = row.querySelector( '.mjp-back' ) || row.appendChild( backButton( function () {
				reset( S );
			} ) );
			S.btn.onclick = function () {
				reset( S );
			};
		}
		S.btn.disabled = !on;
		S.btn.classList[ on ? 'remove' : 'add' ]( 'bv-off' );
	}

	function get( box ) {
		if ( box.__mjp !== undefined ) {
			return box.__mjp;
		}
		var grid = box.querySelector( '.bv-grid' );
		// only a mahjong viewer (the other games' viewers have a .bv-pos too: board-drag.js plays those)
		box.__mjp = grid && /(?:^|\s)mj(?:\s|$)/.test( box.className ) && box.querySelector( '.bv-pos' ) ? { box: box, grid: grid, st: null, layer: null, msg: null, back: null, sel: null, last: null, payload: null } : null;
		return box.__mjp;
	}
	// the step shown by the record
	function sync( S ) {
		if ( S.layer ) {
			return true;
		}
		var e = S.grid.querySelector( '.bv-pos:not(.mw-collapsed)' ), p = e && e.getAttribute( 'data-pos' );
		if ( !p ) {
			return false;
		}
		if ( p !== S.payload ) {
			S.payload = p;
			S.st = parse( p );
		}
		return true;
	}

	function draw( S ) {
		var st = S.st, g = st.g, L = S.layer, a = actor( st ), i, p, pl, y, x, r, yr, side, e, last = null;
		L.textContent = '';
		for ( i = 0; i < 5; i++ ) {
			tile( L, i < st.shown ? st.dora[ i ] : 0, '', g.LW + i, 0 );
		}
		for ( p = 0; p < 4; p++ ) {
			pl = st.players[ p ];
			y = g.TOP + p * g.BH;
			pl.hand.forEach( function ( t, j ) {
				e = tile( L, t, '', g.LW + j, y );
				if ( p === a ) {
					e.className += ' mjp-a' + ( S.sel && S.sel.p === p && S.sel.i === j ? ' mjp-sel' : '' );
					e.setAttribute( 'data-p', p );
					e.setAttribute( 'data-i', j );
				}
			} );
			if ( pl.drawn ) {
				e = tile( L, pl.drawn, '', g.LW + pl.hand.length + g.GAP, y );
				if ( p === a ) {
					e.className += ' mjp-a' + ( S.sel && S.sel.p === p && S.sel.i === -1 ? ' mjp-sel' : '' );
					e.setAttribute( 'data-p', p );
					e.setAttribute( 'data-i', -1 );
				}
			}
			pl.melds.forEach( function ( m ) {
				var mx = g.W - m.offset - m.width;
				m.places.forEach( function ( pc ) {
					if ( pc[ 2 ] === 'y' ) {
						tile( L, pc[ 1 ], 'y', mx + pc[ 0 ] + 0.2, y + g.TH - 1 - 0.2 );
					} else if ( pc[ 2 ] === 'k' ) {
						tile( L, pc[ 1 ], 'y', mx + pc[ 0 ] + 0.2, y - 1 + g.TH - 1 - 0.2 );
					} else {
						tile( L, pc[ 2 ] === 'x' ? 0 : pc[ 1 ], '', mx + pc[ 0 ], y );
					}
				} );
			} );
			x = g.LW;
			r = 0;
			pl.pond.forEach( function ( d, j ) {
				var row = Math.floor( j / g.ROW ), tx, ty;
				if ( row !== r ) {
					r = row;
					x = g.LW;
				}
				yr = y + g.TH + 0.25 + row * g.TH;
				side = d[ 1 ] === 'y';
				tx = side ? x + 0.2 : x;
				ty = side ? yr + g.TH - 1 - 0.2 : yr;
				tile( L, d[ 0 ], d[ 1 ] + d[ 2 ], tx, ty );
				if ( st.ld && st.ld.p === p && j === pl.pond.length - 1 ) {
					last = { x: tx, y: ty, side: side };
				}
				x += side ? g.SIDE : 1;
			} );
			e = el( 'span', 'mj-sc', L );
			e.style.left = '0em';
			e.style.top = num( y + g.TH + 0.15 ) + 'em';
			el( 'i', '', e ).textContent = thousands( pl.score );
			if ( pl.riichi ) {
				e = el( 'span', 'mj-rs', L );
				e.style.left = '0.2em';
				e.style.top = num( y + g.TH + 0.85 ) + 'em';
			}
		}
		if ( last ) {
			e = el( 'span', 'mj-h' + ( last.side ? ' mj-y' : '' ), L );
			e.style.left = num( last.x ) + 'em';
			e.style.top = num( last.y ) + 'em';
		}
		message( S );
	}
	// the buttons (and the result) under the table
	function message( S ) {
		var st = S.st;
		if ( !S.msg ) {
			S.msg = el( 'div', 'mjp-msg', S.box.querySelector( '.bv-frame' ) );
			S.msg.setAttribute( 'aria-live', 'polite' );
		}
		S.msg.textContent = '';
		if ( st.result ) {
			el( 'span', '', S.msg ).textContent = st.result;
		}
		options( st ).forEach( function ( o ) {
			var b = el( 'button', '', S.msg );
			b.type = 'button';
			b.textContent = o.label;
			b.onclick = function () {
				o.run();
				S.sel = null;
				S.branched = true;
				draw( S );
			};
		} );
		if ( S.branched ) {
			arrow( S, true );
		}
	}
	function start( S ) {
		if ( S.layer ) {
			return;
		}
		S.layer = el( 'span', 'mjp-layer', S.grid );
		S.box.className += ' mjp-on';
		active.push( S );
	}
	function reset( S ) {
		if ( !S.layer ) {
			return;
		}
		S.layer.parentNode.removeChild( S.layer );
		if ( S.msg ) {
			S.msg.parentNode.removeChild( S.msg );
		}
		S.layer = S.msg = S.sel = S.st = S.payload = null;
		arrow( S, false );
		S.branched = false;
		S.box.className = S.box.className.replace( /\s*\bmjp-on\b/, '' );
		active.splice( active.indexOf( S ), 1 );
	}

	document.addEventListener( 'click', function ( e ) {
		var box = closest( e.target, '.bv' ), S = box && get( box ), tileEl, p, i;
		if ( !S || closest( e.target, '.bv-grid' ) !== S.grid || !sync( S ) ) {
			return;
		}
		tileEl = closest( e.target, '.mj-t' );
		if ( !tileEl ) {
			return;
		}
		if ( !S.layer ) {
			// the play starts: the layer is drawn, and the tile pressed (if it is one to discard) is lifted
			start( S );
			draw( S );
			tileEl = document.elementFromPoint( e.clientX, e.clientY );
			tileEl = tileEl && closest( tileEl, '.mjp-a' );
			if ( tileEl ) {
				S.sel = { p: +tileEl.getAttribute( 'data-p' ), i: +tileEl.getAttribute( 'data-i' ) };
				draw( S );
			}
			return;
		}
		tileEl = closest( e.target, '.mjp-a' );
		if ( !tileEl ) {
			if ( S.sel ) {
				S.sel = null;
				draw( S );
			}
			return;
		}
		p = +tileEl.getAttribute( 'data-p' );
		i = +tileEl.getAttribute( 'data-i' );
		if ( S.sel && S.sel.p === p && S.sel.i === i ) {
			discard( S.st, p, i );
			S.sel = null;
			S.branched = true;
		} else {
			S.sel = { p: p, i: i };
		}
		draw( S );
	} );
	// a button of the viewer, an arrow key or Escape: back to the record
	document.addEventListener( 'click', function ( e ) {
		if ( active.length && closest( e.target, '.bv [class*="mw-customtoggle-"]' ) ) {
			active.slice().forEach( reset );
		}
	}, true );
	document.addEventListener( 'keydown', function ( e ) {
		if ( active.length && ( e.key === 'Escape' || e.key === 'ArrowLeft' || e.key === 'ArrowRight' || e.key === 'Home' || e.key === 'End' ) ) {
			active.slice().forEach( reset );
		}
	}, true );

	// the arrow is drawn from the start, off
	function scan( root ) {
		var list = ( root || document ).querySelectorAll( '.bv' ), i, S;
		for ( i = 0; i < list.length; i++ ) {
			S = get( list[ i ] );
			if ( S ) {
				arrow( S, false );
			}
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
