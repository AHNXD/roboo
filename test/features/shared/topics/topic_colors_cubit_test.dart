import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/hex_color.dart';
import 'package:roboo/features/shared/topics/data/models/topic_model.dart';
import 'package:roboo/features/shared/topics/data/repos/topics_repo.dart';
import 'package:roboo/features/shared/topics/presentation/view-model/topic_colors_cubit/topic_colors_cubit.dart';

class _FakeTopicsRepo implements TopicsRepo {
  _FakeTopicsRepo(this.result);

  Either<Failure, List<TopicModel>> result;

  @override
  Future<Either<Failure, List<TopicModel>>> getTopics({
    bool refresh = false,
  }) async => result;
}

void main() {
  test('maps each slug to its dashboard colour, skipping unset ones', () async {
    final cubit = TopicColorsCubit(
      _FakeTopicsRepo(
        right(const [
          TopicModel(slug: 'robotics', color: '#112233'),
          TopicModel(slug: 'electronics'),
          TopicModel(slug: 'mathematics', color: 'nonsense'),
        ]),
      ),
    );
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state, {'robotics': const Color(0xFF112233)});
  });

  test('a failed refresh keeps the colours already loaded', () async {
    final repo = _FakeTopicsRepo(
      right(const [TopicModel(slug: 'robotics', color: '#112233')]),
    );
    final cubit = TopicColorsCubit(repo);
    addTearDown(cubit.close);
    await cubit.load();

    repo.result = left(ServerFailure('serverError'));
    await cubit.load();

    expect(cubit.state, {'robotics': const Color(0xFF112233)});
  });

  test('shadowShade reproduces the hand-picked category shadows', () {
    void expectClose(Color actual, Color expected) {
      expect(actual.r, closeTo(expected.r, 3 / 255));
      expect(actual.g, closeTo(expected.g, 3 / 255));
      expect(actual.b, closeTo(expected.b, 3 / 255));
    }

    expectClose(
      shadowShade(AppColors.aiCategoryColor),
      AppColors.aiCategoryShadowColor,
    );
    expectClose(
      shadowShade(AppColors.programmingCategoryColor),
      AppColors.programmingCategoryShadowColor,
    );
    expectClose(
      shadowShade(AppColors.roboticCategoryColor),
      AppColors.roboticCategoryShadowColor,
    );
  });
}
