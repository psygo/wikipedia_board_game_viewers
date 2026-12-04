// Tests of the rules of src/common/js/board-drag.js and src/go/js/goban-keys.js (the play of the readers), in node:
//   node tools/test_play.js
// perft counts the positions reachable in n moves; the numbers are those published for each game.
var G = require( '../src/common/js/board-drag.js' );
var failed = 0, checks = 0;

function perft( eng, st, depth ) {
	var mv = eng.moves( st ), n = 0, i;
	if ( depth === 1 ) {
		return mv.length;
	}
	for ( i = 0; i < mv.length; i++ ) {
		n += perft( eng, eng.apply( st, mv[ i ] ), depth - 1 );
	}
	return n;
}
function eq( name, got, want ) {
	checks++;
	if ( got !== want ) {
		failed++;
		console.log( 'FAIL ' + name + '\n  got:  ' + got + '\n  want: ' + want );
	}
}
function counts( game, name, pos, wants ) {
	wants.forEach( function ( w, i ) {
		eq( game + ' ' + name + ' perft ' + ( i + 1 ), perft( G[ game ], G[ game ].parse( pos ), i + 1 ), w );
	} );
}

var CHESS = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq -';
counts( 'cv', 'start', CHESS, [ 20, 400, 8902 ] );
counts( 'cv', 'kiwipete', 'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq -', [ 48, 2039, 97862 ] );
counts( 'cv', 'en passant', '8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - -', [ 14, 191, 2812, 43238 ] );
counts( 'cv', 'promotions', 'r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq -', [ 6, 264, 9467 ] );

var SHOGI = 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b -';
counts( 'sv', 'start', SHOGI, [ 30, 900, 25470 ] );
(function () { // drops: the hand, no two pawns on a file, no pawn mate, no piece that could never move
	var eng = G.sv, st = eng.parse( '4k4/9/9/9/9/9/9/9/4K4 b P' ), mv = eng.moves( st ), drops = mv.filter( function ( m ) {
		return m.drop;
	} );
	eq( 'sv pawn drops on an empty board: not on the last rank (71 squares)', drops.length, 71 );
	st = eng.parse( '4k4/9/9/9/9/9/4P4/9/4K4 b P' );
	eq( 'sv no second pawn on the file', eng.moves( st ).filter( function ( m ) {
		return m.drop && m.to % 9 === 4;
	} ).length, 0 );
	// a pawn dropped on 9b would mate the king on 9a (its flights are blocked, a gold guards the square)
	st = eng.parse( 'kp7/1p7/1G7/9/9/9/9/9/8K b P' );
	eq( 'sv no pawn drop that mates', eng.moves( st ).filter( function ( m ) {
		return m.drop && m.to === 9;
	} ).length, 0 );
	eq( 'sv but a pawn can be dropped elsewhere', eng.moves( st ).filter( function ( m ) {
		return m.drop && m.to === 20;
	} ).length, 1 );
	eq( 'sv a promotion zone: a pawn can promote and must on the last rank', eng.moves( eng.parse( '9/4P4/9/9/9/9/9/9/K7k b -' ) ).filter( function ( m ) {
		return m.from === 13;
	} ).length, 1 );
}() );

counts( 'xv', 'start', 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w', [ 44, 1920, 79666 ] );

counts( 'dv', 'start', 'B:W21,22,23,24,25,26,27,28,29,30,31,32:B1,2,3,4,5,6,7,8,9,10,11,12', [ 7, 49, 302, 1469 ] );
(function () { // a capture is compulsory, and goes on
	var eng = G.dv, st = eng.parse( 'B:W14,22,29,30:B10,12' ), mv = eng.moves( st );
	eq( 'dv a capture is compulsory', mv.every( function ( m ) {
		return m.cap;
	} ), true );
	st = eng.parse( 'B:W14,K22,29:B10' );
	eq( 'dv multi-jump: the man takes two', eng.moves( st ).some( function ( m ) {
		return m.caps.length === 2;
	} ), true );
}() );

// janggi: the same shape of game; a few facts rather than a count
(function () {
	var eng = G.jv, st = eng.parse( 'rnba1abnr/4k4/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/4K4/RNBA1ABNR w' ), mv = eng.moves( st );
	eq( 'jv Cho has moves at the start', mv.length > 20, true );
	eq( 'jv the palace diagonal: the general at the centre goes to a corner', eng.moves( eng.parse( '9/4k4/9/9/9/9/9/9/4K4/9 w' ) ).filter( function ( m ) {
		return m.from === 13;
	} ).length, 8 - 0 );
}() );

// backgammon: the dice, the bar, bearing off, and as many dice as can be played (the larger when only one)
(function () {
	var eng = G.gv;
	function pos( turn, pts, bar, off, rolled, left ) {
		var v = [], a;
		for ( a = 1; a <= 24; a++ ) {
			v.push( pts[ a ] || 0 );
		}
		return eng.parse( turn + ' ' + v.join( ',' ) + ' ' + bar + ' ' + off + ' ' + ( rolled || '-' ) + ' ' + ( left || '-' ) );
	}
	function list( mv ) {
		return mv.map( function ( m ) {
			return m.from + '/' + m.to;
		} ).sort().join( ' ' );
	}
	var start = pos( 'w', { 24: 2, 13: 5, 8: 3, 6: 5, 1: -2, 12: -5, 17: -3, 19: -5 }, '0,0', '0,0' );
	eq( 'gv the start: roll first', eng.moves( start ).length, 0 );
	eq( 'gv the start: the button', eng.actions( start ).length, 1 );
	eq( 'gv 31 at the start: seven steps', list( eng.moves( eng.roll( start, 3, 1 ) ) ), '13/10 24/21 24/23 6/3 6/5 8/5 8/7' );
	var r = eng.roll( start, 3, 1 ), after = eng.apply( r, { from: 8, to: 5, die: 3, cap: false } );
	eq( 'gv a die played: the other left', after.dice.join(), '1' );
	after = eng.apply( after, { from: 6, to: 5, die: 1, cap: false } );
	eq( 'gv both played: Black rolls', after.turn + ( after.dice === null ), 'btrue' );
	// a checker on the bar enters first; a hit sends one there
	var bar = pos( 'w', { 13: 1, 22: -1, 23: -2 }, '1,0', '13,12', '31', '31' );
	eq( 'gv the bar enters first', list( eng.moves( bar ) ), '25/22 25/24' );
	var hit = eng.apply( bar, { from: 25, to: 22, die: 3, cap: true } );
	eq( 'gv a hit: to the bar', hit.bar.b, 1 );
	// only one of 6 and 5 can be played: the 6
	var one = pos( 'w', { 13: 1, 2: -2 }, '0,0', '14,13', '65', '65' );
	eq( 'gv only one die: the larger', list( eng.moves( one ) ), '13/7' );
	// bearing off with more than the point: only from the farthest
	var off = pos( 'w', { 5: 1, 3: 2, 20: -2 }, '0,0', '12,13', '61', '61' );
	eq( 'gv bearing off: not from 3 with a 6 while 5 is held', list( eng.moves( off ) ), '3/2 5/0 5/4' );
	// a roll with no move passes the turn
	var stuck = eng.roll( pos( 'w', { 13: 1, 7: -2, 8: -2, 2: -2 }, '0,0', '14,9' ), 6, 5 );
	eq( 'gv no move: the turn passes', stuck.turn, 'b' );
}() );

// Go (src/go/js/goban-keys.js, the play of the Go viewer): taking, suicide, ko
(function () {
	var GO = require( '../src/go/js/goban-keys.js' ), cols = 5, rows = 5, b = [], r;
	function at( c, rr ) {
		return rr * cols + c;
	}
	b[ at( 1, 0 ) ] = 'W';
	b[ at( 0, 0 ) ] = 'B';
	b[ at( 2, 0 ) ] = 'B';
	r = GO.play( b, cols, rows, 'B', at( 1, 1 ), -1 );
	eq( 'go a stone without liberty is taken', r.taken.join(), String( at( 1, 0 ) ) );
	b = [];
	b[ at( 1, 0 ) ] = 'W';
	b[ at( 0, 1 ) ] = 'W';
	eq( 'go suicide is not allowed', GO.play( b, cols, rows, 'B', at( 0, 0 ), -1 ), null );
	eq( 'go nor on a stone', GO.play( b, cols, rows, 'B', at( 1, 0 ), -1 ), null );
	b = [];
	b[ at( 1, 0 ) ] = 'B';
	b[ at( 0, 1 ) ] = 'B';
	b[ at( 1, 2 ) ] = 'B';
	b[ at( 2, 1 ) ] = 'B';
	b[ at( 2, 0 ) ] = 'W';
	b[ at( 3, 1 ) ] = 'W';
	b[ at( 2, 2 ) ] = 'W';
	r = GO.play( b, cols, rows, 'W', at( 1, 1 ), -1 );
	eq( 'go a ko: the point', r.ko, at( 2, 1 ) );
	eq( 'go a ko: not taken back at once', GO.play( r.b, cols, rows, 'B', at( 2, 1 ), r.ko ), null );
	eq( 'go a ko: elsewhere first, then it can', GO.play( r.b, cols, rows, 'B', at( 2, 1 ), -1 ) !== null, true );
}() );


// the labels of the moves, for the tree of history=yes
( function () {
	function find( eng, st, f ) {
		return eng.moves( st ).filter( f )[ 0 ];
	}
	var st = G.cv.parse( CHESS ), m = find( G.cv, st, function ( x ) {
		return x.from === 12 && x.to === 28;
	} );
	eq( 'label chess e2e4', G.cv.label( st, m ), 'e2e4' );
	st = G.cv.parse( '8/P7/8/8/8/8/8/k6K w - -' );
	m = find( G.cv, st, function ( x ) {
		return x.promo && x.as === 'Q';
	} );
	eq( 'label chess promotion', G.cv.label( st, m ), 'a7a8q' );
	st = G.sv.parse( '4k4/9/9/9/9/9/9/9/4K4 b P' );
	m = find( G.sv, st, function ( x ) {
		return x.drop && x.to === 31;
	} );
	eq( 'label shogi drop', G.sv.label( st, m ), 'P*5d' );
	st = G.sv.parse( 'lnsgkgsnl/1r5b1/ppppppppp/9/9/9/PPPPPPPPP/1B5R1/LNSGKGSNL b -' );
	m = find( G.sv, st, function ( x ) {
		return x.from === 56 && x.to === 47;
	} );
	eq( 'label shogi 7g7f', G.sv.label( st, m ), '7g7f' );
	st = G.dv.parse( 'B:W21,22,23,24,25,26,27,28,29,30,31,32:B1,2,3,4,5,6,7,8,9,10,11,12' );
	m = G.dv.moves( st )[ 0 ];
	eq( 'label checkers', /^\d+-\d+$/.test( G.dv.label( st, m ) ), true );
	st = G.xv.parse( 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w' );
	m = G.xv.moves( st ).filter( function ( x ) {
		return G.xv.label( st, x ) === 'h2e2';
	} )[ 0 ];
	eq( 'label xiangqi h2e2 exists', !!m, true );
}() );

console.log( checks + ' checks' );
if ( failed ) {
	console.log( 'FAILED: ' + failed );
	process.exit( 1 );
}
console.log( 'ok: ' + checks + '/' + checks + ' checks passed' );
