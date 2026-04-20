import 'package:flutter/material.dart';

import '../../features/deck/danmaku_provider.dart';

/// Floating danmaku text overlay. Items scroll right-to-left.
class DanmakuOverlay extends StatelessWidget {
  final List<DanmakuItem> items;

  const DanmakuOverlay({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: items.asMap().entries.map((entry) {
          final index = entry.key;
          final item = entry.value;
          final lane = index % 5; // 5 lanes

          return _DanmakuText(
            key: ValueKey(item.id),
            text: item.text,
            lane: lane,
            createdAt: item.createdAt,
          );
        }).toList(),
      ),
    );
  }
}

class _DanmakuText extends StatefulWidget {
  final String text;
  final int lane;
  final DateTime createdAt;

  const _DanmakuText({
    super.key,
    required this.text,
    required this.lane,
    required this.createdAt,
  });

  @override
  State<_DanmakuText> createState() => _DanmakuTextState();
}

class _DanmakuTextState extends State<_DanmakuText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  static const _duration = Duration(seconds: 8);

  @override
  void initState() {
    super.initState();
    final elapsed = DateTime.now().difference(widget.createdAt);
    final remaining = _duration - elapsed;

    if (remaining.isNegative) {
      _controller = AnimationController(vsync: this, duration: Duration.zero);
      return;
    }

    final initialProgress = elapsed.inMilliseconds / _duration.inMilliseconds;
    _controller = AnimationController(
      vsync: this,
      duration: remaining,
      value: initialProgress.clamp(0.0, 1.0),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final laneHeight = 32.0 + (widget.lane * 36.0);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final x = screenWidth - (screenWidth + 300) * _controller.value;
        return Positioned(
          left: x,
          top: laneHeight,
          child: child!,
        );
      },
      child: Text(
        widget.text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          shadows: [
            Shadow(color: Colors.black54, blurRadius: 4, offset: Offset(1, 1)),
          ],
        ),
      ),
    );
  }
}
