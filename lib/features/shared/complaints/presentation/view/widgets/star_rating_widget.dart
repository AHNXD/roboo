import 'package:flutter/material.dart';
import 'package:roboo/core/utils/app_localizations.dart';

/// Five raised stars on a gentle arc, with a word describing the choice.
/// Tap a star, or slide a finger across them. A null [onChanged] disables it.
class StarRating extends StatelessWidget {
  final int rating;
  final ValueChanged<int>? onChanged;

  const StarRating({super.key, required this.rating, required this.onChanged});

  static const int _count = 5;
  static const double _maxWidth = 310;
  static const double _height = 84;

  /// How far each star drops below the middle one.
  static const List<double> _arc = [18, 5, 0, 5, 18];

  void _select(double dx, double width, TextDirection direction) {
    final fromStart = direction == TextDirection.rtl ? width - dx : dx;
    final value = (fromStart / width * _count).floor().clamp(0, _count - 1) + 1;
    if (value != rating) onChanged?.call(value);
  }

  String _label(BuildContext context, int value) =>
      'rating_${value.clamp(1, _count)}'.tr(context);

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);

    return Semantics(
      slider: true,
      enabled: enabled,
      value: '$rating/$_count, ${_label(context, rating)}',
      increasedValue: _label(context, rating + 1),
      decreasedValue: _label(context, rating - 1),
      onIncrease: enabled && rating < _count
          ? () => onChanged!(rating + 1)
          : null,
      onDecrease: enabled && rating > 1 ? () => onChanged!(rating - 1) : null,
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth;
                  final direction = Directionality.of(context);

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: enabled
                        ? (d) => _select(d.localPosition.dx, width, direction)
                        : null,
                    onHorizontalDragUpdate: enabled
                        ? (d) => _select(d.localPosition.dx, width, direction)
                        : null,
                    child: SizedBox(
                      width: width,
                      height: _height,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (var i = 0; i < _count; i++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(top: _arc[i]),
                                child: AnimatedScale(
                                  key: ValueKey('star_${i + 1}'),
                                  scale: i < rating ? 1 : 0.78,
                                  duration: duration,
                                  curve: Curves.easeOutBack,
                                  child: _RaisedStar(
                                    filled: i < rating,
                                    size: (width / _count).clamp(0, 58),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: duration,
              child: Text(
                _label(context, rating),
                key: ValueKey(rating),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFB98700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A star with a darker copy just below it, the same raised look as the app's
/// 3D cards and buttons.
class _RaisedStar extends StatelessWidget {
  final bool filled;
  final double size;

  const _RaisedStar({required this.filled, required this.size});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Transform.translate(
          offset: const Offset(0, 4),
          child: Icon(
            Icons.star_rounded,
            size: size,
            color: filled ? const Color(0xFFE0A100) : const Color(0xFFCFD6D7),
          ),
        ),
        Icon(
          Icons.star_rounded,
          size: size,
          color: filled ? const Color(0xFFFFCA28) : const Color(0xFFE9EDEE),
        ),
      ],
    );
  }
}
