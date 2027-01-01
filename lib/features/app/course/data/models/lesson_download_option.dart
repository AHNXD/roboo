import 'package:equatable/equatable.dart';

/// One entry of a lesson's `download_options`.
class LessonDownloadOption extends Equatable {
  /// As the server names it, e.g. `720p`. Sent back when asking for the link.
  final String quality;

  /// Null when the server does not know it.
  final int? sizeBytes;

  const LessonDownloadOption({required this.quality, this.sizeBytes});

  int get height => int.tryParse(quality.replaceAll(RegExp(r'\D'), '')) ?? 0;

  /// Anything but a list of named qualities means "cannot be saved".
  static List<LessonDownloadOption> listFrom(dynamic value) {
    if (value is! List) return const [];
    final options = [
      for (final item in value)
        if (item is Map &&
            item['quality']?.toString().trim().isNotEmpty == true)
          LessonDownloadOption(
            quality: item['quality'].toString().trim(),
            sizeBytes: int.tryParse(item['size_bytes']?.toString() ?? ''),
          ),
    ];
    return options..sort((a, b) => a.height.compareTo(b.height));
  }

  @override
  List<Object?> get props => [quality, sizeBytes];
}
