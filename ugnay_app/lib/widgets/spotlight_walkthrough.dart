import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

class WalkthroughStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;
  final double borderRadius;
  final EdgeInsets padding;

  const WalkthroughStep({
    required this.targetKey,
    required this.title,
    required this.description,
    required this.icon,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.all(6),
  });
}

Future<void> showSpotlightWalkthrough({
  required BuildContext context,
  required List<WalkthroughStep> steps,
  VoidCallback? onComplete,
}) async {
  if (steps.isEmpty) return;
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    barrierLabel: 'App walkthrough',
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, _, _) => _SpotlightWalkthroughOverlay(
      steps: steps,
      onClose: () {
        Navigator.of(dialogContext).pop();
        onComplete?.call();
      },
    ),
    transitionBuilder: (_, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  );
}

class _SpotlightWalkthroughOverlay extends StatefulWidget {
  final List<WalkthroughStep> steps;
  final VoidCallback onClose;

  const _SpotlightWalkthroughOverlay({
    required this.steps,
    required this.onClose,
  });

  @override
  State<_SpotlightWalkthroughOverlay> createState() =>
      _SpotlightWalkthroughOverlayState();
}

class _SpotlightWalkthroughOverlayState
    extends State<_SpotlightWalkthroughOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _morphController;
  late final Animation<double> _morphAnim;
  late final AnimationController _pulseController;

  int _index = 0;
  bool _goingForward = true;
  bool _busy = false;
  Rect? _fromRect;
  Rect? _toRect;
  double _fromRadius = 18;
  double _toRadius = 18;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _morphAnim = CurvedAnimation(
      parent: _morphController,
      curve: Curves.easeInOutCubic,
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1450),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _goToStep(0);
    });
  }

  @override
  void dispose() {
    _morphController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Rect? _currentAnimatedRect() {
    if (_toRect == null) return null;
    final from = _fromRect ?? _toRect!;
    return Rect.lerp(from, _toRect, _morphAnim.value);
  }

  double _currentAnimatedRadius() {
    return lerpDouble(_fromRadius, _toRadius, _morphAnim.value) ?? _toRadius;
  }

  Future<void> _goToStep(int index) async {
    if (_busy || index < 0 || index >= widget.steps.length) return;
    _busy = true;
    try {
      final step = widget.steps[index];
      final previousRect = _currentAnimatedRect();
      final previousRadius = _currentAnimatedRadius();

      setState(() {
        _goingForward = index >= _index;
        _index = index;
      });

      final targetCtx = step.targetKey.currentContext;
      if (targetCtx != null && Scrollable.maybeOf(targetCtx) != null) {
        await Scrollable.ensureVisible(
          targetCtx,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: 0.28,
        );
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted) return;

      final measured = _measureTarget(step);
      if (measured != null) {
        setState(() {
          _fromRect = previousRect ?? measured.inflate(24);
          _fromRadius = previousRect == null
              ? step.borderRadius + 8
              : previousRadius;
          _toRect = measured;
          _toRadius = step.borderRadius;
        });
        await _morphController.forward(from: 0);
      }
    } finally {
      _busy = false;
    }
  }

  Rect? _measureTarget(WalkthroughStep step) {
    final targetCtx = step.targetKey.currentContext;
    if (targetCtx == null) return null;
    final renderObj = targetCtx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;

    final topLeft = renderObj.localToGlobal(Offset.zero);
    final raw = topLeft & renderObj.size;
    final p = step.padding;
    final screen = MediaQuery.sizeOf(context);
    return Rect.fromLTRB(
      (raw.left - p.left).clamp(4.0, screen.width - 4.0),
      (raw.top - p.top).clamp(4.0, screen.height - 4.0),
      (raw.right + p.right).clamp(4.0, screen.width - 4.0),
      (raw.bottom + p.bottom).clamp(4.0, screen.height - 4.0),
    );
  }

  void _next() {
    if (_index + 1 >= widget.steps.length) {
      widget.onClose();
    } else {
      _goToStep(_index + 1);
    }
  }

  void _prev() {
    if (_index > 0) {
      _goToStep(_index - 1);
    }
  }

  void _handleTap(TapUpDetails details) {
    final rect = _currentAnimatedRect();
    if (rect != null && rect.contains(details.globalPosition)) {
      _next();
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;
    final safeTop = media.padding.top;
    final safeBottom = media.padding.bottom;
    final step = widget.steps[_index];

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onClose();
      },
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: Listenable.merge([_morphAnim, _pulseController]),
          builder: (context, _) {
            final rect = _currentAnimatedRect();
            final radius = _currentAnimatedRadius();

            final cardPlacement = _computePlacement(
              rect: rect,
              screen: screen,
              safeTop: safeTop,
              safeBottom: safeBottom,
            );

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: _handleTap,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _SpotlightPainter(
                        holeRect: rect,
                        holeRadius: radius,
                        pulse: _pulseController.value,
                      ),
                    ),
                  ),
                  Positioned(
                    left: cardPlacement.left,
                    right: cardPlacement.right,
                    top: cardPlacement.top,
                    bottom: cardPlacement.bottom,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 420),
                        child: _buildTooltipCard(
                          step: step,
                          arrowUp: cardPlacement.arrowUp,
                          arrowOffsetFraction: cardPlacement.arrowFraction,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  _CardPlacement _computePlacement({
    required Rect? rect,
    required Size screen,
    required double safeTop,
    required double safeBottom,
  }) {
    const horizontalMargin = 16.0;
    const gap = 14.0;
    if (rect == null) {
      return const _CardPlacement(
        left: horizontalMargin,
        right: horizontalMargin,
        top: null,
        bottom: 96,
        arrowUp: null,
        arrowFraction: 0.5,
      );
    }

    final spaceAbove = rect.top - safeTop;
    final spaceBelow = screen.height - safeBottom - rect.bottom;
    final placeBelow = spaceBelow >= 235 || spaceBelow >= spaceAbove;

    final cardWidth = math.min(screen.width - horizontalMargin * 2, 420.0);
    final cardLeftEdge = (screen.width - cardWidth) / 2;
    final rawFraction = (rect.center.dx - cardLeftEdge) / cardWidth;
    final arrowFraction = rawFraction.clamp(0.12, 0.88);

    if (placeBelow) {
      return _CardPlacement(
        left: horizontalMargin,
        right: horizontalMargin,
        top: (rect.bottom + gap).clamp(safeTop + 12, screen.height - 200),
        bottom: null,
        arrowUp: true,
        arrowFraction: arrowFraction,
      );
    } else {
      return _CardPlacement(
        left: horizontalMargin,
        right: horizontalMargin,
        top: null,
        bottom: (screen.height - rect.top + gap).clamp(
          safeBottom + 12,
          screen.height - 200,
        ),
        arrowUp: false,
        arrowFraction: arrowFraction,
      );
    }
  }

  Widget _buildTooltipCard({
    required WalkthroughStep step,
    required bool? arrowUp,
    required double arrowOffsetFraction,
  }) {
    final isLast = _index + 1 >= widget.steps.length;
    const ink = Color(0xFF111827);
    const muted = Color(0xFF4B5563);
    const blue = Color(0xFF1D4ED8);
    const border = Color(0xFFEEF0F3);

    final arrowAlign = Alignment((arrowOffsetFraction * 2) - 1, 0);

    final card = Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.18),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 240),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) {
              final beginOffset = Offset(_goingForward ? 0.05 : -0.05, 0);
              return FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: beginOffset,
                    end: Offset.zero,
                  ).animate(anim),
                  child: child,
                ),
              );
            },
            child: Column(
              key: ValueKey(_index),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(step.icon, size: 19, color: blue),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Step ${_index + 1} of ${widget.steps.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: widget.onClose,
                      style: TextButton.styleFrom(
                        foregroundColor: muted,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  step.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: ink,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  step.description,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: muted,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < widget.steps.length; i++) ...[
                    if (i > 0) const SizedBox(width: 5),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut,
                      width: i == _index ? 20 : 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _index ? blue : const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
                ],
              ),
              const Spacer(),
              if (_index > 0) ...[
                TextButton(
                  onPressed: _prev,
                  style: TextButton.styleFrom(
                    foregroundColor: muted,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Back',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              FilledButton(
                onPressed: _next,
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  isLast ? 'Done' : 'Next',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    if (arrowUp == null) return card;

    final arrow = Align(
      alignment: arrowAlign,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: CustomPaint(
          size: const Size(16, 8),
          painter: _ArrowPainter(pointingUp: arrowUp),
        ),
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: arrowUp ? [arrow, card] : [card, arrow],
    );
  }
}

class _CardPlacement {
  final double left;
  final double right;
  final double? top;
  final double? bottom;
  final bool? arrowUp;
  final double arrowFraction;

  const _CardPlacement({
    required this.left,
    required this.right,
    required this.top,
    required this.bottom,
    required this.arrowUp,
    required this.arrowFraction,
  });
}

class _ArrowPainter extends CustomPainter {
  final bool pointingUp;

  const _ArrowPainter({required this.pointingUp});

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (pointingUp) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) =>
      oldDelegate.pointingUp != pointingUp;
}

class _SpotlightPainter extends CustomPainter {
  final Rect? holeRect;
  final double holeRadius;
  final double pulse;

  const _SpotlightPainter({
    required this.holeRect,
    required this.holeRadius,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    const scrimColor = Color(0xB80F172A);

    if (holeRect == null) {
      canvas.drawPath(full, Paint()..color = scrimColor);
      return;
    }

    final holeRRect = RRect.fromRectAndRadius(
      holeRect!,
      Radius.circular(holeRadius),
    );
    final hole = Path()..addRRect(holeRRect);
    final overlay = Path.combine(PathOperation.difference, full, hole);
    canvas.drawPath(overlay, Paint()..color = scrimColor);

    // Pulsing outer ring
    final pulseExpand = pulse * 12.0;
    final pulseAlpha = (1.0 - pulse) * 0.72;
    final pulseRRect = RRect.fromRectAndRadius(
      holeRect!.inflate(pulseExpand),
      Radius.circular(holeRadius + pulseExpand),
    );
    canvas.drawRRect(
      pulseRRect,
      Paint()
        ..color = const Color(0xFF60A5FA).withValues(alpha: pulseAlpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Crisp highlight border
    canvas.drawRRect(
      holeRRect,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.holeRect != holeRect ||
      oldDelegate.holeRadius != holeRadius ||
      oldDelegate.pulse != pulse;
}
