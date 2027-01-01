import 'dart:async';

import 'package:dio/dio.dart';

/// One quality listed in an HLS master playlist.
class HlsVariant {
  /// The quality's own playlist. The backend signs each one separately.
  final Uri uri;

  /// e.g. 720 for a 1280x720 stream.
  final int height;
  final int bandwidth;

  const HlsVariant({
    required this.uri,
    required this.height,
    this.bandwidth = 0,
  });
}

/// Whether [url] is an HLS playlist. News, quiz and homework media can be a
/// plain MP4, which has no qualities to read and must not be fetched to look.
bool isHlsUrl(String url) =>
    Uri.tryParse(url)?.path.toLowerCase().endsWith('.m3u8') ?? false;

/// Fetches [masterUrl] and lists its qualities, lowest first. Empty on any
/// problem: choosing a quality is a convenience and must never stop playback.
Future<List<HlsVariant>> readHlsQualities(
  String masterUrl, {
  Duration limit = const Duration(seconds: 20),
  Dio? dio,
}) async {
  final client = dio ?? Dio();
  try {
    final response = await client
        .get<String>(
          masterUrl,
          options: Options(responseType: ResponseType.plain),
        )
        .timeout(limit);
    return qualityOptions(
      parseHlsMaster(response.data ?? '', Uri.parse(masterUrl)),
    );
  } catch (_) {
    return const [];
  } finally {
    // Also drops a request that ran past [limit].
    client.close(force: true);
  }
}

/// Skips variants without a `RESOLUTION`, and those whose sound is in a
/// separate `AUDIO` group: opened on their own they would play silent.
List<HlsVariant> parseHlsMaster(String body, Uri masterUri) {
  final variants = <HlsVariant>[];
  Map<String, String>? pending;

  for (final raw in body.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) continue;

    const tag = '#EXT-X-STREAM-INF:';
    if (line.startsWith(tag)) {
      pending = _attributes(line.substring(tag.length));
      continue;
    }
    if (line.startsWith('#')) continue;

    final attributes = pending;
    pending = null;
    if (attributes == null || attributes.containsKey('AUDIO')) continue;

    final height = int.tryParse(
      attributes['RESOLUTION']?.split('x').elementAtOrNull(1) ?? '',
    );
    if (height == null || height <= 0) continue;

    final Uri uri;
    try {
      uri = masterUri.resolve(line);
    } on FormatException {
      continue;
    }

    variants.add(
      HlsVariant(
        uri: uri,
        height: height,
        bandwidth: int.tryParse(attributes['BANDWIDTH'] ?? '') ?? 0,
      ),
    );
  }
  return variants;
}

/// `KEY=value,KEY="quoted, with commas"`.
Map<String, String> _attributes(String text) => {
  for (final match in RegExp(r'([A-Z0-9-]+)=("[^"]*"|[^,]*)').allMatches(text))
    match.group(1)!: match.group(2)!.replaceAll('"', '').trim(),
};

/// One entry per height (the best bandwidth wins), lowest first.
List<HlsVariant> qualityOptions(List<HlsVariant> variants) {
  final byHeight = <int, HlsVariant>{};
  for (final variant in variants) {
    final current = byHeight[variant.height];
    if (current == null || variant.bandwidth > current.bandwidth) {
      byHeight[variant.height] = variant;
    }
  }
  return byHeight.values.toList()..sort((a, b) => a.height.compareTo(b.height));
}

/// The highest quality at or under [wantedHeight], else the lowest there is.
HlsVariant? pickQuality(List<HlsVariant> options, int wantedHeight) {
  if (options.isEmpty) return null;
  return options.lastWhere(
    (variant) => variant.height <= wantedHeight,
    orElse: () => options.first,
  );
}

/// `1x`, `1.5x`.
String speedLabel(double speed) =>
    '${speed == speed.roundToDouble() ? speed.toStringAsFixed(0) : speed}x';
