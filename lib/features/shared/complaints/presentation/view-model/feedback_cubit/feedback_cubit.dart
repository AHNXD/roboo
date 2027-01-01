import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/feedback_request_model.dart';
import '../../../data/models/feedback_response_model.dart';
import '../../../data/repos/feedback_repo.dart';
import '../../../../../../core/utils/safe_emit.dart';

part 'feedback_state.dart';

class FeedbackCubit extends Cubit<FeedbackState> with SafeEmit<FeedbackState> {
  final FeedbackRepo _feedbackRepo;

  FeedbackCubit(this._feedbackRepo) : super(FeedbackInitial());

  Future<void> submitFeedback({
    required int rating,
    required String note,
    String category = 'general',
  }) async {
    emit(FeedbackSubmitting());
    final result = await _feedbackRepo.submitFeedback(
      FeedbackRequestModel(rating: rating, note: note, category: category),
    );
    result.fold(
      (failure) => emit(FeedbackError(errorMsg: failure.message)),
      (response) => emit(FeedbackSubmitSuccess(response: response)),
    );
  }
}
