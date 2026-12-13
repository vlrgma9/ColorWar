import 'dart:math';
import 'dart:ui';

import 'game.dart';

class CharacterInfo {
  final String name;
  final Color color;
  const CharacterInfo(this.name, this.color);
}

const characters = [
  CharacterInfo('Blaze', Color(0xFFE53935)),
  CharacterInfo('Sunny', Color(0xFFFB8C00)),
  CharacterInfo('Buzz', Color(0xFFF2B705)),
  CharacterInfo('Leaf', Color(0xFF43A047)),
  CharacterInfo('Mint', Color(0xFF00ACC1)),
  CharacterInfo('Wave', Color(0xFF1E63D6)),
  CharacterInfo('Grape', Color(0xFF8E24AA)),
  CharacterInfo('Bubble', Color(0xFFEC407A)),
];

const itemEmoji = {
  ItemType.booster: '⚡',
  ItemType.colorGun: '🔫',
  ItemType.neverDie: '🛡️',
  ItemType.paintBomb: '💣',
  ItemType.freeze: '❄️',
  ItemType.ghost: '👻',
  ItemType.shrink: '🐌',
};

const itemHelp = {
  ItemType.booster: 'Run 60% faster for 5 s',
  ItemType.colorGun: 'Fires 6 paint blobs ahead',
  ItemType.neverDie: 'Can\'t be knocked out for 6 s',
  ItemType.paintBomb: 'Paints a big circle around you',
  ItemType.freeze: 'Everyone else stops for 3 s',
  ItemType.ghost: 'Your trail can\'t be cut for 6 s',
  ItemType.shrink: 'Everyone else shrinks and slows for 5 s',
};

/// Each character has its own body shape.
Path characterPath(int index, Offset c, double r) {
  Path poly(int sides, double rot, [double inner = 0]) {
    final p = Path();
    final count = inner > 0 ? sides * 2 : sides;
    for (var i = 0; i < count; i++) {
      final rr = inner > 0 && i.isOdd ? r * inner : r;
      final a = rot + i * 2 * pi / count;
      final pt = c + Offset(cos(a) * rr, sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  switch (index % 8) {
    case 0:
      return Path()..addOval(Rect.fromCircle(center: c, radius: r));
    case 1:
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCircle(center: c, radius: r * 0.88),
            Radius.circular(r * 0.3)));
    case 2:
      return poly(3, -pi / 2).shift(Offset(0, r * 0.15));
    case 3:
      return poly(5, -pi / 2, 0.55);
    case 4:
      return poly(4, -pi / 2);
    case 5:
      return poly(6, 0);
    case 6:
      return poly(5, -pi / 2);
    default:
      // Plus / cross shape.
      final t = r * 0.42;
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: r * 2, height: t * 2),
            Radius.circular(t * 0.5)))
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: t * 2, height: r * 2),
            Radius.circular(t * 0.5)));
  }
}

void drawCharacter(Canvas canvas, int index, Offset c, double r,
    {double opacity = 1, Offset look = const Offset(0, -1)}) {
  final info = characters[index];
  final body = characterPath(index, c, r);
  canvas.drawPath(
      body.shift(Offset(0, r * 0.12)),
      Paint()
        ..color = const Color(0x33000000).withValues(alpha: 0.2 * opacity));
  canvas.drawPath(
      body, Paint()..color = info.color.withValues(alpha: opacity));
  canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = max(1.2, r * 0.14)
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFFFFFFF).withValues(alpha: opacity));
  // Eyes look where the character is going.
  final eye = r * 0.22;
  final off = Offset(look.dx * r * 0.1, look.dy * r * 0.1);
  for (final s in [-1.0, 1.0]) {
    final e = c + Offset(s * r * 0.32, -r * 0.08) + off;
    canvas.drawCircle(
        e, eye, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: opacity));
    canvas.drawCircle(e + Offset(look.dx * eye * 0.4, look.dy * eye * 0.4),
        eye * 0.55, Paint()..color = const Color(0xFF222222).withValues(alpha: opacity));
  }
}
