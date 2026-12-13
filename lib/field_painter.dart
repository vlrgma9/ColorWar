import 'dart:math';

import 'package:flutter/material.dart';

import 'characters.dart';
import 'game.dart';

class FieldPainter extends CustomPainter {
  final Game game;
  final Rect field;
  final double time;

  FieldPainter(this.game, this.field, this.time);

  static final Map<ItemType, TextPainter> _emoji = {};

  Color colorOf(int id) => characters[game.players[id].character].color;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = field.width / Game.w;
    final w = Game.w, h = Game.h;

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(field, const Radius.circular(10)));
    canvas.drawRect(field, Paint()..color = const Color(0xFFF6F3EC));

    // Light dot grid so movement is easy to see.
    final dot = Paint()..color = const Color(0x14000000);
    for (var y = 2; y < h; y += 4) {
      for (var x = 2; x < w; x += 4) {
        canvas.drawCircle(
            Offset(field.left + x * cell, field.top + y * cell), cell * 0.12, dot);
      }
    }

    // Painted land, drawn as runs per row.
    // Opaque, non-antialiased fills so rows meet without seams.
    final land = Paint()..isAntiAlias = false;
    final landColors = [
      for (final p in game.players)
        Color.lerp(const Color(0xFFF6F3EC), colorOf(p.id), 0.8)!
    ];
    for (var y = 0; y < h; y++) {
      var x = 0;
      while (x < w) {
        final o = game.owner[y * w + x];
        if (o < 0) {
          x++;
          continue;
        }
        var e = x + 1;
        while (e < w && game.owner[y * w + e] == o) {
          e++;
        }
        land.color = landColors[o];
        canvas.drawRect(
            Rect.fromLTRB(field.left + x * cell, field.top + y * cell,
                field.left + e * cell + 0.5, field.top + (y + 1) * cell + 0.5),
            land);
        x = e;
      }
    }

    // Open trails.
    final trailPaint = Paint();
    for (final p in game.players) {
      if (p.trail.isEmpty) continue;
      final ghost = p.ghost > 0;
      trailPaint.color =
          colorOf(p.id).withValues(alpha: ghost ? 0.25 : 0.5);
      final inner = Paint()
        ..color = Colors.white.withValues(alpha: ghost ? 0.15 : 0.35);
      for (final c in p.trail) {
        if (game.trailOwner[c] != p.id) continue;
        final r = Rect.fromLTWH(field.left + (c % w) * cell,
            field.top + (c ~/ w) * cell, cell, cell);
        canvas.drawRect(r, trailPaint);
        canvas.drawRect(r.deflate(cell * 0.3), inner);
      }
    }

    // Items.
    for (final it in game.items) {
      final bob = sin(it.age * 3 + it.x) * cell * 0.25;
      final c = Offset(field.left + (it.x + 0.5) * cell,
          field.top + (it.y + 0.5) * cell + bob);
      final pop = min(1.0, it.age * 3);
      final r = cell * 1.25 * pop;
      canvas.drawCircle(c, r, Paint()..color = Colors.white);
      canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.18
            ..color = const Color(0xFF333333));
      final tp = _emoji.putIfAbsent(it.type, () {
        return TextPainter(
          text: TextSpan(
              text: itemEmoji[it.type], style: TextStyle(fontSize: cell * 1.4)),
          textDirection: TextDirection.ltr,
        )..layout();
      });
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(pop);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    // Color gun shots.
    for (final s in game.shots) {
      final c = Offset(field.left + s.x * cell, field.top + s.y * cell);
      canvas.drawCircle(c, cell * 0.7, Paint()..color = Colors.white);
      canvas.drawCircle(c, cell * 0.5, Paint()..color = colorOf(s.owner));
    }

    // Finger target.
    final hu = game.human;
    if (hu.alive && hu.targetX != null) {
      final c = Offset(
          field.left + hu.targetX! * cell, field.top + hu.targetY! * cell);
      canvas.drawCircle(
          c,
          cell * 0.9,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = colorOf(0).withValues(alpha: 0.6));
    }

    // Players.
    for (final p in game.players) {
      if (!p.alive) continue;
      final c = Offset(field.left + p.x * cell, field.top + p.y * cell);
      var r = cell * 1.15;
      if (p.slowed > 0) r *= 0.7;
      if (p.invincible > 0) {
        canvas.drawCircle(
            c,
            r * 1.55 + sin(time * 10) * cell * 0.15,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = cell * 0.3
              ..color = const Color(0xCCFFC400));
      }
      if (p.boost > 0) {
        for (var i = 1; i <= 3; i++) {
          canvas.drawCircle(
              c - Offset(p.dirX, p.dirY) * (cell * 0.9 * i),
              r * (0.6 - i * 0.12),
              Paint()..color = colorOf(p.id).withValues(alpha: 0.35));
        }
      }
      drawCharacter(canvas, p.character, c, r,
          opacity: p.ghost > 0 ? 0.45 : 1, look: Offset(p.dirX, p.dirY));
      if (p.frozen > 0) {
        canvas.drawCircle(
            c, r * 1.3, Paint()..color = const Color(0x8890CAF9));
        canvas.drawCircle(
            c,
            r * 1.3,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = Colors.white);
      }
      if (p.human) {
        // "You" marker.
        final top = c - Offset(0, r * 1.7 + sin(time * 5) * cell * 0.2);
        final tri = Path()
          ..moveTo(top.dx - cell * 0.55, top.dy - cell * 0.6)
          ..lineTo(top.dx + cell * 0.55, top.dy - cell * 0.6)
          ..lineTo(top.dx, top.dy)
          ..close();
        canvas.drawPath(tri, Paint()..color = const Color(0xFF222222));
      }
    }

    // Floating texts.
    for (final pop in game.pops) {
      final t = pop.age / 1.2;
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            fontSize: cell * 1.6,
            fontWeight: FontWeight.w900,
            color: colorOf(pop.color).withValues(alpha: 1 - t),
            shadows: [
              Shadow(
                  color: Colors.white.withValues(alpha: 1 - t), blurRadius: 3)
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final c = Offset(field.left + pop.x * cell,
          field.top + pop.y * cell - t * cell * 3);
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
    }

    canvas.restore();
    canvas.drawRRect(
        RRect.fromRectAndRadius(field, const Radius.circular(10)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF2B2B2B));
  }

  @override
  bool shouldRepaint(covariant FieldPainter old) => true;
}
