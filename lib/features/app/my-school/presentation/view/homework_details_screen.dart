import 'package:flutter/material.dart';
import 'package:roboo/features/app/my-school/data/models/homework_submission_model.dart';
import 'package:roboo/core/widgets/media_preview_widget.dart';
import 'package:roboo/features/app/my-school/data/models/homework_question_model.dart';
import 'package:roboo/core/utils/external_links.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/core/widgets/skewed_icon_widget.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';
import 'package:roboo/features/app/my-school/data/models/homework_model.dart';
import 'package:roboo/features/app/my-school/presentation/view-model/homework_details_cubit/homework_details_cubit.dart';
import 'package:roboo/features/app/quizes/presentation/view/widgets/quize_option_item_widget.dart';
import 'package:roboo/features/app/my-school/presentation/view/widgets/homework_status.dart';

class HomeworkDetailsArgs {
  final int homeworkId;

  const HomeworkDetailsArgs({required this.homeworkId});

  static int? homeworkIdFrom(Object? args) {
    if (args is HomeworkDetailsArgs) return args.homeworkId;
    if (args is int) return args;
    if (args is Map && args['homeworkId'] is int) {
      return args['homeworkId'] as int;
    }
    return null;
  }
}

class HomeworkDetailsScreen extends StatefulWidget {
  static const String routeName = '/homework-details';

  final int? homeworkId;

  const HomeworkDetailsScreen({super.key, required this.homeworkId});

  factory HomeworkDetailsScreen.fromRouteArgs(Object? args) {
    return HomeworkDetailsScreen(
      homeworkId: HomeworkDetailsArgs.homeworkIdFrom(args),
    );
  }

  @override
  State<HomeworkDetailsScreen> createState() => _HomeworkDetailsScreenState();
}

class _HomeworkDetailsScreenState extends State<HomeworkDetailsScreen> {
  /// The most files one hand-in may carry (`files[]`).
  static const int _maxFiles = 6;

  final TextEditingController _answerController = TextEditingController();

  /// Written answers, by question id.
  final Map<int, TextEditingController> _textControllers = {};

  /// Images or videos for the whole homework (`files[]`), before they are sent.
  final List<XFile> _pickedFiles = [];

  /// The file answering one question of a question-by-question homework.
  final Map<int, XFile> _questionFiles = {};

  /// The student chose "hand in again" on open work.
  bool _handingInAgain = false;

  @override
  void dispose() {
    _answerController.dispose();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _textControllerFor(int questionId) =>
      _textControllers.putIfAbsent(questionId, TextEditingController.new);

  void _resetForm() {
    _answerController.clear();
    for (final controller in _textControllers.values) {
      controller.clear();
    }
    _pickedFiles.clear();
    _questionFiles.clear();
    _handingInAgain = false;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          HomeworkDetailsCubit(getit.get())
            ..getHomeworkDetails(widget.homeworkId),
      child: Scaffold(
        appBar: CustomAppbar(title: "homework_title".tr(context)),
        body: SafeArea(
          child: BlocConsumer<HomeworkDetailsCubit, HomeworkDetailsState>(
            listener: (context, state) {
              if (state is HomeworkSubmitSuccess) {
                setState(_resetForm);
                showSuccessMessage(
                  context,
                  "homework_submitted_successfully".tr(context),
                );
              } else if (state is HomeworkSubmitError) {
                showErrorMessage(context, state.errorMsg.tr(context));
              } else if (state is HomeworkDetailsError && state.isGone) {
                showErrorMessage(
                  context,
                  "item_no_longer_available".tr(context),
                );
                Navigator.pop(context);
              }
            },
            builder: (context, state) {
              return switch (state) {
                HomeworkDetailsInitial() ||
                HomeworkDetailsLoading() ||
                HomeworkSubmitSuccess() ||
                HomeworkSubmitError() => StatusDisplayWidget(
                  message: "wait".tr(context),
                  withAnimation: true,
                ),
                HomeworkDetailsError(:final errorMsg) => StatusDisplayWidget(
                  message: errorMsg.tr(context),
                ),
                HomeworkDetailsLoaded() => _buildContent(context, state),
              };
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, HomeworkDetailsLoaded state) {
    final homework = state.homework;
    final languageCode = Localizations.localeOf(context).languageCode;
    final submission = homework.mySubmission;
    final showForm =
        homework.isAnswerable && (submission == null || _handingInAgain);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        _HomeworkHeader(homework: homework, languageCode: languageCode),
        const SizedBox(height: 12),
        _buildMetaRow(context, homework, languageCode),

        // Where the teacher wants the work done or watched first. Shown above
        // the answer form because the student needs it before answering.
        if (homework.links.isNotEmpty) ...[
          const SizedBox(height: 20),
          _HomeworkLinks(links: homework.links),
        ],

        if (homework.attachments.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionTitle(
            icon: Icons.attach_file_rounded,
            text: "homework_teacher_files".tr(context),
          ),
          ...homework.attachments.map(
            (file) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SubmittedAttachment(attachment: file),
            ),
          ),
        ],

        const SizedBox(height: 20),

        if (submission != null && !_handingInAgain) ...[
          _SubmissionBanner(homework: homework, languageCode: languageCode),
          if (homework.canHandInAgain) ...[
            const SizedBox(height: 20),
            PrimaryButton(
              text: "homework_hand_in_again".tr(context),
              withBorder: true,
              mainColor: AppColors.primaryColors,
              onTap: () => setState(() => _handingInAgain = true),
            ),
          ],
        ] else if (!homework.isAnswerable)
          Text(
            "homework_type_unsupported".tr(context),
            style: GoogleFonts.cairo(color: Colors.grey),
          ),

        if (showForm) ..._buildForm(context, state),
      ],
    );
  }

  /// The questions (each answered by its own type), then — outside
  /// question-by-question homework — the written answer and the files the
  /// homework's type asks for.
  List<Widget> _buildForm(BuildContext context, HomeworkDetailsLoaded state) {
    final homework = state.homework;
    final hasWrittenQuestion = homework.questions.any(
      (q) => q.answerType == HomeworkAnswerType.text,
    );

    return [
      if (homework.questions.isNotEmpty)
        _SectionTitle(
          icon: Icons.quiz_outlined,
          text: "homework_questions".tr(context),
        ),
      for (var i = 0; i < homework.questions.length; i++)
        _buildQuestion(context, state, homework.questions[i], i + 1),
      if (!homework.perQuestion) ...[
        // A written task with written questions is answered through them.
        if (homework.type.needsText && !hasWrittenQuestion)
          _buildTextArea(context, _answerController, state.isSubmitting),
        if (homework.type.needsFile) _buildFilesPicker(context, state),
      ],
      const SizedBox(height: 24),
      PrimaryButton(
        text: state.isSubmitting
            ? "wait".tr(context)
            : "submit_homework".tr(context),
        backgroundColor: AppColors.primaryColors,
        mainColor: AppColors.primaryTwoColors,
        enterButton: true,
        onTap: () => _onSubmit(context, state),
      ),
      if (_handingInAgain) ...[
        const SizedBox(height: 8),
        TextButton(
          onPressed: state.isSubmitting
              ? null
              : () => setState(() => _handingInAgain = false),
          child: Text("cancel".tr(context)),
        ),
      ],
    ];
  }

  Widget _buildQuestion(
    BuildContext context,
    HomeworkDetailsLoaded state,
    HomeworkQuestionModel question,
    int number,
  ) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final questionId = question.id;
    final media = question.media;

    return _QuestionCard(
      number: number,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.questionFor(languageCode),
            style: GoogleFonts.cairo(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          if (media != null) ...[
            const SizedBox(height: 10),
            MediaPreview(url: media.url, isVideo: media.isVideo),
          ],
          const SizedBox(height: 10),
          if (questionId != null)
            switch (question.answerType) {
              HomeworkAnswerType.mcq => _buildOptions(
                context,
                state,
                question,
                questionId,
              ),
              HomeworkAnswerType.text => _buildTextArea(
                context,
                _textControllerFor(questionId),
                state.isSubmitting,
                height: 120,
              ),
              HomeworkAnswerType.image ||
              HomeworkAnswerType.video => _FilePickerRow(
                isVideo: question.answerType == HomeworkAnswerType.video,
                pickedName: _questionFiles[questionId]?.name,
                enabled: !state.isSubmitting,
                onTap: () => _pickQuestionFile(
                  questionId,
                  isVideo: question.answerType == HomeworkAnswerType.video,
                ),
              ),
            },
        ],
      ),
    );
  }

  Widget _buildOptions(
    BuildContext context,
    HomeworkDetailsLoaded state,
    HomeworkQuestionModel question,
    int questionId,
  ) {
    final homeworkCubit = context.read<HomeworkDetailsCubit>();
    final languageCode = Localizations.localeOf(context).languageCode;
    final selectedOptionId = state.selectedAnswers[questionId];

    return Column(
      children: question.options
          .map(
            (option) => QuizOptionItem(
              text: option.labelFor(languageCode),
              isSelected: selectedOptionId == option.id,
              onTap: option.id == null || state.isSubmitting
                  ? null
                  : () => homeworkCubit.selectOption(
                      questionId: questionId,
                      optionId: option.id!,
                    ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildTextArea(
    BuildContext context,
    TextEditingController controller,
    bool isSubmitting, {
    double height = 180,
  }) {
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFF4F9FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryColors.withValues(alpha: 0.3),
        ),
      ),
      child: TextField(
        controller: controller,
        enabled: !isSubmitting,
        maxLines: 10,
        maxLength: 20000,
        buildCounter:
            (_, {required currentLength, required isFocused, maxLength}) =>
                null,
        decoration: InputDecoration(
          hintText: "homework_answer_hint".tr(context),
          hintStyle: const TextStyle(color: Colors.black26),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }

  Future<XFile?> _pick({required bool isVideo}) {
    final picker = ImagePicker();
    return isVideo
        ? picker.pickVideo(source: ImageSource.gallery)
        : picker.pickImage(
            source: ImageSource.gallery,
            maxWidth: 1600,
            maxHeight: 1600,
            imageQuality: 85,
            requestFullMetadata: false,
          );
  }

  Future<void> _pickQuestionFile(
    int questionId, {
    required bool isVideo,
  }) async {
    final picked = await _pick(isVideo: isVideo);
    if (picked == null || !mounted) return;
    setState(() => _questionFiles[questionId] = picked);
  }

  Future<void> _addFile(HomeworkModel homework) async {
    if (_pickedFiles.length >= _maxFiles) {
      showErrorMessage(context, "homework_max_files".tr(context));
      return;
    }
    final picked = await _pick(isVideo: homework.type.needsVideo);
    if (picked == null || !mounted) return;
    setState(() => _pickedFiles.add(picked));
  }

  void _onSubmit(BuildContext context, HomeworkDetailsLoaded state) {
    if (state.isSubmitting) return;

    final homework = state.homework;
    final homeworkCubit = context.read<HomeworkDetailsCubit>();

    // Plain multiple choice keeps its own request.
    if (homework.type == HomeworkType.mcq && !homework.perQuestion) {
      if (!state.canSubmitMcq) {
        showErrorMessage(context, "answer_all_questions".tr(context));
        return;
      }
      homeworkCubit.submitMcq();
      return;
    }

    homeworkCubit.submitAnswers(
      content: _answerController.text,
      filePaths: _pickedFiles.map((file) => file.path).toList(),
      texts: {
        for (final entry in _textControllers.entries)
          entry.key: entry.value.text,
      },
      questionFiles: {
        for (final entry in _questionFiles.entries) entry.key: entry.value.path,
      },
    );
  }

  /// The files for the image and video types: up to six, each removable.
  Widget _buildFilesPicker(BuildContext context, HomeworkDetailsLoaded state) {
    final homework = state.homework;
    final isVideo = homework.type.needsVideo;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < _pickedFiles.length; i++)
          _FilePickerRow(
            isVideo: isVideo,
            pickedName: _pickedFiles[i].name,
            enabled: !state.isSubmitting,
            onRemove: () => setState(() => _pickedFiles.removeAt(i)),
          ),
        if (_pickedFiles.length < _maxFiles)
          _FilePickerRow(
            isVideo: isVideo,
            label: _pickedFiles.isEmpty
                ? null
                : "homework_add_another_file".tr(context),
            enabled: !state.isSubmitting,
            onTap: () => _addFile(homework),
          ),
      ],
    );
  }

  Widget _buildMetaRow(
    BuildContext context,
    HomeworkModel homework,
    String languageCode,
  ) {
    final teacher = homework.creatorNameFor(languageCode);
    final dueDate = homework.dueDate;

    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        if (dueDate.isNotEmpty)
          _metaChip(
            Icons.event_outlined,
            "${"due_on".tr(context)} $dueDate",
            homework.isOverdue ? AppColors.red : Colors.grey,
          ),
        if (homework.maxScore != null)
          _metaChip(
            Icons.grade_outlined,
            "${"max_score".tr(context)} ${homework.maxScore}",
            Colors.grey,
          ),
        if (teacher.isNotEmpty)
          _metaChip(Icons.person_outline, teacher, Colors.grey),
      ],
    );
  }

  Widget _metaChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: GoogleFonts.cairo(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Type icon in the status colour, the title and the status: the same look as
/// the homework's row in the list.
class _HomeworkHeader extends StatelessWidget {
  final HomeworkModel homework;
  final String languageCode;

  const _HomeworkHeader({required this.homework, required this.languageCode});

  @override
  Widget build(BuildContext context) {
    final progress = homework.progress;
    final description = homework.descriptionFor(languageCode);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkewedIcon(
                icon: homework.typeIcon,
                color: progress.color,
                iconSize: 28,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      homework.titleFor(languageCode),
                      style: GoogleFonts.cairo(
                        fontSize: 18,
                        height: 1.35,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    HomeworkStatusChip(progress: progress),
                  ],
                ),
              ),
            ],
          ),
          if (description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              description,
              style: GoogleFonts.cairo(
                fontSize: 13,
                height: 1.6,
                color: AppColors.lightTextColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String text;

  const _SectionTitle({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primaryTwoColors),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A question in a white card with its number in a teal badge.
class _QuestionCard extends StatelessWidget {
  final int number;
  final Widget child;

  const _QuestionCard({required this.number, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.primaryColors,
              borderRadius: BorderRadius.circular(9),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.primaryTwoColors,
                  blurRadius: 0,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              '$number',
              style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// One file slot: "pick an image/video", or a picked file with "change" or a
/// remove button.
class _FilePickerRow extends StatelessWidget {
  final bool isVideo;
  final String? pickedName;
  final String? label;
  final bool enabled;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const _FilePickerRow({
    required this.isVideo,
    this.pickedName,
    this.label,
    this.enabled = true,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final picked = pickedName != null;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: picked ? Colors.white : AppColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: picked ? AppColors.primaryColors : AppColors.cardBorder,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (picked ? AppColors.green : AppColors.primaryColors)
                      .withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  picked
                      ? Icons.check_rounded
                      : (isVideo
                            ? Icons.videocam_outlined
                            : Icons.add_photo_alternate_outlined),
                  color: picked
                      ? AppColors.programmingCategoryShadowColor
                      : AppColors.primaryTwoColors,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  pickedName ??
                      label ??
                      (isVideo
                          ? "homework_pick_video".tr(context)
                          : "homework_pick_image".tr(context)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    color: picked ? Colors.black87 : Colors.grey[700],
                    fontWeight: picked ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              ),
              if (picked && onRemove != null)
                IconButton(
                  tooltip: "remove".tr(context),
                  onPressed: enabled ? onRemove : null,
                  icon: const Icon(Icons.close, size: 18),
                )
              else if (picked)
                Text(
                  "change".tr(context),
                  style: GoogleFonts.cairo(
                    color: AppColors.primaryColors,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubmissionBanner extends StatelessWidget {
  final HomeworkModel homework;
  final String languageCode;

  const _SubmissionBanner({required this.homework, required this.languageCode});

  @override
  Widget build(BuildContext context) {
    final submission = homework.mySubmission!;
    final hasScore = submission.hasVisibleScore;
    final color = hasScore ? AppColors.shadowGreen : AppColors.primaryTwoColors;
    final generalFiles = submission.filesFor(null);
    final generalVideos = submission.videosFor(null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              if (hasScore)
                HomeworkScoreBadge(
                  score: submission.score,
                  maxScore: homework.maxScore,
                  size: 64,
                )
              else
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.pending_actions_rounded,
                    color: color,
                    size: 28,
                  ),
                ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hasScore
                          ? "homework_marked".tr(context)
                          : "homework_awaiting_mark".tr(context),
                      style: GoogleFonts.cairo(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: color,
                      ),
                    ),
                    Text(
                      hasScore
                          ? "${"homework_score".tr(context)} ${submission.score}/${homework.maxScore ?? '-'}"
                          : "homework_awaiting_hint".tr(context),
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        height: 1.5,
                        color: AppColors.lightTextColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        if (submission.feedback?.isNotEmpty == true) ...[
          const SizedBox(height: 12),
          _TeacherNote(text: submission.feedback!),
        ],

        if (submission.content?.isNotEmpty == true) ...[
          const SizedBox(height: 20),
          _SectionTitle(icon: Icons.edit_note, text: "your_answer".tr(context)),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Text(
              submission.content!,
              style: GoogleFonts.cairo(
                fontSize: 13,
                height: 1.6,
                color: AppColors.lightTextColor,
              ),
            ),
          ),
        ],

        // The files the student uploaded, shown inline so they can see what
        // the teacher is marking.
        if (generalFiles.isNotEmpty || generalVideos.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionTitle(
            icon: Icons.perm_media_outlined,
            text: "homework_your_file".tr(context),
          ),
          _SubmittedFiles(files: generalFiles, videos: generalVideos),
        ],

        if (homework.questions.isNotEmpty) ...[
          const SizedBox(height: 20),
          _SectionTitle(
            icon: Icons.fact_check_outlined,
            text: "your_answer".tr(context),
          ),
          for (var i = 0; i < homework.questions.length; i++)
            _AnsweredQuestion(
              number: i + 1,
              question: homework.questions[i],
              submission: submission,
              languageCode: languageCode,
            ),
        ],
      ],
    );
  }
}

/// One question as answered: the chosen option (right and wrong once the mark
/// is released), the written text, or the uploaded file.
class _AnsweredQuestion extends StatelessWidget {
  final int number;
  final HomeworkQuestionModel question;
  final HomeworkSubmissionModel submission;
  final String languageCode;

  const _AnsweredQuestion({
    required this.number,
    required this.question,
    required this.submission,
    required this.languageCode,
  });

  @override
  Widget build(BuildContext context) {
    final result = submission.resultFor(question.id);
    final entry = submission.answerFor(question.id);
    final files = question.id == null
        ? const <HomeworkAttachmentModel>[]
        : submission.filesFor(question.id);
    final videos = question.id == null
        ? const <HomeworkVideoModel>[]
        : submission.videosFor(question.id);

    return _QuestionCard(
      number: number,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (result != null) ...[
                Icon(
                  result.isCorrect ? Icons.check_circle : Icons.cancel,
                  size: 18,
                  color: result.isCorrect ? Colors.green : AppColors.red,
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  question.questionFor(languageCode),
                  style: GoogleFonts.cairo(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Once the teacher releases the mark the submission carries
          // `question_results`, so right and wrong come from the server.
          // Before that only the student's own answer is shown back.
          ...question.options.map((option) {
            final isChosen =
                option.id != null &&
                (result?.selectedOptionId == option.id ||
                    submission.answers.contains(option.id));

            Color? color;
            IconData? icon;
            if (result != null && option.id != null) {
              if (option.id == result.correctOptionId) {
                color = Colors.green;
                icon = Icons.check_circle;
              } else if (isChosen) {
                color = AppColors.red;
                icon = Icons.cancel;
              }
            }

            return QuizOptionItem(
              text: option.labelFor(languageCode),
              isSelected: isChosen,
              borderColor: color,
              iconColor: color,
              icon: icon,
              onTap: null,
            );
          }),
          if (entry?.text != null)
            Text(
              entry!.text!,
              style: GoogleFonts.cairo(fontSize: 13, color: Colors.grey[700]),
            ),
          if (files.isNotEmpty || videos.isNotEmpty)
            _SubmittedFiles(files: files, videos: videos),
        ],
      ),
    );
  }
}

/// Uploaded pictures inline, then videos: playable once processed, otherwise
/// marked as processing.
class _SubmittedFiles extends StatelessWidget {
  final List<HomeworkAttachmentModel> files;
  final List<HomeworkVideoModel> videos;

  const _SubmittedFiles({required this.files, required this.videos});

  @override
  Widget build(BuildContext context) {
    // A video also appears in `attachments` when it is stored as a file; the
    // processed one in `videos` is the one to play.
    final showVideoFiles = videos.isEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final file in files)
          if (!file.isVideo || showVideoFiles)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SubmittedAttachment(attachment: file),
            ),
        for (final video in videos)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: video.isPlayable
                ? MediaPreview(
                    url: video.hlsUrl!,
                    isVideo: true,
                    label: video.name,
                    height: 140,
                  )
                : _ProcessingVideo(name: video.name),
          ),
      ],
    );
  }
}

class _ProcessingVideo extends StatelessWidget {
  final String? name;

  const _ProcessingVideo({this.name});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name?.isNotEmpty == true
                  ? "${"homework_video_processing".tr(context)} · $name"
                  : "homework_video_processing".tr(context),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.cairo(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// A file on a submission or a homework: a picture is shown inline, a video
/// opens in the player, and anything else opens in the browser rather than
/// pretending to be something it is not.
class _SubmittedAttachment extends StatelessWidget {
  final HomeworkAttachmentModel attachment;

  const _SubmittedAttachment({required this.attachment});

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage || attachment.isVideo) {
      return MediaPreview(
        url: attachment.url,
        isVideo: attachment.isVideo,
        label: attachment.displayName,
        height: 160,
      );
    }

    return GestureDetector(
      onTap: () => ExternalLinks.openUrl(context, attachment.url),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.insert_drive_file_outlined,
              color: AppColors.primaryColors,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                attachment.displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The teacher's written note on the submission, set apart like a message.
class _TeacherNote extends StatelessWidget {
  final String text;

  const _TeacherNote({required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              color: AppColors.primaryColors,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.format_quote_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "teacher_feedback".tr(context),
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryTwoColors,
                  ),
                ),
                Text(
                  text,
                  style: GoogleFonts.cairo(
                    fontSize: 13,
                    height: 1.6,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The teacher's links, each opening in the browser. A link with no title
/// shows its host, so the row is never blank.
class _HomeworkLinks extends StatelessWidget {
  final List<HomeworkLinkModel> links;

  const _HomeworkLinks({required this.links});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(
          icon: Icons.link_rounded,
          text: "homework_links".tr(context),
        ),
        for (final link in links)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GestureDetector(
              onTap: () => ExternalLinks.openUrl(context, link.url),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.link,
                      color: AppColors.primaryColors,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            link.displayTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.cairo(
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          // The address itself, so the student knows where a
                          // titled link is taking them.
                          if (link.title?.trim().isNotEmpty == true)
                            Text(
                              link.url,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.cairo(
                                fontSize: 11,
                                color: Colors.grey,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.open_in_new, size: 16, color: Colors.grey),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
