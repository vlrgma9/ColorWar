// Color WAR game engine: pure Dart, no Flutter, so it can be unit-tested.
//
// The field is a grid of cells. Each cell can be owned by one player
// (owner[]) and can hold one player's open trail (trailOwner[]).
import 'dart:math';
import 'dart:typed_data';

enum ItemType { booster, colorGun, neverDie, paintBomb, freeze, ghost, shrink }

const itemNames = {
  ItemType.booster: 'Booster',
  ItemType.colorGun: 'Color Gun',
  ItemType.neverDie: 'Never Die',
  ItemType.paintBomb: 'Paint Bomb',
  ItemType.freeze: 'Freeze',
  ItemType.ghost: 'Ghost',
  ItemType.shrink: 'Shrink',
};

class Item {
  final ItemType type;
  final int x, y;
  double age = 0;
  Item(this.type, this.x, this.y);
}

class Shot {
  double x, y;
  final double dx, dy;
  final int owner;
  double travelled = 0;
  Shot(this.x, this.y, this.dx, this.dy, this.owner);
}

/// A short floating text, e.g. "Booster!" or "KO".
class Pop {
  final String text;
  final double x, y;
  final int color;
  double age = 0;
  Pop(this.text, this.x, this.y, this.color);
}

class Player {
  final int id;
  final int character;
  final bool human;
  final String name;
  double x, y;
  double dirX = 0, dirY = -1;
  double? targetX, targetY;
  bool alive = true;
  double respawn = 0;
  final List<int> trail = [];
  int lastCell = -1;
  int area = 0;
  int knockOuts = 0;

  // Item effects (seconds left).
  double boost = 0, invincible = 0, ghost = 0, frozen = 0, slowed = 0;
  int gunShots = 0;
  double gunTimer = 0;

  // Bot brain.
  double legLeft = 0;
  int turnsLeft = 0;
  int turnSign = 1;
  bool goingHome = false;
  double thinkTimer = 0;
  int maxTrail = 30;

  Player(this.id, this.character, this.human, this.name, this.x, this.y);
}

class Game {
  static const int w = 48;
  static const int h = 80;
  static const int n = w * h;
  static const double baseSpeed = 7.0; // cells per second
  static const double respawnTime = 3.0;
  static const double goal = 0.5; // share of the field that wins at once
  static const int maxItems = 6;

  final Random rng;
  final Int8List owner = Int8List(n);
  final Int8List trailOwner = Int8List(n);
  final List<Player> players = [];
  final List<Item> items = [];
  final List<Shot> shots = [];
  final List<Pop> pops = [];
  final double duration;
  double timeLeft;
  double itemTimer = 3;
  bool over = false;

  Game({
    required int humanCharacter,
    required List<int> botCharacters,
    required List<String> names,
    this.duration = 180,
    int? seed,
  })  : rng = Random(seed),
        timeLeft = duration {
    owner.fillRange(0, n, -1);
    trailOwner.fillRange(0, n, -1);
    final chars = [humanCharacter, ...botCharacters];
    final spots = _startSpots(chars.length);
    for (var i = 0; i < chars.length; i++) {
      final s = spots[i];
      final p = Player(i, chars[i], i == 0, names[chars[i]], s.x + 0.5,
          s.y + 0.5);
      p.maxTrail = 18 + rng.nextInt(30);
      p.turnSign = rng.nextBool() ? 1 : -1;
      players.add(p);
      _paintHome(p);
    }
    for (var i = 0; i < 4; i++) {
      _spawnItem();
    }
    _countAreas();
  }

  Player get human => players[0];

  // ---------------------------------------------------------------- setup

  List<Point<int>> _startSpots(int count) {
    final spots = <Point<int>>[];
    var minDist = 16.0;
    var tries = 0;
    while (spots.length < count) {
      final p = Point(4 + rng.nextInt(w - 8), 4 + rng.nextInt(h - 8));
      if (spots.every((s) => s.distanceTo(p) >= minDist)) {
        spots.add(p);
      }
      if (++tries % 200 == 0) minDist *= 0.85;
    }
    return spots;
  }

  void _paintHome(Player p) {
    paintCircle(p, p.x, p.y, 2.6);
    p.lastCell = cellOf(p.x, p.y);
  }

  static int cellOf(double x, double y) =>
      y.floor().clamp(0, h - 1) * w + x.floor().clamp(0, w - 1);

  // --------------------------------------------------------------- update

  void update(double dt) {
    if (over) return;
    timeLeft = max(0, timeLeft - dt);

    for (final p in players) {
      p.boost = max(0, p.boost - dt);
      p.invincible = max(0, p.invincible - dt);
      p.ghost = max(0, p.ghost - dt);
      p.frozen = max(0, p.frozen - dt);
      p.slowed = max(0, p.slowed - dt);
      if (!p.alive) {
        p.respawn -= dt;
        if (p.respawn <= 0) _respawn(p);
        continue;
      }
      if (p.frozen > 0) continue;
      if (p.human) {
        _steerHuman(p);
      } else {
        _botThink(p, dt);
      }
      _move(p, dt);
      if (p.alive) _fireGun(p, dt);
    }

    _updateShots(dt);
    _updateItems(dt);
    for (final pop in pops) {
      pop.age += dt;
    }
    pops.removeWhere((p) => p.age > 1.2);

    _countAreas();
    final best = players.reduce((a, b) => a.area >= b.area ? a : b);
    if (timeLeft <= 0 || best.area >= goal * n) over = true;
  }

  double speedOf(Player p) {
    var s = baseSpeed;
    if (p.boost > 0) s *= 1.6;
    if (p.slowed > 0) s *= 0.55;
    if (!p.human) s *= 0.95;
    return s;
  }

  void _steerHuman(Player p) {
    final tx = p.targetX, ty = p.targetY;
    if (tx == null || ty == null) return;
    final dx = tx - p.x, dy = ty - p.y;
    final d = sqrt(dx * dx + dy * dy);
    if (d > 0.25) {
      p.dirX = dx / d;
      p.dirY = dy / d;
    }
  }

  /// Sets where the human's finger is, in cell units.
  void setTarget(double x, double y) {
    human.targetX = x.clamp(0.0, w.toDouble());
    human.targetY = y.clamp(0.0, h.toDouble());
  }

  void _move(Player p, double dt) {
    var dist = speedOf(p) * dt;
    if (p.human) {
      if (p.targetX == null) return; // waits for the first touch
      // Stop on the finger instead of overshooting and jittering.
      final dx = p.targetX! - p.x, dy = p.targetY! - p.y;
      dist = min(dist, sqrt(dx * dx + dy * dy));
    }
    final steps = max(1, (dist / 0.35).ceil());
    final step = dist / steps;
    for (var i = 0; i < steps; i++) {
      var nx = p.x + p.dirX * step;
      var ny = p.y + p.dirY * step;
      if (nx < 0.01 || nx > w - 0.01 || ny < 0.01 || ny > h - 0.01) {
        nx = nx.clamp(0.01, w - 0.01);
        ny = ny.clamp(0.01, h - 0.01);
        if (!p.human) _botBounce(p);
      }
      p.x = nx;
      p.y = ny;
      if (!p.human) p.legLeft -= step;
      final c = cellOf(p.x, p.y);
      if (c != p.lastCell) {
        p.lastCell = c;
        _enterCell(p, c);
        if (!p.alive) return;
      }
      _pickItems(p);
    }
  }

  void _enterCell(Player p, int c) {
    final t = trailOwner[c];
    if (t != -1 && t != p.id && p.ghost <= 0) {
      final q = players[t];
      if (q.invincible <= 0 && q.ghost <= 0) {
        knockOut(q, by: p);
      }
    }
    if (owner[c] == p.id) {
      if (p.trail.isNotEmpty) capture(p);
    } else if (trailOwner[c] != p.id) {
      trailOwner[c] = p.id;
      p.trail.add(c);
    }
  }

  /// Fills the player's trail and everything it encloses with their color.
  void capture(Player p) {
    for (final c in p.trail) {
      owner[c] = p.id;
      if (trailOwner[c] == p.id) trailOwner[c] = -1;
    }
    p.trail.clear();

    // Flood from the field border through cells that are not the player's;
    // whatever the flood cannot reach is enclosed.
    final reached = Uint8List(n);
    final queue = Int32List(n);
    var head = 0, tail = 0;
    void push(int c) {
      if (reached[c] == 0 && owner[c] != p.id) {
        reached[c] = 1;
        queue[tail++] = c;
      }
    }

    for (var x = 0; x < w; x++) {
      push(x);
      push((h - 1) * w + x);
    }
    for (var y = 0; y < h; y++) {
      push(y * w);
      push(y * w + w - 1);
    }
    while (head < tail) {
      final c = queue[head++];
      final x = c % w;
      if (x > 0) push(c - 1);
      if (x < w - 1) push(c + 1);
      if (c >= w) push(c - w);
      if (c < n - w) push(c + w);
    }
    final enclosed = Uint8List(n);
    for (var c = 0; c < n; c++) {
      if (reached[c] == 0 && owner[c] != p.id) {
        owner[c] = p.id;
        enclosed[c] = 1;
      }
    }
    // Anyone locked inside the new area is knocked out.
    for (final q in players) {
      if (q == p || !q.alive || q.invincible > 0) continue;
      if (enclosed[cellOf(q.x, q.y)] == 1) knockOut(q, by: p);
    }
  }

  void knockOut(Player q, {Player? by}) {
    if (!q.alive) return;
    for (final c in q.trail) {
      if (trailOwner[c] == q.id) trailOwner[c] = -1;
    }
    q.trail.clear();
    q.alive = false;
    q.respawn = respawnTime;
    q.gunShots = 0;
    q.goingHome = false;
    if (by != null) by.knockOuts++;
    pops.add(Pop('KO!', q.x, q.y, q.id));
  }

  void _respawn(Player p) {
    // Come back inside your own area if you still have some.
    final mine = <int>[];
    for (var c = 0; c < n; c++) {
      if (owner[c] == p.id) mine.add(c);
    }
    int c;
    if (mine.isNotEmpty) {
      c = mine[rng.nextInt(mine.length)];
    } else {
      c = rng.nextInt(n);
    }
    p.x = (c % w) + 0.5;
    p.y = (c ~/ w) + 0.5;
    p.x = p.x.clamp(3.5, w - 3.5);
    p.y = p.y.clamp(3.5, h - 3.5);
    p.alive = true;
    p.invincible = 1.5;
    p.targetX = null;
    p.targetY = null;
    _paintHome(p);
  }

  void paintCircle(Player p, double cx, double cy, double r) {
    final x0 = max(0, (cx - r).floor()), x1 = min(w - 1, (cx + r).floor());
    final y0 = max(0, (cy - r).floor()), y1 = min(h - 1, (cy + r).floor());
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
        if (dx * dx + dy * dy <= r * r) owner[y * w + x] = p.id;
      }
    }
  }

  void _countAreas() {
    final counts = List.filled(players.length, 0);
    for (var c = 0; c < n; c++) {
      final o = owner[c];
      if (o >= 0) counts[o]++;
    }
    for (final p in players) {
      p.area = counts[p.id];
    }
  }

  // --------------------------------------------------------- items & shots

  void _spawnItem() {
    if (items.length >= maxItems) return;
    for (var tries = 0; tries < 30; tries++) {
      final x = 1 + rng.nextInt(w - 2), y = 1 + rng.nextInt(h - 2);
      final tooClose = players.any(
              (p) => (p.x - x - 0.5).abs() + (p.y - y - 0.5).abs() < 6) ||
          items.any((i) => (i.x - x).abs() + (i.y - y).abs() < 6);
      if (tooClose) continue;
      final type = ItemType.values[rng.nextInt(ItemType.values.length)];
      items.add(Item(type, x, y));
      return;
    }
  }

  void _updateItems(double dt) {
    for (final i in items) {
      i.age += dt;
    }
    itemTimer -= dt;
    if (itemTimer <= 0) {
      _spawnItem();
      itemTimer = 3 + rng.nextDouble() * 4;
    }
  }

  void _pickItems(Player p) {
    for (var i = items.length - 1; i >= 0; i--) {
      final it = items[i];
      final dx = it.x + 0.5 - p.x, dy = it.y + 0.5 - p.y;
      if (dx * dx + dy * dy < 1.4 * 1.4) {
        items.removeAt(i);
        applyItem(p, it.type);
      }
    }
  }

  void applyItem(Player p, ItemType type) {
    pops.add(Pop('${itemNames[type]}!', p.x, p.y - 1.5, p.id));
    switch (type) {
      case ItemType.booster:
        p.boost = 5;
      case ItemType.colorGun:
        p.gunShots = 6;
        p.gunTimer = 0;
      case ItemType.neverDie:
        p.invincible = 6;
      case ItemType.paintBomb:
        paintCircle(p, p.x, p.y, 5.5);
        // The bomb counts as getting home: close any open trail.
        if (p.trail.isNotEmpty && owner[cellOf(p.x, p.y)] == p.id) capture(p);
      case ItemType.freeze:
        for (final q in players) {
          if (q != p && q.invincible <= 0) q.frozen = 3;
        }
      case ItemType.ghost:
        p.ghost = 6;
      case ItemType.shrink:
        for (final q in players) {
          if (q != p && q.invincible <= 0) q.slowed = 5;
        }
    }
  }

  void _fireGun(Player p, double dt) {
    if (p.gunShots <= 0) return;
    p.gunTimer -= dt;
    if (p.gunTimer > 0) return;
    p.gunTimer = 0.35;
    p.gunShots--;
    shots.add(Shot(p.x, p.y, p.dirX, p.dirY, p.id));
  }

  void _updateShots(double dt) {
    for (var i = shots.length - 1; i >= 0; i--) {
      final s = shots[i];
      final d = 24 * dt;
      s.x += s.dx * d;
      s.y += s.dy * d;
      s.travelled += d;
      final out = s.x < 0 || s.y < 0 || s.x >= w || s.y >= h;
      if (s.travelled >= 9 || out) {
        final p = players[s.owner];
        paintCircle(p, s.x.clamp(0, w - 0.01), s.y.clamp(0, h - 0.01), 2.6);
        shots.removeAt(i);
      }
    }
  }

  // ------------------------------------------------------------------ bots

  void _botBounce(Player p) {
    // Turn away from the wall we hit.
    if (p.x <= 0.02 || p.x >= w - 0.02) p.dirX = -p.dirX;
    if (p.y <= 0.02 || p.y >= h - 0.02) p.dirY = -p.dirY;
  }

  void _aim(Player p, double tx, double ty) {
    final dx = tx - p.x, dy = ty - p.y;
    final d = sqrt(dx * dx + dy * dy);
    if (d > 0.01) {
      p.dirX = dx / d;
      p.dirY = dy / d;
    }
  }

  void _botThink(Player p, double dt) {
    p.thinkTimer -= dt;
    final outside = p.trail.isNotEmpty;

    if (outside) {
      // Danger: an enemy close to me or to my trail end.
      var danger = false;
      for (final q in players) {
        if (q == p || !q.alive) continue;
        final dx = q.x - p.x, dy = q.y - p.y;
        if (dx * dx + dy * dy < 36) danger = true;
      }
      if (danger || p.trail.length > p.maxTrail) p.goingHome = true;
    }

    if (p.goingHome) {
      if (!outside) {
        p.goingHome = false;
      } else if (p.thinkTimer <= 0) {
        p.thinkTimer = 0.25;
        final home = _nearestOwned(p);
        if (home != null) _aim(p, home.x, home.y);
      }
      return;
    }

    if (p.thinkTimer > 0) {
      if (outside && p.legLeft <= 0) _botTurn(p);
      return;
    }
    p.thinkTimer = 0.3;

    // Go for an item or an enemy trail nearby.
    double bestD = 64;
    Point<double>? goal;
    for (final it in items) {
      final dx = it.x + 0.5 - p.x, dy = it.y + 0.5 - p.y;
      final d = dx * dx + dy * dy;
      if (d < bestD) {
        bestD = d;
        goal = Point(it.x + 0.5, it.y + 0.5);
      }
    }
    for (final q in players) {
      if (q == p || q.trail.isEmpty || q.ghost > 0 || q.invincible > 0) {
        continue;
      }
      // Look at a few cells of their trail.
      for (var i = 0; i < q.trail.length; i += 3) {
        final c = q.trail[i];
        final cx = c % w + 0.5, cy = c ~/ w + 0.5;
        final dx = cx - p.x, dy = cy - p.y;
        final d = dx * dx + dy * dy;
        if (d < bestD * 0.8) {
          bestD = d;
          goal = Point(cx, cy);
        }
      }
    }
    if (goal != null) {
      _aim(p, goal.x, goal.y);
      return;
    }

    if (!outside) {
      // Inside my land: head out for a new loop.
      if (p.legLeft <= 0 || rng.nextDouble() < 0.05) {
        final a = rng.nextDouble() * pi * 2;
        // Lean toward the middle so we don't hug walls.
        final mx = w / 2 - p.x, my = h / 2 - p.y;
        final ml = sqrt(mx * mx + my * my) + 1;
        p.dirX = cos(a) + mx / ml * 0.6;
        p.dirY = sin(a) + my / ml * 0.6;
        final l = sqrt(p.dirX * p.dirX + p.dirY * p.dirY);
        p.dirX /= l;
        p.dirY /= l;
        p.legLeft = 4 + rng.nextDouble() * 9;
        p.turnsLeft = 2;
        p.turnSign = rng.nextBool() ? 1 : -1;
      }
    } else if (p.legLeft <= 0) {
      _botTurn(p);
    }
  }

  void _botTurn(Player p) {
    if (p.turnsLeft <= 0) {
      p.goingHome = true;
      return;
    }
    p.turnsLeft--;
    final dx = p.dirX, dy = p.dirY;
    p.dirX = -dy * p.turnSign;
    p.dirY = dx * p.turnSign;
    p.legLeft = 4 + rng.nextDouble() * 10;
  }

  Point<double>? _nearestOwned(Player p) {
    var best = double.infinity;
    Point<double>? out;
    for (var c = 0; c < n; c++) {
      if (owner[c] != p.id) continue;
      final cx = c % w + 0.5, cy = c ~/ w + 0.5;
      final dx = cx - p.x, dy = cy - p.y;
      final d = dx * dx + dy * dy;
      if (d < best) {
        best = d;
        out = Point(cx, cy);
      }
    }
    return out;
  }

  // ---------------------------------------------------------------- result

  List<Player> get ranking =>
      [...players]..sort((a, b) => b.area.compareTo(a.area));

  double share(Player p) => p.area / n;
}
