import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Drag a message sideways (towards the end of the line) to reply to it. A reply icon shows as
/// the row moves; letting go past [threshold] replies, with a light haptic tick.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({
    super.key,
    required this.child,
    required this.onReply,
    this.threshold = 64,
  });

  final Widget child;
  final VoidCallback? onReply;
  final double threshold;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply>
    with SingleTickerProviderStateMixin {
  late final AnimationController _back = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  )..addListener(() => setState(() => _dx = _from * (1 - _back.value)));
  double _dx = 0;
  double _from = 0;
  bool _armed = false;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d, TextDirection dir) {
    final delta = dir == TextDirection.rtl ? -d.delta.dx : d.delta.dx;
    setState(() => _dx = (_dx + delta).clamp(0, widget.threshold * 1.5));
    final armed = _dx >= widget.threshold;
    if (armed && !_armed) HapticFeedback.lightImpact();
    _armed = armed;
  }

  void _end() {
    if (_armed) widget.onReply?.call();
    _armed = false;
    _from = _dx;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.onReply == null) return widget.child;
    final dir = Directionality.of(context);
    final progress = (_dx / widget.threshold).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: (d) => _update(d, dir),
      onHorizontalDragEnd: (_) => _end(),
      onHorizontalDragCancel: _end,
      child: Stack(
        alignment: AlignmentDirectional.centerStart,
        children: [
          PositionedDirectional(
            start: 12,
            child: Opacity(
              opacity: progress,
              child: Transform.scale(
                scale: 0.6 + 0.4 * progress,
                child: Icon(
                  Icons.reply,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(dir == TextDirection.rtl ? -_dx : _dx, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}
