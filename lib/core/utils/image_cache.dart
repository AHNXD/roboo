import 'dart:io' show Platform;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/file.dart' show Directory, File;
import 'package:file/local.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:path_provider/path_provider.dart';

/// Query parameters that only say who may open a link and until when. They
/// change with every API answer; the picture behind them does not.
const _signatureParameters = {'token', 'expires', 'signature'};

/// Pictures kept on the phone, about 60 MB at the sizes the dashboard is asked
/// for. The library's own limit is 200, which a visit to the store and the news
/// fills.
const _maxPictures = 400;

/// Call once, before the first picture is shown.
///
/// A picture unused for 30 days is deleted. One older than the server's
/// `Cache-Control` (a week when it sends none) is shown from the phone and
/// checked with the server behind it.
void setUpImageCache() {
  CachedNetworkImageProvider.defaultCacheManager = CacheManager(
    Config(
      DefaultCacheManager.key,
      maxNrOfCacheObjects: _maxPictures,
      fileSystem: Platform.isAndroid
          ? KeptPictures()
          : IOFileSystem(DefaultCacheManager.key),
    ),
  );
}

/// Keeps pictures with the app's own files instead of its cache folder.
///
/// Android empties cache folders whenever storage runs low. On a nearly full
/// phone that was after every visit, so all pictures were downloaded again each
/// time. Not used on iOS, where the app's own files go to iCloud.
class KeptPictures implements FileSystem {
  Future<Directory>? _folder;

  Future<Directory> _open() async {
    final files = await getApplicationSupportDirectory();
    return const LocalFileSystem()
        .directory('${files.path}/pictures')
        .create(recursive: true);
  }

  @override
  Future<File> createFile(String name) async =>
      (await (_folder ??= _open())).childFile(name);
}

/// The name [url]'s picture is stored under: the link without its signature.
///
/// Video thumbnails come with a new `token` and `expires` each time. Stored
/// under the full link they were downloaded again on every visit, and each copy
/// pushed another picture out.
String imageCacheKey(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasQuery) return url;

  final kept = {
    for (final entry in uri.queryParametersAll.entries)
      if (!_signatureParameters.contains(entry.key)) entry.key: entry.value,
  };
  final bare = url.substring(0, url.indexOf('?'));
  return kept.isEmpty ? bare : '$bare?${Uri(queryParameters: kept).query}';
}
