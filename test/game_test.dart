import 'package:color_war/game.dart';
import 'package:flutter_test/flutter_test.dart';

Game newGame({int bots = 3, int seed = 1}) => Game(
      humanCharacter: 0,
      botCharacters: [for (var i = 1; i <= bots; i++) i],
      names: List.generate(8, (i) => 'P$i'),
      seed: seed,
    );

void walk(Game g, Player p, double tx, double ty) {
  g.setTarget(tx, ty);
  for (var i = 0; i < 400; i++) {
    g.update(1 / 60);
    if ((p.x - tx).abs() < 0.05 && (p.y - ty).abs() < 0.05) return;
  }
}

void main() {
  test('a loop back home fills the enclosed area', () {
    final g = newGame(bots: 1);
    g.players[1].frozen = 999; // keep the bot still
    final me = g.human;
    final start = me.area;
    final sx = me.x, sy = me.y;
    final dx = sx < Game.w / 2 ? 1 : -1;
    final dy = sy < Game.h / 2 ? 1 : -1;
    walk(g, me, sx + dx * 8, sy);
    walk(g, me, sx + dx * 8, sy + dy * 8);
    walk(g, me, sx, sy + dy * 8);
    expect(me.trail, isNotEmpty);
    walk(g, me, sx, sy);
    expect(me.trail, isEmpty);
    expect(me.area, greaterThan(start + 50));
  });

  test('touching an open trail knocks its owner out', () {
    final g = newGame(bots: 1);
    final bot = g.players[1];
    bot.frozen = 999;
    final c = Game.cellOf(10.5, 10.5);
    g.trailOwner[c] = bot.id;
    bot.trail.add(c);
    final me = g.human;
    me.x = 10.5;
    me.y = 12.5;
    me.lastCell = Game.cellOf(me.x, me.y);
    walk(g, me, 10.5, 9.5);
    expect(bot.alive, isFalse);
    expect(g.trailOwner[c], isNot(bot.id));
    // Back after 3 seconds.
    for (var i = 0; i < 200; i++) {
      g.update(1 / 60);
    }
    expect(bot.alive, isTrue);
  });

  test('bots play a whole match without errors and paint land', () {
    final g = newGame(bots: 7, seed: 7);
    final start = [for (final p in g.players) p.area];
    for (var i = 0; i < 60 * 60 && !g.over; i++) {
      g.update(1 / 60);
    }
    var grew = 0;
    for (final p in g.players.skip(1)) {
      if (p.area > start[p.id]) grew++;
    }
    expect(grew, greaterThanOrEqualTo(4));
  });

  test('every item can be used', () {
    final g = newGame(bots: 2);
    for (final t in ItemType.values) {
      g.applyItem(g.human, t);
    }
    for (var i = 0; i < 120; i++) {
      g.update(1 / 60);
    }
    expect(g.players[1].frozen, greaterThan(0));
  });
}
