import 'package:dartz/dartz.dart';

import '../../../../../core/errors/failuer.dart';
import '../models/topic_model.dart';

abstract class TopicsRepo {
  /// Served from memory for a few minutes, because home, courses, my-courses and
  /// quizzes all need the same short list. [refresh] always asks the server.
  Future<Either<Failure, List<TopicModel>>> getTopics({bool refresh = false});
}
