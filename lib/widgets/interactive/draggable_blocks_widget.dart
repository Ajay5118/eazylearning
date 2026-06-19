import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/utils/json_coerce.dart';

/// Drag number blocks into the basket to combine them. The running total
/// animates as blocks are added (addition) or removed.
///
/// JSON params: `{ "blocks": [1,2,3,4,5], "operation": "add" }`
class DraggableBlocksWidget extends StatefulWidget {
  const DraggableBlocksWidget({
    super.key,
    required this.blocks,
    this.operation = 'add',
    this.onInteracted,
    this.onUnitTick,
  });

  final List<int> blocks;
  final String operation; // add | subtract
  final VoidCallback? onInteracted;
  final VoidCallback? onUnitTick;

  factory DraggableBlocksWidget.fromParams(
    Map<String, dynamic> params, {
    VoidCallback? onInteracted,
    VoidCallback? onUnitTick,
  }) {
    final blocks =
        (params['blocks'] as List?)?.map((e) => (e as num).toInt()).toList() ??
            const [1, 2, 3, 4, 5];
    return DraggableBlocksWidget(
      blocks: blocks,
      operation: jsonStringOr(params['operation'], 'add'),
      onInteracted: onInteracted,
      onUnitTick: onUnitTick,
    );
  }

  @override
  State<DraggableBlocksWidget> createState() => _DraggableBlocksWidgetState();
}

class _DraggableBlocksWidgetState extends State<DraggableBlocksWidget> {
  final List<int> _basket = [];
  bool _interacted = false;

  int get _total => widget.operation == 'subtract'
      ? _basket.fold(_basket.isEmpty ? 0 : _basket.first * 2,
          (a, b) => a - b)
      : _basket.fold(0, (a, b) => a + b);

  void _accept(int value) {
    setState(() => _basket.add(value));
    widget.onUnitTick?.call();
    if (!_interacted) {
      _interacted = true;
      widget.onInteracted?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Basket / drop target with running total.
        DragTarget<int>(
          onAcceptWithDetails: (d) => _accept(d.data),
          builder: (context, candidate, rejected) {
            final hovering = candidate.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 240,
              height: 120,
              decoration: BoxDecoration(
                color: hovering
                    ? AppTheme.accent.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: hovering
                      ? AppTheme.accent
                      : Colors.white.withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Total',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6))),
                  Text('$_total',
                      style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.accent)),
                  Text(_basket.isEmpty ? 'Drag blocks here' : _basket.join(' + '),
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.5),
                          fontSize: 12)),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 20),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final b in widget.blocks)
              Draggable<int>(
                data: b,
                feedback: _Block(value: b, dragging: true),
                childWhenDragging: Opacity(
                  opacity: 0.3,
                  child: _Block(value: b),
                ),
                child: _Block(value: b),
              ),
          ],
        ),
        if (_basket.isNotEmpty)
          TextButton.icon(
            onPressed: () => setState(_basket.clear),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Reset'),
          ),
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.value, this.dragging = false});
  final int value;
  final bool dragging;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF8E7CFF), AppTheme.accent],
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: dragging
              ? [const BoxShadow(color: Colors.black54, blurRadius: 12)]
              : null,
        ),
        alignment: Alignment.center,
        child: Text('$value',
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
      ),
    );
  }
}
