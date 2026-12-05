/*
 * Lets the reader play on the boards of the viewers of src/ (chess, shogi, xiangqi, janggi, checkers and
 * backgammon), with the rules of each game. Optional, like the arrow keys and the slide: the viewer works without
 * it. On a wiki it is a gadget (MediaWiki:Gadget-BoardDrag.js) or a user script; see README.md. The Go viewer is
 * played by its own script (src/go/js/goban-keys.js).
 *
 * Press a piece of the side to move (or touch it): the squares it can go to are marked, and only those can be
 * chosen, by dropping the piece on one (drag) or by clicking one. The turns alternate, a promotion asks
 * what it should be (shogi: promote or not), shogi pieces in hand are dropped from the columns at the sides of
 * the board (or from rows under it, when the viewer shows the hands as text). Pressing a piece of the other side
 * starts the play too, and says whose turn it is. In backgammon a button rolls the dice. A move slides, as in the
 * record. Once a move has left the record, the loop arrow in the second row of buttons goes back to it, as do a button of
 * the viewer, an arrow key and Escape. A square with a piece that can be taken is tinted in its corners, as Lishogi
 * marks it; an empty one has a dot.
 *
 * What it reads from the page, written by the modules (Module:BoardCommon, C.playItems and C.palette): the
 * position after each move of the record, as the game's notation in the attribute data-pos of a hidden
 * element that is shown with its state, and a palette (.bv-pal) with a drawn copy of each kind of piece, which
 * is cloned to draw the pieces of the new positions. So the script knows the rules, and nothing of how a
 * game draws its pieces. The pieces it draws are in a layer over the board, which hides those of the record.
 *
 * The rules are in GAMES, one engine each: parse( notation ), moves( state ), apply( state, move ), and what
 * the page needs to draw (cell, sqAt, pieces...); an engine whose pieces are not one to a square (backgammon's
 * stacks) draws its layer itself (draw), and one with buttons of its own (the dice) lists them (actions). They are tested in node (tools/test_play.js, perft).
 * ES5, as gadgets are by default.
 */
( function () {
	var GAMES = {};

	function abs( x ) {
		return x < 0 ? -x : x;
	}
	function sign( x ) {
		return x > 0 ? 1 : ( x < 0 ? -1 : 0 );
	}
	function merge( a, b ) {
		var o = {}, k;
		for ( k in a ) {
			o[ k ] = a[ k ];
		}
		for ( k in b ) {
			o[ k ] = b[ k ];
		}
		return o;
	}
	function find( b, pc, from, to ) {
		for ( var i = from; i < to; i++ ) {
			if ( b[ i ] === pc ) {
				return i;
			}
		}
		return -1;
	}

	/* ------------------------------------------------------------------------------------------ chess
	 * Squares 0 to 63, a1 = 0, h8 = 63. The position is a FEN: { b, turn: 'w'|'b', castle: 'KQkq', ep } */
	GAMES.cv = ( function () {
		var KN = [ [ 1, 2 ], [ 2, 1 ], [ 2, -1 ], [ 1, -2 ], [ -1, -2 ], [ -2, -1 ], [ -2, 1 ], [ -1, 2 ] ];
		var KI = [ [ 1, 0 ], [ 1, 1 ], [ 0, 1 ], [ -1, 1 ], [ -1, 0 ], [ -1, -1 ], [ 0, -1 ], [ 1, -1 ] ];
		var RO = [ [ 1, 0 ], [ 0, 1 ], [ -1, 0 ], [ 0, -1 ] ];
		var BI = [ [ 1, 1 ], [ -1, 1 ], [ -1, -1 ], [ 1, -1 ] ];

		function white( p ) {
			return p < 'a';
		}
		function parse( s ) {
			var f = s.split( ' ' ), b = [], rows = f[ 0 ].split( '/' ), i, j, c, ch;
			for ( i = 0; i < 8; i++ ) {
				c = 0;
				for ( j = 0; j < rows[ i ].length; j++ ) {
					ch = rows[ i ].charAt( j );
					if ( ch >= '1' && ch <= '8' ) {
						c += +ch;
					} else {
						b[ ( 7 - i ) * 8 + c++ ] = ch;
					}
				}
			}
			return {
				b: b, turn: f[ 1 ], castle: f[ 2 ] === '-' ? '' : f[ 2 ],
				ep: f[ 3 ] && f[ 3 ] !== '-' ? ( f[ 3 ].charCodeAt( 1 ) - 49 ) * 8 + f[ 3 ].charCodeAt( 0 ) - 97 : -1
			};
		}
		function attacked( b, sq, by ) {
			var x = sq & 7, y = sq >> 3, w = by === 'w', i;
			function at( dx, dy ) {
				var X = x + dx, Y = y + dy;
				return X >= 0 && X < 8 && Y >= 0 && Y < 8 ? b[ Y * 8 + X ] : undefined;
			}
			function ray( dirs, a, q ) {
				var k, X, Y, p;
				for ( k = 0; k < 4; k++ ) {
					X = x + dirs[ k ][ 0 ];
					Y = y + dirs[ k ][ 1 ];
					while ( X >= 0 && X < 8 && Y >= 0 && Y < 8 ) {
						p = b[ Y * 8 + X ];
						if ( p ) {
							if ( p === a || p === q ) {
								return true;
							}
							break;
						}
						X += dirs[ k ][ 0 ];
						Y += dirs[ k ][ 1 ];
					}
				}
				return false;
			}
			if ( at( -1, w ? -1 : 1 ) === ( w ? 'P' : 'p' ) || at( 1, w ? -1 : 1 ) === ( w ? 'P' : 'p' ) ) {
				return true;
			}
			for ( i = 0; i < 8; i++ ) {
				if ( at( KN[ i ][ 0 ], KN[ i ][ 1 ] ) === ( w ? 'N' : 'n' ) || at( KI[ i ][ 0 ], KI[ i ][ 1 ] ) === ( w ? 'K' : 'k' ) ) {
					return true;
				}
			}
			return ray( RO, w ? 'R' : 'r', w ? 'Q' : 'q' ) || ray( BI, w ? 'B' : 'b', w ? 'Q' : 'q' );
		}
		function pseudo( st ) {
			var b = st.b, w = st.turn === 'w', out = [], a, p, t, x, y, i, k, X, Y, q, d, dirs;
			function add( from, to, extra ) {
				out.push( merge( { from: from, to: to }, extra ) );
			}
			function pawn( from, to, extra, promo ) {
				var j, qq;
				if ( promo ) {
					for ( j = 0; j < 4; j++ ) {
						qq = 'qrbn'.charAt( j );
						add( from, to, merge( extra, { promo: qq, as: w ? qq.toUpperCase() : qq } ) );
					}
				} else {
					add( from, to, extra );
				}
			}
			for ( a = 0; a < 64; a++ ) {
				p = b[ a ];
				if ( !p || white( p ) !== w ) {
					continue;
				}
				x = a & 7;
				y = a >> 3;
				t = p.toLowerCase();
				if ( t === 'p' ) {
					d = w ? 1 : -1;
					Y = y + d;
					if ( Y < 0 || Y > 7 ) {
						continue;
					}
					if ( !b[ Y * 8 + x ] ) {
						pawn( a, Y * 8 + x, null, Y === ( w ? 7 : 0 ) );
						if ( y === ( w ? 1 : 6 ) && !b[ ( y + 2 * d ) * 8 + x ] ) {
							add( a, ( y + 2 * d ) * 8 + x, { dbl: Y * 8 + x } );
						}
					}
					for ( k = -1; k <= 1; k += 2 ) {
						X = x + k;
						if ( X < 0 || X > 7 ) {
							continue;
						}
						q = b[ Y * 8 + X ];
						if ( q && white( q ) !== w ) {
							pawn( a, Y * 8 + X, { cap: true }, Y === ( w ? 7 : 0 ) );
						} else if ( !q && Y * 8 + X === st.ep ) {
							add( a, Y * 8 + X, { ep: true, cap: true } );
						}
					}
				} else if ( t === 'n' || t === 'k' ) {
					dirs = t === 'n' ? KN : KI;
					for ( i = 0; i < 8; i++ ) {
						X = x + dirs[ i ][ 0 ];
						Y = y + dirs[ i ][ 1 ];
						if ( X < 0 || X > 7 || Y < 0 || Y > 7 ) {
							continue;
						}
						q = b[ Y * 8 + X ];
						if ( !q || white( q ) !== w ) {
							add( a, Y * 8 + X, q ? { cap: true } : null );
						}
					}
					if ( t === 'k' && a === ( w ? 4 : 60 ) ) {
						k = w ? 0 : 56;
						if ( st.castle.indexOf( w ? 'K' : 'k' ) >= 0 && b[ k + 7 ] === ( w ? 'R' : 'r' ) && !b[ k + 5 ] && !b[ k + 6 ] ) {
							add( a, k + 6, { castle: 'K' } );
						}
						if ( st.castle.indexOf( w ? 'Q' : 'q' ) >= 0 && b[ k ] === ( w ? 'R' : 'r' ) && !b[ k + 1 ] && !b[ k + 2 ] && !b[ k + 3 ] ) {
							add( a, k + 2, { castle: 'Q' } );
						}
					}
				} else {
					dirs = t === 'r' ? RO : ( t === 'b' ? BI : RO.concat( BI ) );
					for ( i = 0; i < dirs.length; i++ ) {
						X = x + dirs[ i ][ 0 ];
						Y = y + dirs[ i ][ 1 ];
						while ( X >= 0 && X < 8 && Y >= 0 && Y < 8 ) {
							q = b[ Y * 8 + X ];
							if ( q ) {
								if ( white( q ) !== w ) {
									add( a, Y * 8 + X, { cap: true } );
								}
								break;
							}
							add( a, Y * 8 + X );
							X += dirs[ i ][ 0 ];
							Y += dirs[ i ][ 1 ];
						}
					}
				}
			}
			return out;
		}
		function apply( st, m ) {
			var b = st.b.slice(), w = st.turn === 'w', p = b[ m.from ], castle = st.castle, base = w ? 0 : 56;
			b[ m.from ] = undefined;
			if ( m.ep ) {
				b[ ( m.from >> 3 ) * 8 + ( m.to & 7 ) ] = undefined;
			}
			b[ m.to ] = m.promo ? m.as : p;
			if ( m.castle === 'K' ) {
				b[ base + 7 ] = undefined;
				b[ base + 5 ] = w ? 'R' : 'r';
			} else if ( m.castle === 'Q' ) {
				b[ base ] = undefined;
				b[ base + 3 ] = w ? 'R' : 'r';
			}
			if ( p.toLowerCase() === 'k' ) {
				castle = castle.replace( w ? /[KQ]/g : /[kq]/g, '' );
			}
			[ m.from, m.to ].forEach( function ( sq ) {
				castle = sq === 0 ? castle.replace( 'Q', '' ) : ( sq === 7 ? castle.replace( 'K', '' ) :
					( sq === 56 ? castle.replace( 'q', '' ) : ( sq === 63 ? castle.replace( 'k', '' ) : castle ) ) );
			} );
			return { b: b, turn: w ? 'b' : 'w', castle: castle, ep: m.dbl !== undefined ? m.dbl : -1 };
		}
		function check( st ) {
			var k = find( st.b, st.turn === 'w' ? 'K' : 'k', 0, 64 );
			return k >= 0 && attacked( st.b, k, st.turn === 'w' ? 'b' : 'w' ) ? k : -1;
		}
		function moves( st ) {
			var me = st.turn, opp = me === 'w' ? 'b' : 'w', king = me === 'w' ? 'K' : 'k';
			return pseudo( st ).filter( function ( m ) {
				if ( m.castle && ( attacked( st.b, m.from, opp ) || attacked( st.b, ( m.from + m.to ) / 2, opp ) ) ) {
					return false;
				}
				var nb = apply( st, m ).b, k = find( nb, king, 0, 64 );
				return k < 0 || !attacked( nb, k, opp );
			} );
		}
		return {
			W: 8, H: 8, parse: parse, moves: moves, apply: apply, check: check,
			cell: function ( sq ) {
				return [ sq & 7, 7 - ( sq >> 3 ) ];
			},
			sqAt: function ( x, y ) {
				return x < 0 || x > 7 || y < 0 || y > 7 ? -1 : ( 7 - y ) * 8 + x;
			},
			owner: function ( key ) {
				return white( key ) ? 'w' : 'b';
			},
			pieces: function ( st ) {
				var out = [], i;
				for ( i = 0; i < 64; i++ ) {
					if ( st.b[ i ] ) {
						out.push( { sq: i, key: st.b[ i ] } );
					}
				}
				return out;
			},
			status: function ( st, mv ) {
				var w = st.turn === 'w', chk = check( st ) >= 0;
				if ( !mv.length ) {
					return chk ? 'Checkmate: ' + ( w ? 'Black' : 'White' ) + ' wins' : 'Stalemate';
				}
				return chk ? 'Check' : '';
			}
		};
	}() );

	/* ------------------------------------------------------------------------------------------ shogi
	 * Squares 0 to 80 from the top left as drawn (column 0 is file 9, row 0 is rank a). A piece is 'P' (Black,
	 * uppercase), 'p' (White), '+P' promoted. The position is an SFEN: { b, turn: 'b'|'w', hand: { b, w } }. */
	GAMES.sv = ( function () {
		var STEP = {
			P: [ [ 0, 1 ] ], N: [ [ -1, 2 ], [ 1, 2 ] ],
			S: [ [ 0, 1 ], [ -1, 1 ], [ 1, 1 ], [ -1, -1 ], [ 1, -1 ] ],
			G: [ [ 0, 1 ], [ -1, 1 ], [ 1, 1 ], [ -1, 0 ], [ 1, 0 ], [ 0, -1 ] ],
			K: [ [ 0, 1 ], [ -1, 1 ], [ 1, 1 ], [ -1, 0 ], [ 1, 0 ], [ 0, -1 ], [ -1, -1 ], [ 1, -1 ] ]
		};
		var LINE = {
			L: [ [ 0, 1 ] ], R: [ [ 0, 1 ], [ 0, -1 ], [ 1, 0 ], [ -1, 0 ] ], B: [ [ 1, 1 ], [ 1, -1 ], [ -1, 1 ], [ -1, -1 ] ]
		};
		var HAND = 'RBGSNLP';

		function own( p ) {
			return p.charAt( p.length - 1 ) < 'a' ? 'b' : 'w';
		}
		function kind( p ) {
			return p.charAt( p.length - 1 ).toUpperCase();
		}
		function prom( p ) {
			return p.charAt( 0 ) === '+';
		}
		function parse( s ) {
			var f = s.split( ' ' ), b = [], rows = f[ 0 ].split( '/' ), st, i, j, c, ch, plus, m, re;
			for ( i = 0; i < 9; i++ ) {
				c = 0;
				plus = false;
				for ( j = 0; j < rows[ i ].length; j++ ) {
					ch = rows[ i ].charAt( j );
					if ( ch >= '1' && ch <= '9' ) {
						c += +ch;
					} else if ( ch === '+' ) {
						plus = true;
					} else {
						b[ i * 9 + c++ ] = ( plus ? '+' : '' ) + ch;
						plus = false;
					}
				}
			}
			st = { b: b, turn: f[ 1 ], hand: { b: {}, w: {} } };
			if ( f[ 2 ] && f[ 2 ] !== '-' ) {
				re = /(\d*)([RBGSNLPrbgsnlp])/g;
				while ( ( m = re.exec( f[ 2 ] ) ) ) {
					st.hand[ m[ 2 ] < 'a' ? 'b' : 'w' ][ m[ 2 ].toUpperCase() ] = ( +m[ 1 ] || 1 );
				}
			}
			return st;
		}
		// where a piece on a can go: empty squares and those of the other side
		function targets( b, pc, a ) {
			var out = [], me = own( pc ), dir = me === 'b' ? -1 : 1, k = kind( pc ), x = a % 9, y = ( a / 9 ) | 0;
			var steps, lines, i, X, Y, t;
			if ( prom( pc ) ) {
				if ( k === 'R' ) {
					steps = [ [ 1, 1 ], [ -1, 1 ], [ 1, -1 ], [ -1, -1 ] ];
					lines = LINE.R;
				} else if ( k === 'B' ) {
					steps = [ [ 0, 1 ], [ 0, -1 ], [ 1, 0 ], [ -1, 0 ] ];
					lines = LINE.B;
				} else {
					steps = STEP.G;
				}
			} else {
				steps = STEP[ k ];
				lines = LINE[ k ];
			}
			for ( i = 0; steps && i < steps.length; i++ ) {
				X = x + steps[ i ][ 0 ];
				Y = y + steps[ i ][ 1 ] * dir;
				if ( X >= 0 && X < 9 && Y >= 0 && Y < 9 && ( !b[ Y * 9 + X ] || own( b[ Y * 9 + X ] ) !== me ) ) {
					out.push( Y * 9 + X );
				}
			}
			for ( i = 0; lines && i < lines.length; i++ ) {
				X = x + lines[ i ][ 0 ];
				Y = y + lines[ i ][ 1 ] * dir;
				while ( X >= 0 && X < 9 && Y >= 0 && Y < 9 ) {
					t = Y * 9 + X;
					if ( b[ t ] ) {
						if ( own( b[ t ] ) !== me ) {
							out.push( t );
						}
						break;
					}
					out.push( t );
					X += lines[ i ][ 0 ];
					Y += lines[ i ][ 1 ] * dir;
				}
			}
			return out;
		}
		function attacked( b, sq, by ) {
			for ( var a = 0; a < 81; a++ ) {
				if ( b[ a ] && own( b[ a ] ) === by && targets( b, b[ a ], a ).indexOf( sq ) >= 0 ) {
					return true;
				}
			}
			return false;
		}
		// the last row(s) where a piece could never move again
		function dead( me, k, row ) {
			var far = me === 'b' ? row : 8 - row;
			return ( ( k === 'P' || k === 'L' ) && far === 0 ) || ( k === 'N' && far <= 1 );
		}
		function pseudo( st ) {
			var b = st.b, me = st.turn, out = [], a, p, ts, i, t, k, kk, z, canP, must, f;
			z = function ( i2 ) {
				return me === 'b' ? i2 < 27 : i2 >= 54;
			};
			for ( a = 0; a < 81; a++ ) {
				p = b[ a ];
				if ( !p || own( p ) !== me ) {
					continue;
				}
				k = kind( p );
				ts = targets( b, p, a );
				for ( i = 0; i < ts.length; i++ ) {
					t = ts[ i ];
					canP = !prom( p ) && 'RBSNLP'.indexOf( k ) >= 0 && ( z( a ) || z( t ) );
					must = !prom( p ) && dead( me, k, ( t / 9 ) | 0 );
					if ( !must ) {
						out.push( { from: a, to: t, cap: !!b[ t ] } );
					}
					if ( canP ) {
						out.push( { from: a, to: t, cap: !!b[ t ], promo: true, as: '+' + p } );
					}
				}
			}
			for ( kk = 0; kk < 7; kk++ ) {
				k = HAND.charAt( kk );
				if ( !st.hand[ me ][ k ] ) {
					continue;
				}
				for ( t = 0; t < 81; t++ ) {
					if ( b[ t ] || dead( me, k, ( t / 9 ) | 0 ) ) {
						continue;
					}
					if ( k === 'P' ) { // two pawns on a file
						f = false;
						for ( i = t % 9; i < 81; i += 9 ) {
							if ( b[ i ] === ( me === 'b' ? 'P' : 'p' ) ) {
								f = true;
							}
						}
						if ( f ) {
							continue;
						}
					}
					out.push( { from: -1, to: t, drop: k, as: me === 'b' ? k : k.toLowerCase() } );
				}
			}
			return out;
		}
		function apply( st, m ) {
			var b = st.b.slice(), me = st.turn, hand = { b: {}, w: {} }, k, c;
			for ( c in { b: 1, w: 1 } ) {
				for ( k in st.hand[ c ] ) {
					hand[ c ][ k ] = st.hand[ c ][ k ];
				}
			}
			if ( m.drop ) {
				hand[ me ][ m.drop ]--;
				if ( !hand[ me ][ m.drop ] ) {
					delete hand[ me ][ m.drop ];
				}
				b[ m.to ] = m.as;
			} else {
				if ( b[ m.to ] ) {
					k = kind( b[ m.to ] );
					hand[ me ][ k ] = ( hand[ me ][ k ] || 0 ) + 1;
				}
				b[ m.to ] = m.promo ? m.as : b[ m.from ];
				b[ m.from ] = undefined;
			}
			return { b: b, turn: me === 'b' ? 'w' : 'b', hand: hand };
		}
		function kingSq( b, me ) {
			return find( b, me === 'b' ? 'K' : 'k', 0, 81 );
		}
		function check( st ) {
			var k = kingSq( st.b, st.turn );
			return k >= 0 && attacked( st.b, k, st.turn === 'b' ? 'w' : 'b' ) ? k : -1;
		}
		function legal( st, deep ) {
			var me = st.turn, opp = me === 'b' ? 'w' : 'b';
			return pseudo( st ).filter( function ( m ) {
				var nx = apply( st, m ), k = kingSq( nx.b, me ), ok = k < 0 || !attacked( nx.b, k, opp ), ko;
				if ( ok && deep && m.drop === 'P' ) { // a pawn dropped to mate is not allowed
					ko = kingSq( nx.b, opp );
					if ( ko >= 0 && attacked( nx.b, ko, me ) && !legal( nx, false ).length ) {
						ok = false;
					}
				}
				return ok;
			} );
		}
		return {
			W: 9, H: 9, parse: parse, check: check,
			moves: function ( st ) {
				return legal( st, true );
			},
			apply: apply,
			cell: function ( sq ) {
				return [ sq % 9, ( sq / 9 ) | 0 ];
			},
			sqAt: function ( x, y ) {
				return x < 0 || x > 8 || y < 0 || y > 8 ? -1 : y * 9 + x;
			},
			owner: own,
			hand: function ( st ) {
				return st.hand;
			},
			pieces: function ( st ) {
				var out = [], i;
				for ( i = 0; i < 81; i++ ) {
					if ( st.b[ i ] ) {
						out.push( { sq: i, key: st.b[ i ] } );
					}
				}
				return out;
			},
			status: function ( st, mv ) {
				var b = st.turn === 'b', chk = check( st ) >= 0;
				if ( !mv.length ) {
					return 'Checkmate: ' + ( b ? 'White' : 'Black' ) + ' wins';
				}
				return chk ? 'Check' : '';
			}
		};
	}() );

	/* ------------------------------------------------------------------------- xiangqi and janggi
	 * Squares 0 to 89, rank r (0 at the bottom) * 9 + file f. The first side is uppercase and moves up. */
	function board9( s ) {
		var f = s.split( ' ' ), b = [], rows = f[ 0 ].split( '/' ), i, j, c, ch;
		for ( i = 0; i < 10; i++ ) {
			c = 0;
			for ( j = 0; j < rows[ i ].length; j++ ) {
				ch = rows[ i ].charAt( j );
				if ( ch >= '1' && ch <= '9' ) {
					c += +ch;
				} else {
					b[ ( 9 - i ) * 9 + c++ ] = ch;
				}
			}
		}
		return b;
	}
	function between( b, a, t ) { // the pieces strictly between two squares on a line
		var df = t % 9 - a % 9, dr = ( ( t / 9 ) | 0 ) - ( ( a / 9 ) | 0 ), n = Math.max( abs( df ), abs( dr) );
		var sf = sign( df ), sr = sign( dr ), c = 0, k;
		for ( k = 1; k < n; k++ ) {
			if ( b[ a + sr * k * 9 + sf * k ] ) {
				c++;
			}
		}
		return c;
	}
	// the engine of a game of this family: canGo( b, a, t ) says whether the piece on a can go to t
	function family( o ) {
		function moves( st ) {
			var me = st.turn, opp = o.other( me ), out = [], b = st.b, a, t, p, nb, k;
			for ( a = 0; a < 90; a++ ) {
				p = b[ a ];
				if ( !p || o.owner( p ) !== me ) {
					continue;
				}
				for ( t = 0; t < 90; t++ ) {
					if ( t === a || ( b[ t ] && o.owner( b[ t ] ) === me ) || !o.canGo( b, a, t ) ) {
						continue;
					}
					nb = b.slice();
					nb[ t ] = p;
					nb[ a ] = undefined;
					k = find( nb, me === o.first ? 'K' : 'k', 0, 90 );
					if ( k < 0 || !o.attacked( nb, k, opp ) ) {
						out.push( { from: a, to: t, cap: !!b[ t ] } );
					}
				}
			}
			return out;
		}
		function apply( st, m ) {
			var b = st.b.slice();
			if ( !m.pass ) {
				b[ m.to ] = b[ m.from ];
				b[ m.from ] = undefined;
			}
			return { b: b, turn: o.other( st.turn ) };
		}
		function check( st ) {
			var k = find( st.b, st.turn === o.first ? 'K' : 'k', 0, 90 );
			return k >= 0 && o.attacked( st.b, k, o.other( st.turn ) ) ? k : -1;
		}
		return {
			W: 9, H: 10, check: check, moves: moves, apply: apply, pass: o.pass,
			parse: function ( s ) {
				return { b: board9( s ), turn: s.split( ' ' )[ 1 ] === 'b' ? o.second : o.first };
			},
			cell: function ( sq ) {
				return [ sq % 9, 9 - ( ( sq / 9 ) | 0 ) ];
			},
			sqAt: function ( x, y ) {
				return x < 0 || x > 8 || y < 0 || y > 9 ? -1 : ( 9 - y ) * 9 + x;
			},
			owner: o.owner,
			pieces: function ( st ) {
				var out = [], i;
				for ( i = 0; i < 90; i++ ) {
					if ( st.b[ i ] ) {
						out.push( { sq: i, key: st.b[ i ] } );
					}
				}
				return out;
			},
			status: function ( st, mv ) {
				var chk = check( st ) >= 0, me = st.turn;
				if ( !mv.length ) {
					return ( chk ? 'Checkmate: ' : 'Stalemate: ' ) + o.names[ o.other( me ) ] + ' wins';
				}
				return chk ? 'Check' : '';
			}
		};
	}
	function attackedBy( o ) {
		return function ( b, sq, by ) {
			for ( var a = 0; a < 90; a++ ) {
				if ( b[ a ] && o.owner( b[ a ] ) === by && a !== sq && o.canGo( b, a, sq ) ) {
					return true;
				}
			}
			return false;
		};
	}

	GAMES.xv = ( function () {
		var o = {
			first: 'r', second: 'b', names: { r: 'Red', b: 'Black' },
			owner: function ( pc ) {
				return pc < 'a' ? 'r' : 'b';
			},
			other: function ( c ) {
				return c === 'r' ? 'b' : 'r';
			}
		};
		function inPalace( i, color ) {
			var f = i % 9, r = ( i / 9 ) | 0;
			return f >= 3 && f <= 5 && ( color === 'r' ? r <= 2 : r >= 7 );
		}
		o.canGo = function ( b, a, t ) {
			var pc = b[ a ], me = o.owner( pc ), k = pc.toUpperCase();
			var df = t % 9 - a % 9, dr = ( ( t / 9 ) | 0 ) - ( ( a / 9 ) | 0 ), adf = abs( df ), adr = abs( dr );
			var fwd = me === 'r' ? 1 : -1, fr = ( a / 9 ) | 0, rb, leg, n, crossed;
			if ( k === 'K' ) {
				return adf + adr === 1 && inPalace( t, me );
			}
			if ( k === 'A' ) {
				return adf === 1 && adr === 1 && inPalace( t, me );
			}
			if ( k === 'B' ) {
				if ( adf !== 2 || adr !== 2 ) {
					return false;
				}
				rb = ( t / 9 ) | 0;
				if ( ( me === 'r' && rb > 4 ) || ( me === 'b' && rb < 5 ) ) {
					return false;
				}
				return !b[ a + ( dr / 2 ) * 9 + df / 2 ];
			}
			if ( k === 'N' ) {
				if ( !( ( adf === 1 && adr === 2 ) || ( adf === 2 && adr === 1 ) ) ) {
					return false;
				}
				leg = adr === 2 ? a + ( dr / 2 ) * 9 : a + df / 2;
				return !b[ leg ];
			}
			if ( k === 'R' ) {
				return ( df === 0 || dr === 0 ) && between( b, a, t ) === 0;
			}
			if ( k === 'C' ) {
				if ( df !== 0 && dr !== 0 ) {
					return false;
				}
				n = between( b, a, t );
				return b[ t ] ? n === 1 : n === 0;
			}
			if ( dr === fwd && df === 0 ) {
				return true;
			}
			crossed = ( me === 'r' && fr >= 5 ) || ( me === 'b' && fr <= 4 );
			return crossed && dr === 0 && adf === 1;
		};
		var plain = attackedBy( o );
		// the generals may not face each other with nothing between
		o.attacked = function ( b, sq, by ) {
			var other = find( b, by === 'r' ? 'K' : 'k', 0, 90 );
			if ( other >= 0 && other % 9 === sq % 9 && between( b, other, sq ) === 0 ) {
				return true;
			}
			return plain( b, sq, by );
		};
		return family( o );
	}() );

	GAMES.jv = ( function () {
		var o = {
			first: 'c', second: 'h', names: { c: 'Cho', h: 'Han' }, pass: true,
			owner: function ( pc ) {
				return pc < 'a' ? 'c' : 'h';
			},
			other: function ( c ) {
				return c === 'c' ? 'h' : 'c';
			}
		};
		// a palace is 3 x 3 (files d to f, ranks 0-2 for Cho, 7-9 for Han); its diagonals join the corners and the centre
		function palace( i ) {
			var f = i % 9, r = ( i / 9 ) | 0;
			if ( f < 3 || f > 5 ) {
				return null;
			}
			if ( r <= 2 ) {
				return { who: 'c', x: f - 3, y: r };
			}
			return r >= 7 ? { who: 'h', x: f - 3, y: r - 7 } : null;
		}
		function diagonal( a, t ) {
			var pa = palace( a ), pb = palace( t );
			return !!pa && !!pb && pa.who === pb.who && a !== t && ( pa.x + pa.y ) % 2 === 0 && ( pb.x + pb.y ) % 2 === 0 &&
				abs( pa.x - pb.x ) === abs( pa.y - pb.y );
		}
		function screens( b, a, t ) { // how many pieces between, and the last one found
			var df = t % 9 - a % 9, dr = ( ( t / 9 ) | 0 ) - ( ( a / 9 ) | 0 ), n = Math.max( abs( df ), abs( dr ) );
			var sf = sign( df ), sr = sign( dr ), c = 0, last = null, k, p;
			for ( k = 1; k < n; k++ ) {
				p = b[ a + sr * k * 9 + sf * k ];
				if ( p ) {
					c++;
					last = p;
				}
			}
			return { n: c, last: last };
		}
		o.canGo = function ( b, a, t ) {
			var pc = b[ a ], me = o.owner( pc ), k = pc.toUpperCase();
			var df = t % 9 - a % 9, dr = ( ( t / 9 ) | 0 ) - ( ( a / 9 ) | 0 ), adf = abs( df ), adr = abs( dr );
			var fwd = me === 'c' ? 1 : -1, straight = df === 0 || dr === 0, first, mid, leg, s, pt, pa;
			if ( k === 'K' || k === 'A' ) {
				pt = palace( t );
				if ( !pt || pt.who !== me ) {
					return false;
				}
				return adf + adr === 1 || ( adf === 1 && adr === 1 && diagonal( a, t ) );
			}
			if ( k === 'B' ) { // one step straight, then two diagonally, blocked on either step
				if ( adr === 3 && adf === 2 ) {
					first = a + sign( dr ) * 9;
					mid = a + sign( dr ) * 18 + sign( df );
				} else if ( adf === 3 && adr === 2 ) {
					first = a + sign( df );
					mid = a + sign( df ) * 2 + sign( dr ) * 9;
				} else {
					return false;
				}
				return !b[ first ] && !b[ mid ];
			}
			if ( k === 'N' ) {
				if ( !( ( adf === 1 && adr === 2 ) || ( adf === 2 && adr === 1 ) ) ) {
					return false;
				}
				leg = adr === 2 ? a + sign( dr ) * 9 : a + sign( df );
				return !b[ leg ];
			}
			if ( k === 'R' ) {
				return ( straight || diagonal( a, t ) ) && screens( b, a, t ).n === 0;
			}
			if ( k === 'C' ) {
				if ( !( straight || diagonal( a, t ) ) ) {
					return false;
				}
				if ( b[ t ] && b[ t ].toUpperCase() === 'C' ) {
					return false; // never takes a cannon
				}
				s = screens( b, a, t );
				return s.n === 1 && s.last.toUpperCase() !== 'C';
			}
			// a soldier: forward or sideways, and diagonally forward along the lines of the enemy palace
			if ( dr === fwd && df === 0 ) {
				return true;
			}
			if ( dr === 0 && adf === 1 ) {
				return true;
			}
			pa = palace( a );
			return dr === fwd && adf === 1 && !!pa && pa.who === o.other( me ) && diagonal( a, t );
		};
		o.attacked = attackedBy( o );
		return family( o );
	}() );

	/* --------------------------------------------------------------------------------------- checkers
	 * Squares 1 to 32 as in the notation; the position is "B:W21,K22:B1,2": the side to move, then the white
	 * and the black pieces, K for a king. Black moves down the board (its rows grow), men do not go back, a
	 * capture is compulsory and goes on while it can, a man that reaches the far row becomes a king and stops. */
	GAMES.dv = ( function () {
		function colRow( n ) {
			var row = ( ( n - 1 ) / 4 ) | 0, idx = ( n - 1 ) % 4;
			return [ row % 2 === 0 ? 2 * idx + 1 : 2 * idx, row ];
		}
		function squareAt( c, r ) {
			return c < 0 || c > 7 || r < 0 || r > 7 || ( c + r ) % 2 === 0 ? -1 : r * 4 + ( c >> 1 ) + 1;
		}
		function parse( s ) {
			var parts = s.split( ':' ), st = { b: [], turn: parts[ 0 ].toLowerCase() }, i, items, j, m;
			for ( i = 1; i < parts.length; i++ ) {
				items = parts[ i ].substring( 1 ).split( ',' );
				for ( j = 0; j < items.length; j++ ) {
					m = /^(K?)(\d+)$/.exec( items[ j ] );
					if ( m ) {
						st.b[ +m[ 2 ] ] = m[ 1 ] ? parts[ i ].charAt( 0 ) : parts[ i ].charAt( 0 ).toLowerCase();
					}
				}
			}
			return st;
		}
		function dirsOf( pc, me ) {
			var d = me === 'b' ? 1 : -1;
			return pc < 'a' ? [ [ 1, 1 ], [ -1, 1 ], [ 1, -1 ], [ -1, -1 ] ] : [ [ 1, d ], [ -1, d ] ];
		}
		function crown( me, sq ) {
			return colRow( sq )[ 1 ] === ( me === 'b' ? 7 : 0 );
		}
		function jumps( b, me, start, sq, pc, caps, out ) {
			var cr = colRow( sq ), dirs = dirsOf( pc, me ), found = false, i, mid, land, nc;
			for ( i = 0; i < dirs.length; i++ ) {
				mid = squareAt( cr[ 0 ] + dirs[ i ][ 0 ], cr[ 1 ] + dirs[ i ][ 1 ] );
				land = squareAt( cr[ 0 ] + 2 * dirs[ i ][ 0 ], cr[ 1 ] + 2 * dirs[ i ][ 1 ] );
				if ( mid > 0 && land > 0 && b[ mid ] && b[ mid ].toLowerCase() !== me && caps.indexOf( mid ) < 0 && ( !b[ land ] || land === start ) ) {
					found = true;
					nc = caps.concat( [ mid ] );
					if ( pc < 'a' || !crown( me, land ) ) {
						jumps( b, me, start, land, pc, nc, out );
					} else {
						out.push( { from: start, to: land, caps: nc, cap: true, crown: true } );
					}
				}
			}
			if ( !found && caps.length ) {
				out.push( { from: start, to: sq, caps: caps, cap: true, crown: pc >= 'a' && crown( me, sq ) } );
			}
		}
		function moves( st ) {
			var me = st.turn, b = st.b, out = [], steps = [], a, pc, dirs, i, t, cr;
			for ( a = 1; a <= 32; a++ ) {
				pc = b[ a ];
				if ( !pc || pc.toLowerCase() !== me ) {
					continue;
				}
				jumps( b, me, a, a, pc, [], out );
				cr = colRow( a );
				dirs = dirsOf( pc, me );
				for ( i = 0; i < dirs.length; i++ ) {
					t = squareAt( cr[ 0 ] + dirs[ i ][ 0 ], cr[ 1 ] + dirs[ i ][ 1 ] );
					if ( t > 0 && !b[ t ] ) {
						steps.push( { from: a, to: t, caps: [], crown: pc >= 'a' && crown( me, t ) } );
					}
				}
			}
			return out.length ? out : steps; // a capture must be made
		}
		return {
			W: 8, H: 8, parse: parse, moves: moves,
			apply: function ( st, m ) {
				var b = st.b.slice(), pc = b[ m.from ], i;
				b[ m.from ] = undefined;
				for ( i = 0; i < m.caps.length; i++ ) {
					b[ m.caps[ i ] ] = undefined;
				}
				b[ m.to ] = m.crown ? st.turn.toUpperCase() : pc;
				return { b: b, turn: st.turn === 'b' ? 'w' : 'b' };
			},
			cell: colRow,
			sqAt: squareAt,
			owner: function ( key ) {
				return key.toLowerCase();
			},
			pieces: function ( st ) {
				var out = [], i;
				for ( i = 1; i <= 32; i++ ) {
					if ( st.b[ i ] ) {
						out.push( { sq: i, key: st.b[ i ] } );
					}
				}
				return out;
			},
			status: function ( st, mv ) {
				var b = st.turn === 'b';
				return mv.length ? ( mv[ 0 ].cap ? 'A capture is compulsory' : '' ) :
					( b ? 'White' : 'Black' ) + ' wins, no move left';
			}
		};
	}() );

	/* ------------------------------------------------------------------------------------- backgammon
	 * The points 1 to 24 in White's numbering (White moves down to 1, Black up to 24), 25 the bar (of the side to
	 * move) and 0 off. The position is "w -2,0,...,2 0,0 0,0 31 1" (Module:BackgammonViewer): the side to move, the
	 * 24 points (+ White, - Black), the bar and the checkers off (White, Black), the dice rolled and those left
	 * ("-" until the dice are rolled). A move is one checker by one die: { from, to, die, cap }. As many dice must
	 * be played as can be, and when only one of two can, the larger. The roll is a button (actions); the board is
	 * drawn by draw, as the module draws it: the checkers stacked from the edge, five to a point at most. */
	GAMES.gv = ( function () {
		var W = 15, H = 12, STACK = 5; // the cube's column, 6 points, the bar, 6 points, the tray
		function other( s ) {
			return s === 'w' ? 'b' : 'w';
		}
		function name( s ) {
			return s === 'w' ? 'White' : 'Black';
		}
		// a point of the mover's numbering (24 farthest, 1 last) as a point of White's, and the other way: the same
		function abs( side, p ) {
			return side === 'w' ? p : 25 - p;
		}
		function held( st, side, a ) {
			var v = side === 'w' ? st.pts[ a ] : -st.pts[ a ];
			return v > 0 ? v : 0;
		}
		// what stands where a reader can press: the side on each point, and on the bar
		function index( st ) {
			var b = [], a;
			for ( a = 1; a <= 24; a++ ) {
				if ( st.pts[ a ] ) {
					b[ a ] = st.pts[ a ] > 0 ? 'w' : 'b';
				}
			}
			if ( st.bar[ st.turn ] ) {
				b[ 25 ] = st.turn;
			} else if ( st.bar[ other( st.turn ) ] ) {
				b[ 25 ] = other( st.turn );
			}
			st.b = b;
			return st;
		}
		function clone( st ) {
			return {
				pts: st.pts.slice(), bar: { w: st.bar.w, b: st.bar.b }, off: { w: st.off.w, b: st.off.b }, turn: st.turn,
				dice: st.dice ? st.dice.slice() : null, rolled: st.rolled, note: ''
			};
		}
		function home( st, side ) {
			if ( st.bar[ side ] ) {
				return false;
			}
			for ( var p = 7; p <= 24; p++ ) {
				if ( held( st, side, abs( side, p ) ) ) {
					return false;
				}
			}
			return true;
		}
		// the steps of one die
		function steps( st, d ) {
			var side = st.turn, foe = other( side ), out = [], p, q, to, a, t, back, all;
			if ( st.bar[ side ] ) {
				t = abs( side, 25 - d );
				if ( held( st, foe, t ) < 2 ) {
					out.push( { from: 25, to: t, die: d, cap: held( st, foe, t ) === 1 } );
				}
				return out;
			}
			all = home( st, side );
			for ( p = 1; p <= 24; p++ ) {
				a = abs( side, p );
				if ( !held( st, side, a ) ) {
					continue;
				}
				to = p - d;
				if ( to >= 1 ) {
					t = abs( side, to );
					if ( held( st, foe, t ) < 2 ) {
						out.push( { from: a, to: t, die: d, cap: held( st, foe, t ) === 1 } );
					}
				} else if ( all ) {
					// off: with the number of the point, or with more from the farthest point
					back = false;
					for ( q = p + 1; to < 0 && q <= 6; q++ ) {
						back = back || held( st, side, abs( side, q ) ) > 0;
					}
					if ( !back ) {
						out.push( { from: a, to: 0, die: d, cap: false } );
					}
				}
			}
			return out;
		}
		function step( st, m ) {
			var n = clone( st ), side = st.turn, foe = other( side );
			n.rolled = st.rolled;
			if ( m.from === 25 ) {
				n.bar[ side ]--;
			} else {
				n.pts[ m.from ] += side === 'w' ? -1 : 1;
			}
			if ( m.to === 0 ) {
				n.off[ side ]++;
			} else {
				if ( m.cap ) {
					n.pts[ m.to ] = 0;
					n.bar[ foe ]++;
				}
				n.pts[ m.to ] += side === 'w' ? 1 : -1;
			}
			n.dice.splice( n.dice.indexOf( m.die ), 1 );
			return n;
		}
		function distinct( dice ) {
			var out = [];
			dice.forEach( function ( d ) {
				if ( out.indexOf( d ) < 0 ) {
					out.push( d );
				}
			} );
			return out;
		}
		// how many of the dice left can be played, at most
		function most( st ) {
			var best = 0, ds = distinct( st.dice ), i, j, ss, k;
			for ( i = 0; i < ds.length && best < st.dice.length; i++ ) {
				ss = steps( st, ds[ i ] );
				for ( j = 0; j < ss.length && best < st.dice.length; j++ ) {
					k = 1 + ( st.dice.length > 1 ? most( step( st, ss[ j ] ) ) : 0 );
					best = k > best ? k : best;
				}
			}
			return best;
		}
		function won( st ) {
			return st.off.w === 15 ? 'w' : ( st.off.b === 15 ? 'b' : null );
		}
		function moves( st ) {
			if ( !st.dice || !st.dice.length || won( st ) ) {
				return [];
			}
			var max = most( st ), ds = distinct( st.dice ), out = [], seen = {}, cands = [], big, withBig;
			if ( !max ) {
				return [];
			}
			ds.forEach( function ( d ) {
				steps( st, d ).forEach( function ( m ) {
					if ( max === 1 || 1 + most( step( st, m ) ) === max ) {
						cands.push( m );
					}
				} );
			} );
			if ( max === 1 && ds.length === 2 ) {
				big = Math.max( ds[ 0 ], ds[ 1 ] );
				withBig = cands.filter( function ( m ) {
					return m.die === big;
				} );
				cands = withBig.length ? withBig : cands;
			}
			// one move for a from and a to: the smaller die, when two would bear the same checker off
			cands.sort( function ( x, y ) {
				return x.die - y.die;
			} );
			cands.forEach( function ( m ) {
				if ( !seen[ m.from + '-' + m.to ] ) {
					seen[ m.from + '-' + m.to ] = true;
					out.push( m );
				}
			} );
			return out;
		}
		// the turn passes: the other side rolls next
		function end( st, note ) {
			st.turn = other( st.turn );
			st.dice = st.rolled = null;
			st.note = note || '';
			return index( st );
		}
		function parse( s ) {
			var f = s.split( ' ' ), st = { pts: [ 0 ], turn: f[ 0 ], note: '' }, v = f[ 1 ].split( ',' ), bar = f[ 2 ].split( ',' ), off = f[ 3 ].split( ',' ), i;
			for ( i = 0; i < 24; i++ ) {
				st.pts.push( +v[ i ] );
			}
			st.bar = { w: +bar[ 0 ], b: +bar[ 1 ] };
			st.off = { w: +off[ 0 ], b: +off[ 1 ] };
			st.rolled = f[ 4 ] && f[ 4 ] !== '-' ? [ +f[ 4 ].charAt( 0 ), +f[ 4 ].charAt( 1 ) ] : null;
			st.dice = f[ 5 ] && f[ 5 ] !== '-' ? f[ 5 ].split( '' ).map( Number ) : null;
			index( st );
			if ( st.dice && !moves( st ).length ) {
				end( st, name( st.turn ) + ' cannot play the ' + st.dice.join( ' ' ) );
			}
			return st;
		}
		function apply( st, m ) {
			var n = step( st, m );
			index( n );
			if ( won( n ) ) {
				n.dice = [];
				return n;
			}
			if ( !n.dice.length ) {
				return end( n );
			}
			if ( !moves( n ).length ) {
				return end( n, name( n.turn ) + ' cannot play the ' + n.dice.join( ' ' ) );
			}
			return n;
		}
		function roll( st, a, b ) {
			var n = clone( st );
			a = a || 1 + Math.floor( Math.random() * 6 );
			b = b || 1 + Math.floor( Math.random() * 6 );
			n.rolled = [ a, b ];
			n.dice = a === b ? [ a, a, a, a ] : [ a, b ];
			index( n );
			if ( !moves( n ).length ) {
				return end( n, name( n.turn ) + ' rolled ' + a + ' ' + b + ': no move' );
			}
			return n;
		}
		// the column and the half (in White's view) of a point, as the module places it
		function point( a ) {
			var c = a >= 13 ? a - 13 : 12 - a;
			return [ c < 6 ? c + 1 : c + 2, a >= 13 ];
		}
		// a place for a checker, for the slide: a point and its level (10 a + level), the bar (250 + level for
		// Black, 260 + level for White), off (270 White, 280 Black); its cell in White's view, roughly
		function cell( slot ) {
			var lv = slot % 10, a = ( slot / 10 ) | 0, pc;
			if ( slot >= 250 ) {
				return slot >= 270 ? [ 14, slot === 270 ? H - 1 : 0 ] : [ 7, slot < 260 ? ( lv - 1 ) * 0.9 : H - 1 - ( lv - 1 ) * 0.9 ];
			}
			pc = point( a );
			return [ pc[ 0 ], pc[ 1 ] ? ( lv - 1 ) * 0.9 : H - 1 - ( lv - 1 ) * 0.9 ];
		}
		function pieces( st ) {
			var out = [], a, n, lv;
			for ( a = 1; a <= 24; a++ ) {
				n = Math.abs( st.pts[ a ] );
				for ( lv = 1; lv <= n && lv <= STACK; lv++ ) {
					out.push( { sq: a * 10 + lv, key: st.pts[ a ] > 0 ? 'w' : 'b' } );
				}
			}
			[ 'b', 'w' ].forEach( function ( side, k ) {
				for ( lv = 1; lv <= st.bar[ side ] && lv <= STACK; lv++ ) {
					out.push( { sq: 250 + 10 * k + lv, key: side } );
				}
				if ( st.off[ side ] ) {
					out.push( { sq: side === 'w' ? 270 : 280, key: side } );
				}
			} );
			return out;
		}
		// the layer: the checkers (the top one of each point, and of the bar for the side to move, can be pressed:
		// data-sq), the dice of the turn, the points of the last move, the checker chosen and where it can go
		function draw( S, api ) {
			var st = S.st, L = S.layer, flip = S.flip, chosen = S.sel && S.sel.sq, a, n, lv, pc, side, k, d, used;
			function sx( x ) {
				return flip ? W - 1 - x : x;
			}
			function onTop( top ) { // the half of White's view, on the screen
				return top !== flip;
			}
			function checker( side, top, lv, x, label, slot, sq ) {
				var c = api.sample( side + ( onTop( top ) ? 't' : 'b' ) + lv );
				c.style.left = sx( x ) + 'em';
				c.style.top = ( onTop( top ) ? 0 : H - 1 ) + 'em';
				if ( label ) {
					c.appendChild( document.createElement( 'i' ) ).textContent = label;
				}
				c.setAttribute( 'data-slot', slot );
				if ( sq !== undefined ) {
					c.setAttribute( 'data-sq', sq );
					if ( sq === chosen ) {
						c.className += ' bd-sel';
					}
				}
				L.appendChild( c );
			}
			if ( S.last ) {
				[ S.last.from, S.last.to ].forEach( function ( a ) {
					if ( a >= 1 && a <= 24 ) {
						var pt = point( a ), h = api.sample( onTop( pt[ 1 ] ) ? 'ht' : 'hb' );
						h.style.left = sx( pt[ 0 ] ) + 'em';
						h.style.top = ( onTop( pt[ 1 ] ) ? 0 : H - STACK ) + 'em';
						L.appendChild( h );
					}
				} );
			}
			for ( a = 1; a <= 24; a++ ) {
				n = Math.abs( st.pts[ a ] );
				side = st.pts[ a ] > 0 ? 'w' : 'b';
				pc = point( a );
				for ( lv = 1; lv <= n && lv <= STACK; lv++ ) {
					checker( side, pc[ 1 ], lv, pc[ 0 ], lv === STACK && n > STACK ? n : '', a * 10 + lv, lv === Math.min( n, STACK ) ? a : undefined );
				}
			}
			[ 'b', 'w' ].forEach( function ( side, k ) {
				var n = st.bar[ side ];
				for ( var lv = 1; lv <= n && lv <= STACK; lv++ ) {
					checker( side, side === 'b', lv, 7, lv === STACK && n > STACK ? n : '', 250 + 10 * k + lv, lv === Math.min( n, STACK ) && side === st.turn ? 25 : undefined );
				}
				if ( st.off[ side ] ) {
					var o = api.sample( side + 'o' );
					o.style.left = sx( 14 ) + 'em';
					o.style.top = ( onTop( side === 'b' ) ? 0 : H - 1 ) + 'em';
					o.appendChild( document.createElement( 'i' ) ).textContent = st.off[ side ];
					o.setAttribute( 'data-slot', side === 'w' ? 270 : 280 );
					L.appendChild( o );
				}
			} );
			// the dice, in the half of the one who rolled them; those played fade
			if ( st.rolled ) {
				for ( k = 0; k < 2; k++ ) {
					d = api.sample( 'd' + st.turn );
					d.firstChild.textContent = st.rolled[ k ];
					used = st.rolled[ 0 ] === st.rolled[ 1 ] ? st.dice.length <= ( k === 0 ? 2 : 0 ) :
						st.dice.indexOf( st.rolled[ k ] ) < 0;
					if ( used ) {
						d.className += ' bd-used';
					}
					d.style.left = sx( ( st.turn === 'w' ? 9.5 : 3.5 ) + k * 1.5 ) + 'em';
					d.style.top = '5.5em';
					L.appendChild( d );
				}
			}
			// where the checker chosen can go: a dot where it would stand
			S.tg.forEach( function ( m ) {
				var t = api.mk( 'bd-t' + ( m.cap ? ' bd-tc' : '' ), L ), x, y, top, lv;
				t.setAttribute( 'data-to', m.to );
				if ( m.to === 0 ) {
					x = 14;
					top = st.turn === 'b';
					lv = 2;
				} else {
					x = point( m.to )[ 0 ];
					top = point( m.to )[ 1 ];
					lv = Math.min( m.cap ? 1 : held( st, st.turn, m.to ) + 1, STACK );
				}
				y = ( lv - 1 ) * 0.9;
				t.style.left = sx( x ) + 'em';
				t.style.top = ( onTop( top ) ? y : H - 1 - y ) + 'em';
			} );
		}
		return {
			W: W, H: H, parse: parse, moves: moves, apply: apply, cell: cell, pieces: pieces, draw: draw, roll: roll,
			sqAt: function ( x, y ) {
				if ( x === 0 ) {
					return null; // the cube's column
				}
				if ( x === 7 ) {
					return 25;
				}
				if ( x === 14 ) {
					return 0;
				}
				var c = x < 7 ? x - 1 : x - 2;
				return y < H / 2 ? 13 + c : 12 - c;
			},
			owner: function ( key ) {
				return key;
			},
			actions: function ( st ) {
				return st.dice || won( st ) ? [] : [ { label: 'Roll', run: function ( s ) {
					return roll( s );
				} } ];
			},
			status: function ( st, mv ) {
				var w = won( st );
				if ( w ) {
					return name( w ) + ' wins';
				}
				if ( !st.dice ) {
					return st.note || '';
				}
				return st.dice.join( ' ' ) + ( mv.length ? '' : ', no move' );
			}
		};
	}() );

	/* The move as the game writes it, for the tree of history=yes (the moves of the reader's play): label( state before, move ). */
	function files( sq, n ) {
		return 'abcdefghi'.charAt( sq % n );
	}
	GAMES.cv.label = function ( st, m ) {
		return files( m.from, 8 ) + ( ( m.from >> 3 ) + 1 ) + files( m.to, 8 ) + ( ( m.to >> 3 ) + 1 ) + ( m.promo && m.as ? m.as.toLowerCase() : '' );
	};
	GAMES.sv.label = function ( st, m ) {
		function at( sq ) {
			return ( 9 - sq % 9 ) + 'abcdefghi'.charAt( ( sq / 9 ) | 0 );
		}
		return ( m.drop ? m.drop + '*' : at( m.from ) ) + at( m.to ) + ( m.promo ? '+' : '' );
	};
	GAMES.xv.label = GAMES.jv.label = function ( st, m ) {
		function at( sq ) {
			return files( sq, 9 ) + ( ( sq / 9 ) | 0 );
		}
		return m.pass ? 'pass' : at( m.from ) + at( m.to );
	};
	GAMES.dv.label = function ( st, m ) {
		return m.from + ( m.caps && m.caps.length ? 'x' : '-' ) + m.to;
	};
	GAMES.gv.label = function ( st, m ) {
		return m.from + '/' + m.to;
	};

	if ( typeof module !== 'undefined' && module.exports ) {
		module.exports = GAMES;
	}
	if ( typeof document === 'undefined' ) {
		return;
	}

	/* -------------------------------------------------------------------------------------------- page */
	var PIECE = '.cv-p, .sv-p, .xv-p, .jv-p, .dv-p, .gv-c';
	var MARKS = PIECE + ', .cv-h, .sv-h, .xv-h, .jv-h, .dv-h, .gv-h, .gv-d, .cv-k, .sv-hw';
	var OCTAGON = 'polygon(29% 0,71% 0,100% 29%,100% 71%,71% 100%,29% 100%,0 71%,0 29%)';
	var css = document.createElement( 'style' );
	css.textContent =
		'.bd-on .bv-grid :is(' + MARKS + '){visibility:hidden}' +
		'.bd-on .bv-grid .bd-layer :is(' + MARKS + '){visibility:visible}' +
		'.bd-on .sv-hands{display:none}' +
		// no z-index: what the layer holds is stacked with the board's own lines, the marks under them (over them in xiangqi
		// and janggi), the pieces over
		'.bd-layer{position:absolute;left:0;top:0;width:100%;height:100%;-webkit-user-select:none;user-select:none}' +
		'.bd-on .bv-grid{touch-action:none}' +
		'.bd-s,.bd-t,.bd-chc{position:absolute;width:1em;height:1em}' +
		'.bd-s{background:rgba(255,214,51,.55)}' +
		// over the lines, as the stylesheets put xv-h and jv-h (the layer comes after the lines), under the pieces, and
		// opaque (the yellow over the board's colour) so that the lines do not show through
		'.xv .bd-s,.jv .bd-s{z-index:1;width:1.12em;height:1.12em;margin:-.06em;background:linear-gradient(rgba(255,214,51,.55),rgba(255,214,51,.55)),#cd9a5a}' +
		'.xv .bd-s{border-radius:50%}' +
		'.jv .bd-s{clip-path:' + OCTAGON + '}' +
		'.bd-t{z-index:3;cursor:pointer}' +
		'.bd-sel{outline:.09em solid #d8a800;outline-offset:0}' +
		'.bd-used{opacity:.35}' +
		'.gv-c.bd-held{margin-top:.05em!important;margin-top:calc(round(down,.5em,1px) - round(.45em - .5px,1px))!important}' +
		'.bd-t:after{content:"";position:absolute;left:50%;top:50%;width:.34em;height:.34em;margin:-.17em;border-radius:50%;background:rgba(20,85,30,.55)}' +
		// a piece that can be taken: its square tinted in the corners, inside its border, as Lishogi marks it
		'.bd-tc{background:radial-gradient(transparent 0%,transparent 79%,rgba(20,85,0,.3) 80%)}' +
		'.bd-tc:after{display:none}' +
		'.bd-chc{background:rgba(255,255,255,.85);border-radius:.2em;box-shadow:0 0 .3em rgba(0,0,0,.4)}' +
		'.bd-opt{cursor:pointer}' +
		'.bd-held{z-index:6!important}' +
		'.bd-holding,.bd-holding *{cursor:grabbing!important}' +
		'.bd-hands{margin-top:.3em;color:#1a1208;line-height:1}' +
		'.bd-hr{display:flex;align-items:center;gap:.3em;min-height:1.1em}' +
		'.bd-hl{font-size:.8em}' +
		'.bd-hc{display:inline-flex;align-items:center;font-size:1em}' +
		'.bd-hc>.sv-p{position:relative;flex:none}' +
		'.bd-hc>b{font-size:.5em;margin-left:.1em;font-weight:bold}' +
		'.bd-hp{cursor:pointer}' +
		'.bd-hs{outline:.08em solid #d8a800;outline-offset:.05em}' +
		'.bd-hp-on{background:rgba(255,214,51,.55);border-radius:.1em}' +
		'.bd-msg{margin:.4em 0;text-align:center;font-size:.9rem}' +
		'.bd-msg:empty{display:none}' +
		'.bd-warn{font-weight:bold}' +
		'.bd-msg button{margin-left:.6em;font:inherit;cursor:pointer}' +
		// the loop arrow back to the record, in the second row: a button like those of the bar (.bv-btn), with no frame; off (bv-off)
		// until the play has left the record
		'.bd-back{padding:0;border:0;background:none}' +
		'.bd-back svg{width:1.1rem;height:1.1rem}' +
		'.bd-back path{fill:none;stroke:currentColor;stroke-width:2.6;stroke-linecap:round}' +
		'.bd-back path+path{fill:currentColor;stroke:none}';
	document.head.appendChild( css );

	var active = [];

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
	// the button back to the record, once the play has left it: a loop arrow (an open circle, clockwise), drawn in SVG
	function backButton( onclick ) {
		var NS = 'http://www.w3.org/2000/svg', b = document.createElement( 'button' ), svg = document.createElementNS( NS, 'svg' ), arc, head;
		b.type = 'button';
		b.className = 'bv-btn bd-back bv-off';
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
	// the loop arrow in the second row of the viewer (toolbar=yes: the module draws the row): always there, on once the
	// reader has played
	function arrow( S, on ) {
		var row = S.box.querySelector( '.bv-tools' );
		if ( !row ) {
			return;
		}
		if ( !S.btn ) {
			// a copy of the viewer made after the arrow was drawn (a timeline's views) already has it: it is taken up again
			S.btn = row.querySelector( '.bd-back' ) || row.appendChild( backButton( function () {
				reset( S );
			} ) );
			S.btn.onclick = function () {
				reset( S );
			};
		}
		S.btn.disabled = !on;
		S.btn.classList[ on ? 'remove' : 'add' ]( 'bv-off' );
	}
	function mk( cls, parent ) {
		var e = document.createElement( 'span' );
		e.className = cls;
		if ( parent ) {
			parent.appendChild( e );
		}
		return e;
	}

	function get( box ) {
		if ( box.__bd !== undefined ) {
			return box.__bd;
		}
		var m = /(?:^|\s)(cv|sv|xv|jv|dv|gv)(?:\s|$)/.exec( box.className ), pal = box.querySelector( '.bv-pal' ), grid = box.querySelector( '.bv-grid' );
		if ( !m || !pal || !grid || !GAMES[ m[ 1 ] ] ) {
			box.__bd = null;
			return null;
		}
		box.__bd = {
			box: box, grid: grid, g: m[ 1 ], eng: GAMES[ m[ 1 ] ], pal: pal, flip: pal.getAttribute( 'data-flip' ) === '1',
			layer: null, payload: null, st: null, mv: null, sel: null, tg: [], last: null, drag: null, choice: null, msg: null, hands: null
		};
		return box.__bd;
	}
	function size( S ) {
		return parseFloat( window.getComputedStyle( S.grid ).fontSize );
	}
	// the position shown, when the reader has not played yet
	function sync( S ) {
		if ( S.layer ) {
			return true;
		}
		var el = S.grid.querySelector( '.bv-pos:not(.mw-collapsed)' ), p = el && el.getAttribute( 'data-pos' );
		if ( !p ) {
			return false;
		}
		if ( p !== S.payload ) {
			S.payload = p;
			S.st = S.eng.parse( p );
			S.mv = null;
		}
		return true;
	}
	function moves( S ) {
		return S.mv || ( S.mv = S.eng.moves( S.st ) );
	}
	function cellAt( S, e ) {
		var r = S.grid.getBoundingClientRect(), sz = size( S ), x = Math.floor( ( e.clientX - r.left ) / sz ), y = Math.floor( ( e.clientY - r.top ) / sz );
		if ( x < 0 || y < 0 || x >= S.eng.W || y >= S.eng.H ) {
			return null;
		}
		return S.eng.sqAt( S.flip ? S.eng.W - 1 - x : x, S.flip ? S.eng.H - 1 - y : y );
	}
	function screenOf( S, sq ) {
		var c = S.eng.cell( sq );
		return [ S.flip ? S.eng.W - 1 - c[ 0 ] : c[ 0 ], S.flip ? S.eng.H - 1 - c[ 1 ] : c[ 1 ] ];
	}
	function put( S, node, sq ) {
		var c = screenOf( S, sq );
		node.style.left = c[ 0 ] + 'em';
		node.style.top = c[ 1 ] + 'em';
	}
	function sample( S, key ) {
		var n = S.pal.querySelector( '[data-k="' + key + '"]' );
		return n ? n.cloneNode( true ) : mk( '' );
	}
	function pieceAt( S, sq ) {
		return S.st.b[ sq ];
	}
	function movable( S, sq ) {
		var pc = pieceAt( S, sq ), mv = moves( S ), i;
		if ( !pc || S.eng.owner( pc ) !== S.st.turn ) {
			return false;
		}
		for ( i = 0; i < mv.length; i++ ) {
			if ( mv[ i ].from === sq ) {
				return true;
			}
		}
		return false;
	}

	function select( S, sel ) {
		S.sel = sel;
		S.tg = sel ? moves( S ).filter( function ( m ) {
			return sel.hand ? m.drop === sel.hand : m.from === sel.sq;
		} ) : [];
	}

	function draw( S ) {
		var L = S.layer, eng = S.eng, mv = moves( S ), sq, chk, i, n, seen = {};
		L.textContent = '';
		if ( eng.draw ) {
			eng.draw( S, { moves: mv, mk: mk, sample: function ( key ) {
				return sample( S, key );
			} } );
			message( S, mv );
			return;
		}
		if ( S.last ) {
			[ S.last.from, S.last.to ].forEach( function ( q ) {
				if ( q >= 0 ) {
					put( S, mk( S.g + '-h', L ), q );
				}
			} );
		} else if ( S.rec ) {
			S.rec.forEach( function ( e ) {
				L.appendChild( e );
			} );
		}
		if ( S.sel && !S.sel.hand ) {
			put( S, mk( 'bd-s', L ), S.sel.sq );
		}
		chk = eng.check ? eng.check( S.st ) : -1;
		if ( chk >= 0 && S.g === 'cv' ) {
			put( S, mk( 'cv-k', L ), chk );
		}
		eng.pieces( S.st, S.flip ).forEach( function ( p ) {
			n = sample( S, p.key );
			n.setAttribute( 'data-sq', p.sq );
			put( S, n, p.sq );
			if ( eng.owner( p.key ) === S.st.turn ) {
				for ( i = 0; i < mv.length; i++ ) {
					if ( mv[ i ].from === p.sq ) {
						n.className += ' bd-mv';
						break;
					}
				}
			}
			L.appendChild( n );
		} );
		S.tg.forEach( function ( m ) {
			if ( !seen[ m.to ] ) {
				seen[ m.to ] = true;
				sq = mk( 'bd-t' + ( m.cap ? ' bd-tc' : '' ), L );
				sq.setAttribute( 'data-to', m.to );
				put( S, sq, m.to );
			}
		} );
		if ( S.choice ) {
			drawChoice( S );
		}
		drawHands( S );
		message( S, mv );
	}

	function drawChoice( S ) {
		var L = S.layer, c = screenOf( S, S.choice[ 0 ].to ), dir = c[ 1 ] < ( S.eng.H - 1 ) / 2 ? 1 : -1;
		S.choice.forEach( function ( m, i ) {
			var cell = mk( 'bd-chc', L ), n = sample( S, m.as || S.st.b[ m.from ] );
			cell.style.left = n.style.left = c[ 0 ] + 'em';
			cell.style.top = n.style.top = c[ 1 ] + dir * i + 'em';
			n.className += ' bd-opt';
			n.setAttribute( 'data-opt', i );
			L.appendChild( n );
		} );
	}

	// the pieces in hand (shogi): in the two columns at the sides of the board when the viewer draws them (hands=pieces,
	// its default), with the classes of its own columns; else in two rows under the board, so that the board does
	// not move when the play starts
	function drawHands( S ) {
		var hand = S.eng.hand && S.eng.hand( S.st ), board = S.box.querySelector( '.bv-board' ), order, k, n, wrap, i, row;
		if ( !hand ) {
			return;
		}
		var rec = S.grid.querySelector( '.sv-hw' ), cols = rec ? rec.querySelectorAll( '.sv-hd' ) : []; // the record's first, before the layer
		if ( cols.length === 2 ) {
			var hw = mk( 'sv-hw', S.layer );
			[ [ cols[ 0 ], S.flip ? 'b' : 'w', 'PLNSGBR' ], [ cols[ 1 ], S.flip ? 'w' : 'b', 'RBGSNLP' ] ].forEach( function ( c ) {
				var col = c[ 0 ].cloneNode( false ), side = c[ 1 ];
				hw.appendChild( col );
				c[ 2 ].split( '' ).forEach( function ( k ) {
					var count = hand[ side ][ k ] || 0, slot = mk( 'sv-hs' + ( count ? '' : ' sv-hf' ), col ), pc = sample( S, side === 'b' ? k : k.toLowerCase() );
					if ( count ) {
						pc.className += ' bd-hp';
						if ( S.sel && S.sel.hand === k && side === S.st.turn ) {
							slot.className += ' bd-hp-on';
						}
						pc.setAttribute( 'data-hand', k );
						pc.setAttribute( 'data-side', side );
					}
					slot.appendChild( pc );
					if ( count > 1 ) {
						slot.appendChild( document.createElement( 'b' ) ).className = 'sv-hn';
						slot.lastChild.textContent = count;
					}
				} );
			} );
			return;
		}
		if ( !S.hands ) {
			S.hands = document.createElement( 'div' );
			S.hands.className = 'bd-hands';
			board.appendChild( S.hands );
		}
		S.hands.textContent = '';
		order = S.flip ? [ 'b', 'w' ] : [ 'w', 'b' ];
		order.forEach( function ( side ) {
			row = mk( 'bd-hr', S.hands );
			mk( 'bd-hl', row ).textContent = side === 'b' ? '\u2617' : '\u2616';
			for ( i = 0; i < 7; i++ ) {
				k = 'RBGSNLP'.charAt( i );
				if ( !hand[ side ][ k ] ) {
					continue;
				}
				wrap = mk( 'bd-hc', row );
				n = sample( S, side === 'b' ? k : k.toLowerCase() );
				n.className += ' bd-hp' + ( S.sel && S.sel.hand === k && side === S.st.turn ? ' bd-hs' : '' );
				n.setAttribute( 'data-hand', k );
				n.setAttribute( 'data-side', side );
				wrap.appendChild( n );
				if ( hand[ side ][ k ] > 1 ) {
					wrap.appendChild( document.createElement( 'b' ) ).textContent = '\u00d7' + hand[ side ][ k ];
				}
			}
		} );
	}

	function message( S, mv ) {
		var text = S.eng.status( S.st, mv ), b;
		if ( !S.msg ) {
			S.msg = document.createElement( 'div' );
			S.msg.className = 'bd-msg';
			S.msg.setAttribute( 'aria-live', 'polite' );
			S.box.querySelector( '.bv-frame' ).appendChild( S.msg );
		}
		S.msg.textContent = text;
		( S.eng.actions ? S.eng.actions( S.st, mv ) : [] ).forEach( function ( a ) {
			b = document.createElement( 'button' );
			b.type = 'button';
			b.textContent = a.label;
			b.onclick = function () {
				S.st = a.run( S.st );
				S.branched = true;
				S.mv = null;
				select( S, null );
				draw( S );
			};
			S.msg.appendChild( b );
		} );
		if ( S.eng.pass && mv.length && S.eng.check( S.st ) < 0 ) {
			b = document.createElement( 'button' );
			b.type = 'button';
			b.textContent = 'Pass';
			b.onclick = function () {
				play( S, { from: -1, to: -1, pass: true }, true );
			};
			S.msg.appendChild( b );
		}
		// once a move has left the record (or the dice were rolled): the loop arrow back to it
		if ( S.branched ) {
			arrow( S, true );
		}
	}

	// the message in bold for a moment: a piece that cannot move now was pressed
	function warn( S ) {
		if ( !S.msg ) {
			return;
		}
		S.msg.className = 'bd-msg bd-warn';
		clearTimeout( S.warned );
		S.warned = setTimeout( function () {
			if ( S.msg ) {
				S.msg.className = 'bd-msg';
			}
		}, 1500 );
	}

	function start( S ) {
		if ( S.layer ) {
			return;
		}
		// the highlight of the record's last move stays until a move is played (play hides the record's own marks)
		S.rec = [].slice.call( S.grid.querySelectorAll( '.' + S.g + '-h' ) ).filter( function ( e ) {
			return !matches( e, '.mw-collapsed' ) && !closest( e.parentNode, '.bd-layer' );
		} ).map( function ( e ) {
			var c = e.cloneNode( true );
			c.className = e.className.replace( /\s*\bmw-(?:collapsible|collapsed)\b/g, '' ).replace( /\s*\bmw-made-collapsible\b/, '' );
			c.removeAttribute( 'id' );
			return c;
		} );
		S.layer = mk( 'bd-layer', S.grid );
		S.box.className += ' bd-on';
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
		arrow( S, false );
		S.rec = null;
		if ( S.hands ) {
			S.hands.parentNode.removeChild( S.hands );
		}
		S.layer = S.msg = S.hands = S.last = S.sel = S.choice = S.drag = S.payload = S.st = S.mv = null;
		S.branched = false;
		S.tg = [];
		S.box.className = S.box.className.replace( /\s*\bbd-on\b/, '' );
		active.splice( active.indexOf( S ), 1 );
		fire( S, 'reset' );
		document.documentElement.className = document.documentElement.className.replace( /\s*\bbd-holding\b/, '' );
	}
	function resetAll() {
		active.slice().forEach( reset );
	}

	// the pieces that moved slide from where they were (the same kind, the nearest)
	function slide( S, before, after, rects ) {
		// as board-animate.js, also for readers who prefer reduced motion
		var ms = parseInt( S.box.getAttribute( 'data-anim' ), 10 );
		var had = {}, has = {}, gone = [], added = [], pairs = [], usedG = [], usedA = [], sz = size( S );
		ms = isNaN( ms ) ? 300 : ms;
		if ( !ms || !document.documentElement.animate ) {
			return;
		}
		var attr = S.eng.draw ? 'data-slot' : 'data-sq';
		before.forEach( function ( p ) {
			had[ p.sq + '|' + p.key ] = true;
		} );
		after.forEach( function ( p ) {
			has[ p.sq + '|' + p.key ] = true;
			if ( !had[ p.sq + '|' + p.key ] ) {
				added.push( p );
			}
		} );
		before.forEach( function ( p ) {
			if ( !has[ p.sq + '|' + p.key ] ) {
				gone.push( p );
			}
		} );
		added.forEach( function ( a, i ) {
			gone.forEach( function ( g, j ) {
				var ca = screenOf( S, a.sq ), cg = screenOf( S, g.sq );
				if ( a.key === g.key ) {
					pairs.push( { i: i, j: j, dx: cg[ 0 ] - ca[ 0 ], dy: cg[ 1 ] - ca[ 1 ] } );
				}
			} );
		} );
		pairs.sort( function ( p, q ) {
			return p.dx * p.dx + p.dy * p.dy - q.dx * q.dx - q.dy * q.dy;
		} );
		pairs.forEach( function ( p ) {
			if ( usedA[ p.i ] || usedG[ p.j ] ) {
				return;
			}
			usedA[ p.i ] = usedG[ p.j ] = true;
			var node = S.layer.querySelector( '[' + attr + '="' + added[ p.i ].sq + '"]' ), was = rects && rects[ gone[ p.j ].sq ], now, dx = p.dx * sz, dy = p.dy * sz;
			if ( node ) {
				if ( was ) {
					now = node.getBoundingClientRect();
					dx = was.left - now.left;
					dy = was.top - now.top;
				}
				node.style.zIndex = '4';
				// as board-animate.js slides the pieces of the record: 300 ms by default, ease-in-out cubic
				node.animate( [ { translate: dx + 'px ' + dy + 'px' }, { translate: '0px 0px' } ], { duration: ms, easing: 'cubic-bezier(0.645, 0.045, 0.355, 1)' } ).onfinish = function () {
					node.style.zIndex = '';
				};
			}
		} );
	}

	// says to the tree of history=yes (the script of the keys) what happened: type is play, reset, and what it asks
	// of this script is show and revert
	function fire( S, type, detail ) {
		var e = document.createEvent( 'CustomEvent' );
		e.initCustomEvent( 'bvtree:' + type, true, false, detail || {} );
		S.box.dispatchEvent( e );
	}
	function play( S, m, dragged ) {
		var prior = S.st, before = S.eng.pieces( S.st, S.flip ), rects = {};
		if ( S.eng.draw ) {
			// its pieces are not on whole cells (stacks): they slide from where they were drawn
			Array.prototype.forEach.call( S.layer.querySelectorAll( '[data-slot]' ), function ( n ) {
				rects[ n.getAttribute( 'data-slot' ) ] = n.getBoundingClientRect();
			} );
		}
		S.st = S.eng.apply( S.st, m );
		S.branched = true;
		S.mv = null;
		S.last = { from: m.from, to: m.to };
		S.sel = null;
		S.tg = [];
		S.choice = null;
		draw( S );
		if ( !dragged ) {
			slide( S, before, S.eng.pieces( S.st, S.flip ), rects );
		}
		fire( S, 'play', { label: S.eng.label ? S.eng.label( prior, m ) : '', snap: { st: S.st, last: S.last } } );
	}
	function choose( S, ms, dragged ) {
		if ( ms.length === 1 ) {
			play( S, ms[ 0 ], dragged );
		} else {
			S.choice = ms;
			draw( S );
		}
	}

	function down( e ) {
		var box, S, hp, opt, sq, mv, to, ms, node, el;
		if ( e.button > 0 ) {
			return;
		}
		box = closest( e.target, '.bv' );
		S = box && get( box );
		if ( !S || S.drag ) {
			return;
		}
		hp = closest( e.target, '.bd-hp' );
		if ( !hp && closest( e.target, '.bv-grid' ) !== S.grid ) {
			return;
		}
		if ( !sync( S ) ) {
			return;
		}
		if ( S.choice ) {
			opt = closest( e.target, '.bd-opt' );
			e.preventDefault();
			if ( opt ) {
				play( S, S.choice[ +opt.getAttribute( 'data-opt' ) ], false );
			} else {
				S.choice = null;
				draw( S );
			}
			return;
		}
		if ( hp ) {
			if ( hp.getAttribute( 'data-side' ) !== S.st.turn ) {
				return;
			}
			e.preventDefault();
			select( S, S.sel && S.sel.hand === hp.getAttribute( 'data-hand' ) ? null : { hand: hp.getAttribute( 'data-hand' ) } );
			draw( S );
			return;
		}
		sq = cellAt( S, e );
		if ( sq === null ) {
			return;
		}
		ms = S.tg.filter( function ( m ) {
			return m.to === sq;
		} );
		if ( S.sel && ms.length ) {
			e.preventDefault();
			choose( S, ms, false );
			return;
		}
		if ( movable( S, sq ) ) {
			e.preventDefault();
			start( S );
			var was = S.sel && S.sel.sq === sq;
			select( S, { sq: sq } );
			draw( S );
			node = S.layer.querySelector( '[data-sq="' + sq + '"]' );
			S.drag = { sq: sq, el: node, x: e.clientX, y: e.clientY, moved: false, was: was, id: e.pointerId };
			return;
		}
		// a piece that cannot move now (most often one of the other side), or the dice to roll: the play starts all
		// the same, and the message says whose turn it is
		if ( pieceAt( S, sq ) || ( S.eng.actions && S.eng.actions( S.st, moves( S ) ).length ) ) {
			e.preventDefault();
			start( S );
			select( S, null );
			draw( S );
			warn( S );
			return;
		}
		if ( S.sel ) {
			e.preventDefault();
			select( S, null );
			draw( S );
		}
		el = null;
	}
	function move( e ) {
		var d, S, r, sz, box;
		for ( var i = 0; i < active.length; i++ ) {
			if ( active[ i ].drag && active[ i ].drag.id === e.pointerId ) {
				S = active[ i ];
			}
		}
		if ( S ) {
			d = S.drag;
			if ( !d.moved && ( abs( e.clientX - d.x ) > 4 || abs( e.clientY - d.y ) > 4 ) ) {
				d.moved = true;
				d.el.className += ' bd-held';
				document.documentElement.className += ' bd-holding';
			}
			if ( d.moved ) {
				r = S.grid.getBoundingClientRect();
				sz = size( S );
				d.el.style.left = ( e.clientX - r.left ) / sz - 0.5 + 'em';
				d.el.style.top = ( e.clientY - r.top ) / sz - 0.5 + 'em';
			}
			return;
		}
		// not holding: a pointer over a piece that can be picked up, or a square it can go to
		box = closest( e.target, '.bv' );
		S = box && get( box );
		if ( S && closest( e.target, '.bv-grid' ) === S.grid && sync( S ) && !S.choice ) {
			var sq = cellAt( S, e ), over = false;
			if ( sq !== null ) {
				over = movable( S, sq ) || S.tg.some( function ( m ) {
					return m.to === sq;
				} );
			}
			S.grid.style.cursor = over ? 'pointer' : '';
		}
	}
	function up( e ) {
		var S = null, d, to, ms, i;
		for ( i = 0; i < active.length; i++ ) {
			if ( active[ i ].drag && active[ i ].drag.id === e.pointerId ) {
				S = active[ i ];
			}
		}
		if ( !S ) {
			return;
		}
		d = S.drag;
		S.drag = null;
		document.documentElement.className = document.documentElement.className.replace( /\s*\bbd-holding\b/, '' );
		if ( d.moved ) {
			to = cellAt( S, e );
			ms = to === null ? [] : S.tg.filter( function ( m ) {
				return m.to === to;
			} );
			if ( ms.length ) {
				choose( S, ms, true );
			} else {
				draw( S );
			}
		} else if ( d.was ) {
			select( S, null );
			draw( S );
		}
	}

	document.addEventListener( 'pointerdown', down );
	document.addEventListener( 'pointermove', move );
	document.addEventListener( 'pointerup', up );
	// the tree of history=yes: a click on a node of the play shows its position, one on a node of the record ends the play
	document.addEventListener( 'bvtree:show', function ( e ) {
		var S = get( e.target ), sn = e.detail && e.detail.snap;
		if ( !S || !sn ) {
			return;
		}
		if ( !S.layer ) {
			if ( !sync( S ) ) {
				return;
			}
			start( S );
		}
		S.st = sn.st;
		S.last = sn.last;
		S.mv = null;
		S.sel = null;
		S.choice = null;
		S.tg = [];
		S.branched = true;
		draw( S );
	} );
	document.addEventListener( 'bvtree:revert', function ( e ) {
		var S = get( e.target );
		if ( S ) {
			reset( S );
		}
	} );
	document.addEventListener( 'pointercancel', function ( e ) {
		active.forEach( function ( S ) {
			if ( S.drag && S.drag.id === e.pointerId ) {
				S.drag = null;
				draw( S );
			}
		} );
	} );
	// a button of a viewer, the arrow keys or Escape: back to the record (before the viewer shows another position)
	document.addEventListener( 'click', function ( e ) {
		if ( active.length && closest( e.target, '.bv [class*="mw-customtoggle-"]' ) ) {
			resetAll();
		}
	}, true );
	document.addEventListener( 'keydown', function ( e ) {
		if ( active.length && ( e.key === 'Escape' || e.key === 'ArrowLeft' || e.key === 'ArrowRight' || e.key === 'Home' || e.key === 'End' ) ) {
			resetAll();
		}
	}, true );

	// the arrow is drawn from the start, off, in the viewers that can be played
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
