import 'package:dio/dio.dart';
import 'dart:io';
import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../../../../../core/models/pagination_model.dart';
import '../models/homework_model.dart';
import 'homework_repo.dart';

class HomeworkRepoImpl implements HomeworkRepo {
  final ApiServices _apiServices;

  HomeworkRepoImpl(this._apiServices);

  @override
  Future<Either<Failure, PagedResult<HomeworkModel>>> getHomework({
    int page = 1,
  }) async {
    try {
      final response = await _apiServices.get(
        endPoint: pagedEndpoint(Urls.homework, page),
      );
      final responseData = response.data;

      if (response.statusCode == 200 &&
          responseData is Map<String, dynamic> &&
          responseData['success'] == true) {
        final data = responseData['data'];
        final homeworkData = data is Map<String, dynamic>
            ? data['homework']
            : null;

        // An unenrolled student gets an empty list, not an error.
        if (homeworkData is List) {
          final homework = homeworkData
              .whereType<Map<String, dynamic>>()
              .map(HomeworkModel.fromJson)
              .toList();
          return right(
            PagedResult(
              items: homework,
              pagination: PaginationModel.fromJson(
                data is Map<String, dynamic> &&
                        data['pagination'] is Map<String, dynamic>
                    ? data['pagination'] as Map<String, dynamic>
                    : null,
              ),
            ),
          );
        }

        return left(ServerFailure(ErrorHandler.defaultMessage()));
      }

      return left(_serverFailure(responseData));
    } catch (error) {
      return left(ErrorHandler.handle(error));
    }
  }

  @override
  Future<Either<Failure, HomeworkModel>> getHomeworkDetails({
    required int homeworkId,
  }) async {
    try {
      final response = await _apiServices.get(
        endPoint: Urls.homeworkDetails(homeworkId),
      );
      final responseData = response.data;

      if (response.statusCode == 200 &&
          responseData is Map<String, dynamic> &&
          responseData['success'] == true) {
        final data = responseData['data'];

        if (data is Map<String, dynamic>) {
          return right(HomeworkModel.fromJson(data));
        }

        return left(ServerFailure(ErrorHandler.defaultMessage()));
      }

      return left(_serverFailure(responseData));
    } catch (error) {
      return left(ErrorHandler.handle(error));
    }
  }

  @override
  Future<Either<Failure, Unit>> submitMcqHomework({
    required int homeworkId,
    required Map<int, int> answers,
  }) {
    // The collection documents both a list and a map; the list form is the one
    // with a request example, so that is what the app sends.
    return _submit(homeworkId, {
      'answers': answers.entries
          .map((entry) => {'question_id': entry.key, 'option_id': entry.value})
          .toList(),
    });
  }

  /// The most files one hand-in may carry.
  static const int maxFiles = 6;

  /// Message of a 422 that refused an uploaded file's type.
  static const String fileRefusedKey = 'homework_file_refused';

  @override
  Future<Either<Failure, Unit>> submitHomework({
    required int homeworkId,
    String? content,
    List<String> filePaths = const [],
    List<HomeworkAnswerInput> answers = const [],
  }) async {
    try {
      // Multipart either way: files may ride along, and the backend reads the
      // written answers from the same form.
      final formData = FormData();
      final text = content?.trim() ?? '';
      if (text.isNotEmpty) formData.fields.add(MapEntry('content', text));

      for (final path in filePaths.where((p) => p.isNotEmpty).take(maxFiles)) {
        formData.files.add(MapEntry('files[]', await _file(path)));
      }

      for (var i = 0; i < answers.length; i++) {
        final answer = answers[i];
        final prefix = 'answers[$i]';
        formData.fields.add(
          MapEntry('$prefix[question_id]', '${answer.questionId}'),
        );
        if (answer.optionId != null) {
          formData.fields.add(
            MapEntry('$prefix[option_id]', '${answer.optionId}'),
          );
        }
        final answerText = answer.text?.trim() ?? '';
        if (answerText.isNotEmpty) {
          formData.fields.add(MapEntry('$prefix[text]', answerText));
        }
        final path = answer.filePath;
        if (path != null && path.isNotEmpty) {
          formData.files.add(MapEntry('$prefix[file]', await _file(path)));
        }
      }

      final response = await _apiServices.postFormData(
        endPoint: Urls.homeworkSubmit(homeworkId),
        data: formData,
      );
      final responseData = response.data;

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          responseData is Map<String, dynamic> &&
          responseData['success'] == true) {
        return right(unit);
      }

      return left(_serverFailure(responseData));
    } catch (error) {
      return left(_submitFailure(error));
    }
  }

  static Future<MultipartFile> _file(String path) => MultipartFile.fromFile(
    path,
    filename: path.split(Platform.pathSeparator).last,
  );

  /// A 422 under `files…`, `file` or `answers.N.file` saying the type is not
  /// allowed refused a file (a web page, a script, the wrong kind). The server
  /// words it in English or Arabic, so the app shows its own sentence. Other
  /// file errors ("a video upload is required") keep the server's text.
  static Failure _submitFailure(Object error) {
    if (error is DioException && error.response?.statusCode == 422) {
      final data = error.response?.data;
      final inner = data is Map ? data['data'] : null;
      final errors = inner is Map ? inner['errors'] : null;
      if (errors is Map) {
        final refused = errors.entries.any(
          (entry) =>
              _isFileField(entry.key.toString()) &&
              _saysTypeRefused(entry.value),
        );
        if (refused) return const ValidationFailure(fileRefusedKey);
      }
    }
    return ErrorHandler.handle(error);
  }

  static bool _saysTypeRefused(dynamic messages) {
    final list = messages is List ? messages : [messages];
    return list.any((message) {
      final text = message.toString().toLowerCase();
      return text.contains('not allowed') ||
          text.contains('غير مسموح') ||
          text.contains('must be a file of type');
    });
  }

  static bool _isFileField(String key) =>
      key == 'file' ||
      key.startsWith('files') ||
      RegExp(r'^answers\.\d+\.file$').hasMatch(key);

  Future<Either<Failure, Unit>> _submit(
    int homeworkId,
    Map<String, dynamic> body,
  ) async {
    try {
      final response = await _apiServices.post(
        endPoint: Urls.homeworkSubmit(homeworkId),
        data: body,
      );
      final responseData = response.data;

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          responseData is Map<String, dynamic> &&
          responseData['success'] == true) {
        return right(unit);
      }

      return left(_serverFailure(responseData));
    } catch (error) {
      return left(ErrorHandler.handle(error));
    }
  }

  ServerFailure _serverFailure(dynamic responseData) {
    return ServerFailure(
      responseData is Map<String, dynamic>
          ? responseData['message']?.toString() ?? ErrorHandler.defaultMessage()
          : ErrorHandler.defaultMessage(),
    );
  }
}
