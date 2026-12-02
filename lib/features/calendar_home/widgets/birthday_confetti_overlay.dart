import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 角色生日慶生彩帶飄落動畫層（不阻擋任何點擊事件，播放完畢自動靜止）
class BirthdayConfettiOverlay extends StatefulWidget {
  const BirthdayConfettiOverlay({
    super.key,
    required this.triggerCount,
    required this.primaryColor,
    required this.child,
  });

  /// 當 `triggerCount > 0` 或遞增時觸發一波慶生彩帶
  final int triggerCount;
  final Color primaryColor;
  final Widget child;

  @override
  State<BirthdayConfettiOverlay> createState() =>
      _BirthdayConfettiOverlayState();
}

class _BirthdayConfettiOverlayState extends State<BirthdayConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  List<_ConfettiParticle> _particles = const [];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    if (widget.triggerCount > 0) {
      _burst();
    }
  }

  @override
  void didUpdateWidget(covariant BirthdayConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerCount > oldWidget.triggerCount) {
      _burst();
    }
  }

  void _burst() {
    final rng = math.Random();
    final palette = <Color>[
      widget.primaryColor,
      const Color(0xFFFFCA28),
      const Color(0xFFF48FB1),
      const Color(0xFF4FC3F7),
      const Color(0xFF81C784),
      const Color(0xFFCE93D8),
    ];

    _particles = List.generate(46, (_) {
      return _ConfettiParticle(
        startX: rng.nextDouble(),
        startY: -0.05 - rng.nextDouble() * 0.35,
        speedY: 0.75 + rng.nextDouble() * 0.65,
        driftX: (rng.nextDouble() - 0.5) * 0.28,
        wobbleFreq: 3.0 + rng.nextDouble() * 5.0,
        rotationSpeed: (rng.nextDouble() - 0.5) * 8.0,
        width: 6.0 + rng.nextDouble() * 5.0,
        height: 4.0 + rng.nextDouble() * 4.0,
        color: palette[rng.nextInt(palette.length)],
      );
    });

    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                if (!_controller.isAnimating || _particles.isEmpty) {
                  return const SizedBox.shrink();
                }
                return CustomPaint(
                  painter: _ConfettiPainter(
                    progress: _controller.value,
                    particles: _particles,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.startX,
    required this.startY,
    required this.speedY,
    required this.driftX,
    required this.wobbleFreq,
    required this.rotationSpeed,
    required this.width,
    required this.height,
    required this.color,
  });

  final double startX;
  final double startY;
  final double speedY;
  final double driftX;
  final double wobbleFreq;
  final double rotationSpeed;
  final double width;
  final double height;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({required this.progress, required this.particles});

  final double progress;
  final List<_ConfettiParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    final fade = progress > 0.75 ? (1.0 - (progress - 0.75) / 0.25) : 1.0;
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final y = (p.startY + p.speedY * progress) * size.height;
      if (y < -20 || y > size.height + 20) continue;

      final wobble = math.sin(progress * p.wobbleFreq * math.pi) * 14.0;
      final x = (p.startX + p.driftX * progress) * size.width + wobble;

      paint.color = p.color.withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * p.rotationSpeed);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.width,
            height: p.height,
          ),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
