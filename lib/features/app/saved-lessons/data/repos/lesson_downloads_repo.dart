import 'package:dartz/dartz.dart';

import '../../../../../core/errors/failuer.dart';
import '../models/lesson_download_link_model.dart';

abstract class LessonDownloadsRepo {
  /// A fresh link to the lesson's MP4. Also the way to renew the time a saved
  /// copy may be played.
  Future<Either<Failure, LessonDownloadLinkModel>> getLink({
    required int lessonId,
    required String quality,
  });
}
