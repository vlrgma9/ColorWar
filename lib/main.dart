import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'characters.dart';
import 'field_painter.dart';
import 'game.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const ColorWarApp());
}

class ColorWarApp extends StatelessWidget {
  const ColorWarApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Color WAR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1E63D6),
        scaffoldBackgroundColor: const Color(0xFFFFFBF2),
      ),
      home: const MenuScreen(),
    );
  }
}

// ------------------------------------------------------------------- menu

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  int character = 0;
  int opponents = 3;
  int minutes = 3;

  void _start() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => GameScreen(
          character: character, opponents: opponents, minutes: minutes),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            const _Title(),
            const SizedBox(height: 6),
            const Text(
              'Paint the biggest area to win!',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.black54),
            ),
            const SizedBox(height: 24),
            const _Label('1. Pick a character'),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              children: [
                for (var i = 0; i < characters.length; i++)
                  _CharacterCard(
                    index: i,
                    selected: i == character,
                    onTap: () => setState(() => character = i),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _Label('2. Opponents: $opponents'),
            Slider(
              value: opponents.toDouble(),
              min: 1,
              max: 7,
              divisions: 6,
              label: '$opponents',
              onChanged: (v) => setState(() => opponents = v.round()),
            ),
            const SizedBox(height: 8),
            const _Label('3. Match time'),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 2, label: Text('2 min')),
                ButtonSegment(value: 3, label: Text('3 min')),
                ButtonSegment(value: 5, label: Text('5 min')),
              ],
              selected: {minutes},
              onSelectionChanged: (s) => setState(() => minutes = s.first),
            ),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _start,
              style: FilledButton.styleFrom(
                backgroundColor: characters[character].color,
                padding: const EdgeInsets.symmetric(vertical: 18),
                textStyle:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              child: const Text('START'),
            ),
            const SizedBox(height: 28),
            const _Label('How to play'),
            const _Rule('👆', 'Touch the screen. Your character runs to your finger.'),
            const _Rule('🖍️', 'Leave your color, draw a loop, and come back to fill it.'),
            const _Rule('✂️', 'Touch an enemy\'s open trail to knock them out for 3 s.'),
            const _Rule('🔒', 'Anyone trapped inside your new area is knocked out too.'),
            const _Rule('🏆', 'Biggest area when time ends wins, or cover 50% first!'),
            const SizedBox(height: 16),
            const _Label('Items'),
            for (final t in ItemType.values)
              _Rule(itemEmoji[t]!, '${itemNames[t]}: ${itemHelp[t]}'),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    const letters = 'Color WAR';
    return Center(
      child: Text.rich(
        TextSpan(children: [
          for (var i = 0; i < letters.length; i++)
            TextSpan(
              text: letters[i],
              style: TextStyle(
                color: characters[i % characters.length].color,
              ),
            ),
        ]),
        style: const TextStyle(
          fontSize: 52,
          fontWeight: FontWeight.w900,
          letterSpacing: 1,
          shadows: [Shadow(color: Colors.black26, offset: Offset(2, 3))],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      );
}

class _Rule extends StatelessWidget {
  final String icon, text;
  const _Rule(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 32,
                child: Text(icon, style: const TextStyle(fontSize: 18))),
            Expanded(
                child: Text(text, style: const TextStyle(fontSize: 15))),
          ],
        ),
      );
}

class _CharacterCard extends StatelessWidget {
  final int index;
  final bool selected;
  final VoidCallback onTap;
  const _CharacterCard(
      {required this.index, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final info = characters[index];
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: selected ? info.color.withValues(alpha: 0.18) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? info.color : Colors.black12,
            width: selected ? 3 : 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: CustomPaint(painter: _CharacterPainter(index)),
            ),
            const SizedBox(height: 4),
            Text(info.name,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: selected ? info.color : Colors.black87)),
          ],
        ),
      ),
    );
  }
}

class _CharacterPainter extends CustomPainter {
  final int index;
  _CharacterPainter(this.index);

  @override
  void paint(Canvas canvas, Size size) {
    drawCharacter(canvas, index, size.center(Offset.zero), size.width * 0.4);
  }

  @override
  bool shouldRepaint(covariant _CharacterPainter old) => old.index != index;
}

// ------------------------------------------------------------------- game

class GameScreen extends StatefulWidget {
  final int character, opponents, minutes;
  const GameScreen(
      {super.key,
      required this.character,
      required this.opponents,
      required this.minutes});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late Game game;
  late final Ticker ticker;
  Duration last = Duration.zero;
  double time = 0;
  bool paused = false;
  Rect field = Rect.zero;

  @override
  void initState() {
    super.initState();
    _newGame();
    ticker = createTicker(_tick)..start();
  }

  void _newGame() {
    final others = [
      for (var i = 0; i < characters.length; i++)
        if (i != widget.character) i
    ]..shuffle();
    game = Game(
      humanCharacter: widget.character,
      botCharacters: others.take(widget.opponents).toList(),
      names: [for (final c in characters) c.name],
      duration: widget.minutes * 60.0,
    );
  }

  void _tick(Duration now) {
    final dt = ((now - last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    last = now;
    if (paused) return;
    time += dt;
    final wasOver = game.over;
    game.update(dt);
    if (!wasOver && game.over) HapticFeedback.heavyImpact();
    setState(() {});
  }

  @override
  void dispose() {
    ticker.dispose();
    super.dispose();
  }

  void _touch(Offset pos) {
    if (paused || game.over || field.isEmpty) return;
    final cell = field.width / Game.w;
    game.setTarget((pos.dx - field.left) / cell, (pos.dy - field.top) / cell);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF2B2B2B),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _Hud(
                  game: game,
                  onPause: () => setState(() => paused = true),
                ),
                Expanded(
                  child: LayoutBuilder(builder: (context, box) {
                    final aspect = Game.w / Game.h;
                    var fw = box.maxWidth - 12;
                    var fh = fw / aspect;
                    if (fh > box.maxHeight - 12) {
                      fh = box.maxHeight - 12;
                      fw = fh * aspect;
                    }
                    field = Rect.fromLTWH((box.maxWidth - fw) / 2,
                        (box.maxHeight - fh) / 2, fw, fh);
                    return Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: (e) => _touch(e.localPosition),
                      onPointerMove: (e) => _touch(e.localPosition),
                      child: CustomPaint(
                        size: Size(box.maxWidth, box.maxHeight),
                        painter: FieldPainter(game, field, time),
                      ),
                    );
                  }),
                ),
              ],
            ),
            if (!game.human.alive && !game.over)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(
                    child: _Banner(
                        'Knocked out!\nBack in ${game.human.respawn.ceil()}'),
                  ),
                ),
              ),
            if (paused) _pauseOverlay(),
            if (game.over) _resultOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _pauseOverlay() => _Overlay(children: [
        const Text('Paused',
            style: TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
        const SizedBox(height: 20),
        FilledButton(
            onPressed: () => setState(() => paused = false),
            child: const Text('Resume')),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Quit to menu')),
      ]);

  Widget _resultOverlay() {
    final rank = game.ranking;
    final won = rank.first.human;
    return _Overlay(children: [
      Text(won ? '🏆 You win!' : 'Game over',
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900)),
      const SizedBox(height: 16),
      for (var i = 0; i < rank.length; i++)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              SizedBox(
                  width: 28,
                  child: Text('${i + 1}.',
                      style: const TextStyle(fontWeight: FontWeight.w800))),
              SizedBox(
                width: 26,
                height: 26,
                child: CustomPaint(
                    painter: _CharacterPainter(rank[i].character)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  rank[i].human ? '${rank[i].name} (you)' : rank[i].name,
                  style: TextStyle(
                      fontWeight:
                          rank[i].human ? FontWeight.w900 : FontWeight.w500),
                ),
              ),
              Text('${(game.share(rank[i]) * 100).toStringAsFixed(1)}%',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      const SizedBox(height: 20),
      FilledButton(
          onPressed: () => setState(() {
                _newGame();
                time = 0;
              }),
          child: const Text('Play again')),
      const SizedBox(height: 8),
      OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Menu')),
    ]);
  }
}

class _Overlay extends StatelessWidget {
  final List<Widget> children;
  const _Overlay({required this.children});

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: Container(
          color: Colors.black54,
          alignment: Alignment.center,
          child: Container(
            width: 300,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
      );
}

class _Banner extends StatelessWidget {
  final String text;
  const _Banner(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w900)),
      );
}

class _Hud extends StatelessWidget {
  final Game game;
  final VoidCallback onPause;
  const _Hud({required this.game, required this.onPause});

  @override
  Widget build(BuildContext context) {
    final me = game.human;
    final rank = game.ranking;
    final myRank = rank.indexOf(me) + 1;
    final t = game.timeLeft.ceil();
    final clock = '${t ~/ 60}:${(t % 60).toString().padLeft(2, '0')}';
    final effects = <String>[
      if (me.boost > 0) '${itemEmoji[ItemType.booster]} ${me.boost.ceil()}',
      if (me.gunShots > 0) '${itemEmoji[ItemType.colorGun]} ×${me.gunShots}',
      if (me.invincible > 0)
        '${itemEmoji[ItemType.neverDie]} ${me.invincible.ceil()}',
      if (me.ghost > 0) '${itemEmoji[ItemType.ghost]} ${me.ghost.ceil()}',
      if (me.frozen > 0) '${itemEmoji[ItemType.freeze]} ${me.frozen.ceil()}',
      if (me.slowed > 0) '${itemEmoji[ItemType.shrink]} ${me.slowed.ceil()}',
    ];
    const white = TextStyle(color: Colors.white, fontWeight: FontWeight.w900);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 4, 0),
      child: Column(
        children: [
          Row(
            children: [
              Text(clock,
                  style: white.copyWith(
                      fontSize: 24,
                      color: t <= 10 ? Colors.redAccent : Colors.white)),
              const SizedBox(width: 14),
              Text('${(game.share(me) * 100).toStringAsFixed(1)}%',
                  style: white.copyWith(
                      fontSize: 22,
                      color: characters[me.character].color)),
              const SizedBox(width: 8),
              Text('#$myRank', style: white.copyWith(fontSize: 18)),
              const Spacer(),
              for (final e in effects)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(e, style: white.copyWith(fontSize: 14)),
                ),
              IconButton(
                onPressed: onPause,
                icon: const Icon(Icons.pause_circle_filled,
                    color: Colors.white, size: 30),
              ),
            ],
          ),
          // Everyone's share, with the 50% goal marked.
          SizedBox(
            height: 12,
            child: LayoutBuilder(builder: (context, box) {
              return Stack(children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white12,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                Row(children: [
                  for (final p in rank)
                    Container(
                      width: max(0, box.maxWidth * game.share(p)),
                      color: characters[p.character].color,
                    ),
                ]),
                Positioned(
                  left: box.maxWidth * Game.goal - 1,
                  top: 0,
                  bottom: 0,
                  child: Container(width: 2, color: Colors.white),
                ),
              ]);
            }),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}
