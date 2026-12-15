import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../../core/utils/safe_emit.dart';
import '../../../data/repos/topics_repo.dart';

/// The dashboard's colour for each topic, keyed by slug.
///
/// A plain map rather than loading/error states: the home screen's topic cards
/// are always on screen and fall back to their own colour for a missing slug,
/// so a slow or failed request has nothing else to show.
class TopicColorsCubit extends Cubit<Map<String, Color>>
    with SafeEmit<Map<String, Color>> {
  final TopicsRepo _topicsRepo;

  TopicColorsCubit(this._topicsRepo) : super(const {});

  Future<void> load({bool refresh = false}) async {
    final result = await _topicsRepo.getTopics(refresh: refresh);

    result.fold(
      (_) {},
      (topics) => safeEmit({
        for (final topic in topics)
          if ((topic.slug, topic.displayColor) case (final slug?, final color?))
            slug: color,
      }),
    );
  }
}
