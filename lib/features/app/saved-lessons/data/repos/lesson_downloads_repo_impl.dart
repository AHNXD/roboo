import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../models/lesson_download_link_model.dart';
import 'lesson_downloads_repo.dart';

class LessonDownloadsRepoImpl implements LessonDownloadsRepo {
  final ApiServices _apiServices;

  LessonDownloadsRepoImpl(this._apiServices);

  @override
  Future<Either<Failure, LessonDownloadLinkModel>> getLink({
    required int lessonId,
    required String quality,
  }) async {
    try {
      final response = await _apiServices.get(
        endPoint: Uri(
          path: Urls.lessonDownload(lessonId),
          queryParameters: {'quality': quality},
        ).toString(),
      );
      final body = response.data;

      if (body is Map<String, dynamic> && body['success'] == true) {
        final data = body['data'];
        final link = data is Map<String, dynamic>
            ? LessonDownloadLinkModel.fromJson(data)
            : null;
        return link == null
            ? left(ServerFailure(ErrorHandler.defaultMessage()))
            : right(link);
      }

      return left(
        ServerFailure(
          body is Map<String, dynamic>
              ? body['message']?.toString() ?? ErrorHandler.defaultMessage()
              : ErrorHandler.defaultMessage(),
        ),
      );
    } catch (error) {
      return left(ErrorHandler.handle(error));
    }
  }
}
