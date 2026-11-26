import 'dart:async';

import 'package:flutter/material.dart';

/// A countdown that only rebuilds its own [Text] via [ValueNotifier] every second.
///
/// Keeping the ticker local prevents an entire catalog page from rebuilding
/// once per second, which is the usual source of jank in countdown-based UI.
class CountdownText extends StatefulWidget {
  const CountdownText({
    super.key,
    required this.targetUtc,
    required this.nowProvider,
    this.style,
    this.prefix = '',
    this.completedText = 'Berakhir',
    this.showHoursWhenZero = true,
    this.onCompleted,
  });

  final DateTime targetUtc;
  final DateTime Function() nowProvider;
  final TextStyle? style;
  final String prefix;
  final String completedText;
  final bool showHoursWhenZero;
  final VoidCallback? onCompleted;

  @override
  State<CountdownText> createState() => _CountdownTextState();
}

class _CountdownTextState extends State<CountdownText> {
  Timer? _timer;
  late final ValueNotifier<String> _labelNotifier;
  bool _completedFired = false;

  @override
  void initState() {
    super.initState();
    _labelNotifier = ValueNotifier<String>(_buildLabel());
    _completedFired = _remainingSeconds() <= 0;
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final next = _buildLabel();
      if (next != _labelNotifier.value && mounted) {
        _labelNotifier.value = next;
      }
      if (_remainingSeconds() <= 0) {
        _timer?.cancel();
        if (!_completedFired) {
          _completedFired = true;
          widget.onCompleted?.call();
        }
      }
    });
  }

  int _remainingSeconds() {
    return widget.targetUtc.difference(widget.nowProvider()).inSeconds;
  }

  String _buildLabel() {
    final diff = widget.targetUtc.difference(widget.nowProvider());
    if (diff.inSeconds <= 0) return widget.completedText;

    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final minutes = diff.inMinutes % 60;
    final seconds = diff.inSeconds % 60;

    final buffer = StringBuffer(widget.prefix);
    if (days > 0) {
      buffer.write('${days}h ');
    }
    if (widget.showHoursWhenZero || hours > 0 || days > 0) {
      buffer.write('${hours.toString().padLeft(2, '0')}:');
    }
    buffer
      ..write(minutes.toString().padLeft(2, '0'))
      ..write(':')
      ..write(seconds.toString().padLeft(2, '0'));
    return buffer.toString();
  }

  @override
  void didUpdateWidget(covariant CountdownText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetUtc != widget.targetUtc) {
      _labelNotifier.value = _buildLabel();
      _completedFired = false;
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _labelNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: _labelNotifier,
      builder: (_, label, _) => Text(
        label,
        style: widget.style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
