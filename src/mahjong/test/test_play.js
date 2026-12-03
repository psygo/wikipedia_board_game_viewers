// Tests of src/mahjong/js/mahjong-play.js (free play of the mahjong viewer), in node:  node src/mahjong/test/test_play.js
// The steps of the example round come from the module itself (luajit src/mahjong/test/dump_pos.lua).
var M = require( '../js/mahjong-play.js' );
var failed = 0, checks = 0;
function eq( name, got, want ) {
	checks++;
	if ( got !== want ) {
		failed++;
		console.log( 'FAIL ' + name + '\n  got:  ' + got + '\n  want: ' + want );
	}
}
function seeded() {
	var x = 12345;
	return function () {
		x = ( x * 1103515245 + 12345 ) % 2147483648;
		return x / 2147483648;
	};
}

// complete hands
function win( tiles, melds ) {
	return M.isWin( tiles, melds || 0 );
}
eq( 'four sets and a pair', win( [ 11, 12, 13, 14, 15, 16, 21, 22, 23, 31, 31, 31, 41, 41 ] ), true );
eq( 'one tile short', win( [ 11, 12, 13, 14, 15, 16, 21, 22, 23, 31, 31, 31, 41 ] ), false );
eq( 'not complete', win( [ 11, 12, 13, 14, 15, 16, 21, 22, 23, 31, 31, 32, 41, 41 ] ), false );
eq( 'seven pairs', win( [ 11, 11, 13, 13, 24, 24, 26, 26, 32, 32, 41, 41, 47, 47 ] ), true );
eq( 'six pairs and a four of a kind are not seven pairs', win( [ 11, 11, 11, 11, 24, 24, 26, 26, 32, 32, 41, 41, 47, 47 ] ), false );
eq( 'thirteen orphans', win( [ 11, 19, 21, 29, 31, 39, 41, 42, 43, 44, 45, 46, 47, 47 ] ), true );
eq( 'with a meld', win( [ 11, 12, 13, 21, 22, 23, 31, 31, 31, 41, 41 ], 1 ), true );
eq( 'a red five is a five', win( [ 13, 14, 51, 21, 22, 23, 31, 31, 31, 41, 41, 45, 45, 45 ] ), true );
eq( 'no run over the edge of a suit', win( [ 18, 19, 21, 31, 31, 31, 41, 41, 41, 44, 44, 44, 45, 45 ] ), false );

// every step of the example round
var lines = [];
try {
	lines = require( 'child_process' ).execSync( 'luajit src/mahjong/test/dump_pos.lua', { encoding: 'utf8' } ).split( '\n' ).filter( Boolean );
} catch ( e ) {
	console.log( 'luajit is not there: the steps of the example are not tested' );
}
lines.forEach( function ( line, s ) {
	var st = M.parse( line ), a = M.actor( st ), wall = M.buildWall( st, seeded() ), known = 0, opts = M.options( st );
	st.players.forEach( function ( pl ) {
		known += pl.hand.length + ( pl.drawn ? 1 : 0 ) + pl.pond.length;
		pl.melds.forEach( function ( m ) {
			known += m.places.length;
		} );
	} );
	known += st.shown;
	eq( 'step ' + s + ': the wall and the tiles known make 136', wall.length + known, 136 );
	eq( 'step ' + s + ': at most one player has a tile to discard', [ 0, 1, 2, 3 ].filter( function ( p ) {
		var pl = st.players[ p ];
		return pl.hand.length + ( pl.drawn ? 1 : 0 ) + 3 * pl.melds.length === 14;
	} ).length <= 1, true );
	if ( s === lines.length - 1 ) {
		eq( 'the last step is over: nothing to do', opts.length, 0 );
	}
} );
if ( lines.length ) {
	// the deal: the dealer draws, then discards the tile, then the next player may be called on or draws
	var st = M.parse( lines[ 0 ] ), o, rnd = seeded(), me;
	eq( 'the deal: the dealer is to draw', M.options( st ).map( function ( x ) {
		return x.label;
	} ).join( '|' ), 'East draws' );
	M.options( st )[ 0 ].run( rnd );
	me = M.actor( st );
	eq( 'after the draw the dealer discards', me, st.dealer );
	eq( 'one tile left less', st.left, 69 );
	M.discard( st, me, 0 );
	eq( 'a discard is in the pond', st.players[ me ].pond.length, 1 );
	eq( 'and nobody has a tile to discard', M.actor( st ), -1 );
	o = M.options( st ).map( function ( x ) {
		return x.label;
	} );
	eq( 'the next player can draw', o[ o.length - 1 ], M.seat( st, ( me + 1 ) % 4 ) + ' draws' );

	// a pon: three players hold a pair of the tile
	st = M.parse( lines[ 0 ] );
	st.players[ 1 ].hand = [ 12, 12, 21, 22, 23, 31, 32, 33, 41, 42, 43, 44, 45 ];
	st.players[ 0 ].drawn = 12;
	st.players[ 0 ].hand = st.players[ 0 ].hand.slice( 0, 13 );
	st.next = -1;
	M.discard( st, 0, -1 );
	o = M.options( st );
	var pon = o.filter( function ( x ) {
		return /pon$/.test( x.label );
	} )[ 0 ], chi;
	eq( 'a pon is offered', !!pon, true );
	eq( 'on the tile just discarded: the pon of the player holding the pair', pon && pon.label, M.seat( st, 1 ) + ': pon' );
	pon.run( rnd );
	eq( 'the discard has left the pond', st.players[ 0 ].pond.length, 0 );
	eq( 'the pon is laid down', st.players[ 1 ].melds.length, 1 );
	eq( 'with three tiles', st.players[ 1 ].melds[ 0 ].places.length, 3 );
	eq( 'one of them on its side', st.players[ 1 ].melds[ 0 ].places.filter( function ( p ) {
		return p[ 2 ] === 'y';
	} ).length, 1 );
	eq( 'the hand is eleven tiles', st.players[ 1 ].hand.length, 11 );
	eq( 'and that player is to discard', M.actor( st ), 1 );

	// a chi, only by the next player, and only for a run
	st = M.parse( lines[ 0 ] );
	st.players[ 1 ].hand = [ 12, 13, 15, 21, 22, 23, 31, 32, 33, 41, 42, 43, 44 ];
	st.players[ 2 ].hand = [ 12, 13, 15, 21, 22, 23, 31, 32, 33, 41, 42, 43, 44 ];
	st.players[ 0 ].drawn = 14;
	st.next = -1;
	M.discard( st, 0, -1 );
	o = M.options( st ).map( function ( x ) {
		return x.label;
	} );
	eq( 'chi of 4: with 2 3, 3 5 (and not 5 6: none)', o.filter( function ( x ) {
		return /South: chi/.test( x );
	} ).join( '|' ), 'South: chi 2m 3m|South: chi 3m 5m' );
	eq( 'the player across cannot chi', o.some( function ( x ) {
		return /West: chi/.test( x );
	} ), false );
	chi = M.options( st ).filter( function ( x ) {
		return x.label === 'South: chi 3m 5m';
	} )[ 0 ];
	chi.run( rnd );
	eq( 'the chi: three tiles, 4 on its side first', st.players[ 1 ].melds[ 0 ].places.map( function ( p ) {
		return p[ 1 ] + p[ 2 ];
	} ).join( ' ' ), '14y 13 15' );

	// ron
	st = M.parse( lines[ 0 ] );
	st.players[ 2 ].hand = [ 11, 12, 13, 21, 22, 23, 31, 32, 33, 44, 44, 45, 45 ];
	st.players[ 0 ].drawn = 45;
	st.next = -1;
	M.discard( st, 0, -1 );
	o = M.options( st ).filter( function ( x ) {
		return /ron/.test( x.label );
	} );
	eq( 'ron on the tile that completes the hand', o.map( function ( x ) {
		return x.label;
	} ).join( '|' ), 'West: ron' );
	o[ 0 ].run();
	eq( 'the round is over', st.over, true );
	eq( 'and says who won', st.result, 'West wins by ron from East' );
	eq( 'nothing more to do', M.options( st ).length, 0 );

	// tsumo
	st = M.parse( lines[ 0 ] );
	st.players[ 0 ].hand = [ 11, 12, 13, 21, 22, 23, 31, 32, 33, 44, 44, 45, 45 ];
	st.players[ 0 ].drawn = 45;
	st.next = -1;
	eq( 'tsumo offered to the player holding the tile drawn', M.options( st ).map( function ( x ) {
		return x.label;
	} ).join( '|' ), 'East: tsumo' );

	// an open kan draws from the dead wall and turns a dora indicator
	st = M.parse( lines[ 0 ] );
	st.players[ 3 ].hand = [ 12, 12, 12, 21, 22, 23, 31, 32, 33, 41, 42, 43, 44 ];
	st.players[ 0 ].drawn = 12;
	st.next = -1;
	var left = st.left, shown = st.shown;
	M.discard( st, 0, -1 );
	M.options( st ).filter( function ( x ) {
		return x.label === 'North: kan';
	} )[ 0 ].run( rnd );
	eq( 'the kan has four tiles', st.players[ 3 ].melds[ 0 ].places.length, 4 );
	eq( 'a tile drawn after it', st.players[ 3 ].drawn > 0, true );
	eq( 'a dora indicator turned', st.shown, shown + 1 );
	eq( 'one tile less', st.left, left - 1 );
	eq( 'the player is to discard', M.actor( st ), 3 );

	// the end of the wall
	st = M.parse( lines[ 0 ] );
	st.left = 0;
	eq( 'an exhaustive draw when no tile is left', M.options( st ).map( function ( x ) {
		return x.label;
	} ).join( '|' ), 'Exhaustive draw' );
}
console.log( 'mahjong play: ' + checks + ' checks' );
if ( failed ) {
	console.log( 'FAILED: ' + ( checks - failed ) + '/' + checks );
	process.exit( 1 );
}
console.log( 'ok: ' + checks + '/' + checks + ' checks passed' );
