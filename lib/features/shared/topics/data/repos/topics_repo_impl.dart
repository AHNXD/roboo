import 'package:dartz/dartz.dart';

import '../../../../../core/Api_services/api_services.dart';
import '../../../../../core/Api_services/urls.dart';
import '../../../../../core/errors/error_handler.dart';
import '../../../../../core/errors/failuer.dart';
import '../models/topic_model.dart';
import 'topics_repo.dart';

class TopicsRepoImpl implements TopicsRepo {
  final ApiServices _apiServices;

  final Duration _cacheFor;

  TopicsRepoImpl(
    this._apiServices, {
    Duration cacheFor = const Duration(minutes: 10),
  }) : _cacheFor = cacheFor;

  List<TopicModel>? _cached;
  final Stopwatch _age = Stopwatch();
  Future<Either<Failure, List<TopicModel>>>? _inFlight;

  @override
  Future<Either<Failure, List<TopicModel>>> getTopics({bool refresh = false}) {
    final cached = _cached;
    if (!refresh && cached != null && _age.elapsed < _cacheFor) {
      return Future.value(right(cached));
    }

    return _inFlight ??= _load();
  }

  Future<Either<Failure, List<TopicModel>>> _load() async {
    final result = await _fetch();
    _inFlight = null;

    // Failures are not kept, so the next caller tries again.
    result.fold((_) {}, (topics) {
      _cached = topics;
      _age
        ..reset()
        ..start();
    });
    return result;
  }

  Future<Either<Failure, List<TopicModel>>> _fetch() async {
    try {
      final resp = await _apiServices.get(endPoint: Urls.topics);
      final responseData = resp.data;

      if (resp.statusCode == 200 &&
          responseData is Map<String, dynamic> &&
          responseData['success'] == true) {
        final data = responseData['data'];

        if (data is List) {
          final topics = data
              .whereType<Map<String, dynamic>>()
              .map(TopicModel.fromJson)
              .toList();
          return right(topics);
        }

        return left(ServerFailure(ErrorHandler.defaultMessage()));
      }

      return left(_serverFailure(responseData));
    } catch (e) {
      return left(ErrorHandler.handle(e));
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
