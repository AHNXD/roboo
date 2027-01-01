import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../models/assistant_reply_model.dart';
import 'assistant_repo.dart';

class AssistantRepoImpl implements AssistantRepo {
  final ApiServices _apiServices;

  AssistantRepoImpl(this._apiServices);

  /// Writing a reply takes longer than reading a list, and giving up early
  /// costs the student a question: the server has already counted it.
  static const Duration _replyTimeout = Duration(seconds: 90);

  @override
  Future<Either<Failure, AssistantReplyModel>> ask(String question) async {
    try {
      final response = await _apiServices.post(
        endPoint: Urls.assistantChat,
        data: {'message': question},
        receiveTimeout: _replyTimeout,
      );
      final body = response.data;

      if (body is Map<String, dynamic> && body['success'] == true) {
        final data = body['data'];
        final reply = data is Map<String, dynamic>
            ? AssistantReplyModel.fromJson(data)
            : null;
        return reply == null
            ? left(ServerFailure(ErrorHandler.defaultMessage()))
            : right(reply);
      }

      return left(
        ServerFailure(
          body is Map<String, dynamic>
              ? body['message']?.toString() ?? ErrorHandler.defaultMessage()
              : ErrorHandler.defaultMessage(),
        ),
      );
    } catch (error) {
      return left(ErrorHandler.handle(error, keepRateLimitText: true));
    }
  }
}
