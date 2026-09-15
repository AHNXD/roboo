import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/utils/assets_data.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/enums.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:roboo/core/utils/functions.dart';
import 'package:roboo/core/utils/services_locater.dart';
import 'package:roboo/core/utils/validation.dart';
import 'package:roboo/core/widgets/custom_appbar.dart';
import 'package:roboo/core/widgets/custom_field_lable.dart';
import 'package:roboo/core/widgets/custome_text_field.dart';
import 'package:roboo/core/widgets/gender_selector_row_widget.dart';
import 'package:roboo/core/widgets/primary_button.dart';
import 'package:roboo/core/widgets/status_display_widget.dart';
import 'package:roboo/features/app/profile/data/models/profile_model.dart';
import 'package:roboo/features/app/profile/presentation/view-model/profile_cubit/profile_cubit.dart';
import 'package:roboo/features/app/profile/presentation/view/widgets/editable_profile_avatar_widget.dart';
import 'package:roboo/features/app/profile/presentation/view/widgets/heard_about_selector_widget.dart';

class EditProfileScreen extends StatefulWidget {
  static const String routeName = '/edit-profile';
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _nameArController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  /// Null until the student picks one. A Google sign-up has no gender, and
  /// pre-selecting a value would quietly save a choice they never made.
  String? _selectedGender;
  String _profileImage = AssetsData.profile;
  String? _selectedImagePath;
  String? _selectedImageName;
  List<String> _selectedSources = const [];
  bool _didPopulate = false;

  /// A snapshot of the form as loaded, so the save button can stay disabled
  /// until the student actually changes something.
  _ProfileSnapshot? _loadedSnapshot;

  _ProfileSnapshot get _currentSnapshot => _ProfileSnapshot(
    name: _nameController.text.trim(),
    nameAr: _nameArController.text.trim(),
    birthdate: _dateController.text.trim(),
    gender: _selectedGender,
    sources: _selectedSources,
    imagePath: _selectedImagePath,
  );

  bool get _hasChanges =>
      _loadedSnapshot != null && _currentSnapshot != _loadedSnapshot;

  @override
  void initState() {
    super.initState();
    // Typing in any field is a change the button has to react to.
    for (final controller in [
      _nameController,
      _nameArController,
      _dateController,
    ]) {
      controller.addListener(_onFieldChanged);
    }
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameArController.dispose();
    _dateController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _populateForm(ProfileUserModel user, {bool force = false}) {
    if (_didPopulate && !force) return;

    _nameController.text = user.name ?? '';
    _nameArController.text = user.nameAr ?? '';
    _dateController.text = user.birthdate ?? '';
    _emailController.text = user.email ?? '';
    _selectedGender = user.gender?.isNotEmpty == true
        ? user.gender
        : _selectedGender;
    _profileImage = user.image?.isNotEmpty == true
        ? user.image!
        : AssetsData.profile;
    _selectedSources = List<String>.from(user.heardAbout);
    _didPopulate = true;
    _loadedSnapshot = _currentSnapshot;
  }

  Future<void> _pickImage() async {
    // The backend accepts up to 10MB and downscales to 1600px at quality 82
    // itself, so there is no reason to ship it a heavily degraded picture.
    // Picking at the server's own target avoids a second lossy pass while
    // still keeping the upload small enough for a phone connection.
    final pickedImage = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
      requestFullMetadata: false,
    );

    if (pickedImage == null || !mounted) return;

    // The avatar is shown in a hexagon, so the student chooses the area that
    // lands inside it rather than getting whatever the centre of the photo
    // happened to be. A square is the shape that framing works from.
    final cropped = await ImageCropper().cropImage(
      sourcePath: pickedImage.path,
      aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
      compressQuality: 85,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: "crop_image".tr(context),
          toolbarColor: AppColors.primaryColors,
          toolbarWidgetColor: Colors.white,
          activeControlsWidgetColor: AppColors.primaryColors,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(
          title: "crop_image".tr(context),
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );

    // Backing out of the cropper keeps whatever was there before.
    if (cropped == null || !mounted) return;

    setState(() {
      _selectedImagePath = cropped.path;
      _selectedImageName = pickedImage.name;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final latestBirthdate = DateTime(now.year, now.month, now.day - 1);
    final currentBirthdate =
        DateTime.tryParse(_dateController.text) ?? latestBirthdate;
    final initialDate = currentBirthdate.isAfter(latestBirthdate)
        ? latestBirthdate
        : currentBirthdate;

    final pickedDate = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: latestBirthdate,
    );

    if (pickedDate == null) return;

    setState(() {
      _dateController.text = pickedDate.toIso8601String().split('T').first;
    });
  }

  void _toggleSource(String key) {
    setState(() {
      if (_selectedSources.contains(key)) {
        _selectedSources.remove(key);
      } else {
        _selectedSources.add(key);
      }
    });
  }

  void _submit(BuildContext context) {
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    context.read<ProfileCubit>().updateProfile(
      name: _nameController.text.trim(),
      nameAr: _nameArController.text.trim(),
      birthdate: _dateController.text.trim(),
      gender: _selectedGender,
      language: Localizations.localeOf(context).languageCode,
      heardAbout: _selectedSources,
      fcmToken: CacheHelper.getData(key: 'fcm_token')?.toString(),
      imagePath: _selectedImagePath,
      imageName: _selectedImageName,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileCubit(getit.get())..getProfile(),
      child: BlocConsumer<ProfileCubit, ProfileState>(
        listener: (context, state) {
          if (state is ProfileLoaded) {
            setState(() => _populateForm(state.profile.user));
          } else if (state is ProfileUpdateSuccess) {
            setState(() {
              _selectedImagePath = null;
              _selectedImageName = null;
              _populateForm(state.profile.user, force: true);
            });
            final message = state.profile.message.isNotEmpty
                ? state.profile.message
                : 'profile.updated';
            messages(context, message.tr(context), Colors.green);
          } else if (state is ProfileError) {
            messages(context, state.errorMsg.tr(context), Colors.red);
          }
        },
        builder: (context, state) {
          final isInitialLoading = state is ProfileLoading && !_didPopulate;
          final isSubmitting = state is ProfileSubmitting;

          return Scaffold(
            appBar: CustomAppbar(title: "profile_title".tr(context)),
            bottomNavigationBar: _didPopulate
                ? _ProfileSubmitBar(
                    isLoading: isSubmitting,
                    onSubmit: () => _submit(context),
                    isEnabled: _hasChanges,
                  )
                : null,
            body: SafeArea(
              child: isInitialLoading
                  ? StatusDisplayWidget(
                      message: "wait".tr(context),
                      withAnimation: true,
                    )
                  : !_didPopulate && state is ProfileError
                  ? _ProfileRetry(
                      onRetry: () => context.read<ProfileCubit>().getProfile(),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 20),
                            ProfileAvatarEdit(
                              imagePath: _selectedImagePath ?? _profileImage,
                              onEdit: _pickImage,
                            ),
                            const SizedBox(height: 20),
                            buildLabel("what_is_your_name".tr(context)),
                            CustomTextField(
                              hintText: "name_hint".tr(context),
                              controller: _nameController,
                              keyboardType: TextInputType.name,
                              validator: (value) => Validator.validate(
                                value,
                                ValidationState.normal,
                                context,
                              ),
                            ),
                            const SizedBox(height: 20),
                            buildLabel("what_is_your_arabic_name".tr(context)),
                            // Optional: a Google sign-up arrives with no Arabic
                            // name, and demanding one blocks every other edit.
                            CustomTextField(
                              hintText: "name_ar_hint".tr(context),
                              controller: _nameArController,
                              keyboardType: TextInputType.name,
                            ),
                            const SizedBox(height: 20),
                            buildLabel("birth_date".tr(context)),
                            GestureDetector(
                              onTap: _pickDate,
                              child: AbsorbPointer(
                                child: CustomTextField(
                                  controller: _dateController,
                                  hintText: "birth_date".tr(context),
                                  suffixIcon: Icons.calendar_today_outlined,
                                  validator: (value) => Validator.validate(
                                    value,
                                    ValidationState.normal,
                                    context,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            buildLabel("email".tr(context)),
                            CustomTextField(
                              hintText: "email".tr(context),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              readOnly: true,
                            ),
                            const SizedBox(height: 20),
                            buildLabel("gender_question".tr(context)),
                            GenderSelector(
                              selectedGender: _selectedGender ?? '',
                              onSelect: (val) =>
                                  setState(() => _selectedGender = val),
                            ),
                            const SizedBox(height: 20),
                            buildLabel("where_know_roboo".tr(context)),
                            HeardAboutSelector(
                              selectedSources: _selectedSources,
                              onToggle: _toggleSource,
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

class _ProfileSubmitBar extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onSubmit;

  /// False until something on the form differs from what was loaded: the
  /// button is grey and inert, so there is never a "save" of nothing.
  final bool isEnabled;

  const _ProfileSubmitBar({
    required this.isLoading,
    required this.onSubmit,
    this.isEnabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(left: 24, right: 24, top: 16),
      decoration: const BoxDecoration(
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            offset: Offset(0, -1),
            blurRadius: 10,
          ),
        ],
        color: Colors.white,
      ),
      child: SafeArea(
        child: isLoading
            ? const _LoadingButton()
            : PrimaryButton(
                text: "save_changes".tr(context),
                enterButton: true,
                backgroundColor: isEnabled
                    ? AppColors.primaryColors
                    : Colors.grey,
                mainColor: isEnabled
                    ? AppColors.primaryTwoColors
                    : Colors.grey.shade400,
                onTap: isEnabled ? onSubmit : () {},
              ),
      ),
    );
  }
}

class _ProfileRetry extends StatelessWidget {
  final VoidCallback onRetry;

  const _ProfileRetry({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: PrimaryButton(
          text: "retry".tr(context),
          backgroundColor: AppColors.primaryColors,
          mainColor: AppColors.primaryTwoColors,
          onTap: onRetry,
        ),
      ),
    );
  }
}

class _LoadingButton extends StatelessWidget {
  const _LoadingButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primaryColors,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.primaryTwoColors,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      ),
    );
  }
}

/// Everything on the form that can change, compared by value so the save
/// button reacts to a real edit and not to a rebuild.
class _ProfileSnapshot {
  final String name;
  final String nameAr;
  final String birthdate;
  final String? gender;
  final List<String> sources;
  final String? imagePath;

  const _ProfileSnapshot({
    required this.name,
    required this.nameAr,
    required this.birthdate,
    required this.gender,
    required this.sources,
    required this.imagePath,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! _ProfileSnapshot) return false;

    return name == other.name &&
        nameAr == other.nameAr &&
        birthdate == other.birthdate &&
        gender == other.gender &&
        imagePath == other.imagePath &&
        _sameSources(sources, other.sources);
  }

  // Order is not meaningful for "where did you hear about us".
  static bool _sameSources(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    final sortedA = [...a]..sort();
    final sortedB = [...b]..sort();
    for (var i = 0; i < sortedA.length; i++) {
      if (sortedA[i] != sortedB[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    name,
    nameAr,
    birthdate,
    gender,
    imagePath,
    Object.hashAll([...sources]..sort()),
  );
}
