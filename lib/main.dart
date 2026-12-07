import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() {
  runApp(const BoidsFlockingApp());
}

class BoidsFlockingApp extends StatelessWidget {
  const BoidsFlockingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Boids Flocking Ecosystem',
      theme: ThemeData.dark(useMaterial3: true),
      home: const BoidsScreen(),
    );
  }
}

enum FlockTheme { starlingDusk, coralReef, fireflyNight }

class _BoidAgent {
  Offset pos; // normalized 0..1
  Offset vel;
  final double sizeScale;

  _BoidAgent({required this.pos, required this.vel, required this.sizeScale});
}

class BoidsScreen extends StatefulWidget {
  const BoidsScreen({super.key});

  @override
  State<BoidsScreen> createState() => _BoidsScreenState();
}

class _BoidsScreenState extends State<BoidsScreen> {
  static const int _boidCount = 65;
  late List<_BoidAgent> _boids;

  double _cohesionWeight = 0.014;
  double _alignmentWeight = 0.055;
  double _separationWeight = 0.045;
  bool _predatorMode = true;
  FlockTheme _theme = FlockTheme.starlingDusk;

  Offset? _pointerNorm;
  Timer? _loop;
  final Random _rng = Random();

  @override
  void initState() {
    super.initState();
    _spawnFlock();
    _loop = Timer.periodic(const Duration(milliseconds: 18), (_) {
      if (!mounted) return;
      _stepFlocking();
    });
  }

  void _spawnFlock() {
    _boids = List.generate(_boidCount, (_) {
      final angle = _rng.nextDouble() * 2 * pi;
      final speed = 0.0045 + _rng.nextDouble() * 0.0025;
      return _BoidAgent(
        pos: Offset(_rng.nextDouble(), _rng.nextDouble()),
        vel: Offset(cos(angle) * speed, sin(angle) * speed),
        sizeScale: 0.8 + _rng.nextDouble() * 0.45,
      );
    });
    setState(() {});
  }

  void _stepFlocking() {
    const perceptionRadius = 0.13;
    const avoidRadius = 0.042;
    const maxSpeed = 0.0085;
    const minSpeed = 0.0035;

    final nextVels = List<Offset>.filled(_boids.length, Offset.zero);

    for (int i = 0; i < _boids.length; i++) {
      final b = _boids[i];
      Offset centerMass = Offset.zero;
      Offset avgVel = Offset.zero;
      Offset closeAvoid = Offset.zero;
      int neighbors = 0;

      for (int j = 0; j < _boids.length; j++) {
        if (i == j) continue;
        final other = _boids[j];
        final diff = other.pos - b.pos;
        final dist = diff.distance;

        if (dist < perceptionRadius && dist > 1e-6) {
          centerMass += other.pos;
          avgVel += other.vel;
          neighbors++;

          if (dist < avoidRadius) {
            closeAvoid -= diff / dist * (avoidRadius - dist);
          }
        }
      }

      Offset vel = b.vel;
      if (neighbors > 0) {
        centerMass = centerMass / neighbors.toDouble();
        avgVel = avgVel / neighbors.toDouble();

        vel += (centerMass - b.pos) * _cohesionWeight;
        vel += (avgVel - vel) * _alignmentWeight;
      }
      vel += closeAvoid * _separationWeight;

      // Pointer interaction: scatter as predator or attract as food
      if (_pointerNorm != null) {
        final toPtr = _pointerNorm! - b.pos;
        final dPtr = toPtr.distance;
        if (dPtr < 0.24 && dPtr > 1e-5) {
          final force = (toPtr / dPtr) * (0.24 - dPtr) * 0.012;
          vel += _predatorMode ? -force * 1.6 : force;
        }
      }

      // Soft boundary turn-back margin
      const margin = 0.06;
      const turnFactor = 0.00055;
      if (b.pos.dx < margin) vel += const Offset(turnFactor, 0);
      if (b.pos.dx > 1.0 - margin) vel -= const Offset(turnFactor, 0);
      if (b.pos.dy < margin) vel += const Offset(0, turnFactor);
      if (b.pos.dy > 1.0 - margin) vel -= const Offset(0, turnFactor);

      // Clamp speed
      final spd = vel.distance;
      if (spd > maxSpeed) {
        vel = (vel / spd) * maxSpeed;
      } else if (spd < minSpeed && spd > 1e-6) {
        vel = (vel / spd) * minSpeed;
      }

      nextVels[i] = vel;
    }

    for (int i = 0; i < _boids.length; i++) {
      _boids[i].vel = nextVels[i];
      _boids[i].pos += nextVels[i];
    }

    setState(() {});
  }

  @override
  void dispose() {
    _loop?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0D14),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text(
          'Boids Flocking Ecosystem',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              setState(() => _predatorMode = !_predatorMode);
            },
            icon: Icon(
              _predatorMode
                  ? Icons.warning_amber_rounded
                  : Icons.favorite_rounded,
            ),
            tooltip: _predatorMode
                ? 'Touch: Scatter Flock'
                : 'Touch: Attract Flock',
          ),
          IconButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              _spawnFlock();
            },
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Respawn Flock',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF131824),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _predatorMode
                        ? 'Touch Mode: Scatter (Predator)'
                        : 'Touch Mode: Attract (Beacon)',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: _predatorMode
                          ? const Color(0xFFF43F5E)
                          : const Color(0xFF34D399),
                    ),
                  ),
                  const Text(
                    'Hold & drag inside',
                    style: TextStyle(fontSize: 11, color: Colors.white54),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final boxSize = Size(
                    constraints.maxWidth,
                    constraints.maxHeight,
                  );
                  return GestureDetector(
                    onPanDown: (d) {
                      setState(() {
                        _pointerNorm = Offset(
                          d.localPosition.dx / boxSize.width,
                          d.localPosition.dy / boxSize.height,
                        );
                      });
                    },
                    onPanUpdate: (d) {
                      setState(() {
                        _pointerNorm = Offset(
                          (d.localPosition.dx / boxSize.width).clamp(0.0, 1.0),
                          (d.localPosition.dy / boxSize.height).clamp(0.0, 1.0),
                        );
                      });
                    },
                    onPanEnd: (_) => setState(() => _pointerNorm = null),
                    onPanCancel: () => setState(() => _pointerNorm = null),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.white12, width: 1.5),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: CustomPaint(
                          painter: _BoidsCanvasPainter(
                            boids: _boids,
                            theme: _theme,
                            pointerNorm: _pointerNorm,
                            predatorMode: _predatorMode,
                          ),
                          size: Size.infinite,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _themeChip(
                    FlockTheme.starlingDusk,
                    'Starling Dusk',
                    const Color(0xFF38BDF8),
                  ),
                  _themeChip(
                    FlockTheme.coralReef,
                    'Coral Reef',
                    const Color(0xFF2DD4BF),
                  ),
                  _themeChip(
                    FlockTheme.fireflyNight,
                    'Fireflies',
                    const Color(0xFFFBBF24),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const SizedBox(
                  width: 82,
                  child: Text(
                    'Cohesion:',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _cohesionWeight,
                    min: 0.002,
                    max: 0.035,
                    onChanged: (v) => setState(() => _cohesionWeight = v),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeChip(FlockTheme t, String label, Color dotColor) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        selected: _theme == t,
        onSelected: (_) {
          HapticFeedback.selectionClick();
          setState(() => _theme = t);
        },
        avatar: CircleAvatar(backgroundColor: dotColor, radius: 6),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _BoidsCanvasPainter extends CustomPainter {
  final List<_BoidAgent> boids;
  final FlockTheme theme;
  final Offset? pointerNorm;
  final bool predatorMode;

  _BoidsCanvasPainter({
    required this.boids,
    required this.theme,
    required this.pointerNorm,
    required this.predatorMode,
  });

  Color get _bgColor {
    switch (theme) {
      case FlockTheme.starlingDusk:
        return const Color(0xFF0E1525);
      case FlockTheme.coralReef:
        return const Color(0xFF072227);
      case FlockTheme.fireflyNight:
        return const Color(0xFF0A120E);
    }
  }

  Color get _boidColor {
    switch (theme) {
      case FlockTheme.starlingDusk:
        return const Color(0xFF7DD3FC);
      case FlockTheme.coralReef:
        return const Color(0xFF5EEAD4);
      case FlockTheme.fireflyNight:
        return const Color(0xFFFDE047);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _bgColor);

    if (pointerNorm != null) {
      final p = Offset(
        pointerNorm!.dx * size.width,
        pointerNorm!.dy * size.height,
      );
      final ringColor = predatorMode
          ? const Color(0xFFF43F5E)
          : const Color(0xFF34D399);
      canvas.drawCircle(
        p,
        46,
        Paint()..color = ringColor.withValues(alpha: 0.14),
      );
      canvas.drawCircle(p, 6, Paint()..color = ringColor);
    }

    final agentPaint = Paint()..color = _boidColor;
    final glowPaint = Paint()..color = _boidColor.withValues(alpha: 0.22);

    for (final b in boids) {
      final pos = Offset(b.pos.dx * size.width, b.pos.dy * size.height);
      final angle = atan2(b.vel.dy, b.vel.dx);
      final len = 11.0 * b.sizeScale;
      final wing = 4.6 * b.sizeScale;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle);

      if (theme == FlockTheme.fireflyNight) {
        canvas.drawCircle(Offset.zero, len * 0.9, glowPaint);
      }

      final path = Path()
        ..moveTo(len * 0.7, 0)
        ..lineTo(-len * 0.5, -wing)
        ..lineTo(-len * 0.25, 0)
        ..lineTo(-len * 0.5, wing)
        ..close();

      canvas.drawPath(path, agentPaint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BoidsCanvasPainter oldDelegate) => true;
}
