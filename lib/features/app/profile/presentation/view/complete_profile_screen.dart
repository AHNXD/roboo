import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/birth_date.dart';
import '../../../../../core/utils/cache_helper.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/utils/enums.dart';
import '../../../../../core/utils/functions.dart';
import '../../../../../core/utils/services_locater.dart';
import '../../../../../core/utils/validation.dart';
import '../../../../../core/widgets/birth_date_field.dart';
import '../../../../../core/widgets/custom_field_lable.dart';
import '../../../../../core/widgets/custome_text_field.dart';
import '../../../../../core/widgets/dot_background.dart';
import '../../../../../core/widgets/gender_selector_row_widget.dart';
import '../../../../../core/widgets/main_screen.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../../../../../core/widgets/primary_button_loading.dart';
import '../../../../../core/widgets/robot_message_bubble.dart';
import '../../../../../core/session/session_store.dart';
import '../view-model/profile_cubit/profile_cubit.dart';

class CompleteProfileArgs {
  /// `missing_fields` from the backend (`name`, `birthdate`, `gender`). Empty
  /// means "not said": all three are asked.
  final List<String> missingFields;

  /// True right after a sign-in: saving opens the app. Otherwise the screen
  /// was opened over another one by `403 profile.incomplete` and closes.
  final bool afterSignIn;

  const CompleteProfileArgs({
    this.missingFields = const [],
    this.afterSignIn = false,
  });
}

/// "Complete your details": for `user.profile_complete: false` and for
/// `403 profile.incomplete`. Saved with "Update Profile"; an empty detail is
/// saved at once, without an approval request.
class CompleteProfileScreen extends StatefulWidget {
  static const String routeName = '/complete-profile';

  static const Set<String> askable = {'name', 'birthdate', 'gender'};

  final CompleteProfileArgs args;

  const CompleteProfileScreen({
    super.key,
    this.args = const CompleteProfileArgs(),
  });

  factory CompleteProfileScreen.fromRouteArgs(Object? args) =>
      CompleteProfileScreen(
        args: args is CompleteProfileArgs ? args : const CompleteProfileArgs(),
      );

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  String _gender = '';

  late final Set<String> _fields = _fieldsToAsk(widget.args.missingFields);

  static Set<String> _fieldsToAsk(List<String> missing) {
    final known = missing.where(CompleteProfileScreen.askable.contains).toSet();
    // A new, growable set: `askable` is const.
    return known.isEmpty ? {...CompleteProfileScreen.askable} : known;
  }

  @override
  void initState() {
    super.initState();
    _nameController.text = _cachedName();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  static String _cachedName() {
    final cached = CacheHelper.getData(key: SessionStore.userKey)?.toString();
    if (cached == null || cached.isEmpty) return '';
    try {
      final json = jsonDecode(cached);
      return json is Map ? json['name']?.toString() ?? '' : '';
    } catch (_) {
      return '';
    }
  }

  void _submit(BuildContext context) {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_fields.contains('gender') && _gender.isEmpty) {
      showErrorMessage(context, 'please_select_gender'.tr(context));
      return;
    }

    context.read<ProfileCubit>().completeProfile(
      name: _fields.contains('name') ? _nameController.text.trim() : null,
      birthdate: _fields.contains('birthdate')
          ? BirthDate.toApi(_dateController.text)
          : null,
      gender: _fields.contains('gender') ? _gender : null,
    );
  }

  void _onSaved(BuildContext context, ProfileUpdateSuccess state) {
    final user = state.profile.user;
    if (!user.profileComplete && user.missingFields.isNotEmpty) {
      // The backend still misses something this screen did not ask.
      setState(() => _fields.addAll(_fieldsToAsk(user.missingFields)));
      showErrorMessage(context, 'profile.incomplete'.tr(context));
      return;
    }

    showSuccessMessage(context, 'complete_profile_saved'.tr(context));
    if (widget.args.afterSignIn) {
      Navigator.pushNamedAndRemoveUntil(
        context,
        MainScreen.routeName,
        (route) => false,
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfileCubit(getit.get()),
      child: BlocConsumer<ProfileCubit, ProfileState>(
        listener: (context, state) {
          if (state is ProfileUpdateSuccess) {
            _onSaved(context, state);
          } else if (state is ProfileError) {
            showErrorMessage(context, state.errorMsg.tr(context));
          }
        },
        builder: (context, state) {
          final isSaving = state is ProfileSubmitting;

          return Scaffold(
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Positioned.fill(child: DotBackground()),
                  SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          const SizedBox(height: 40),
                          RobotMessageBubble(
                            message: 'complete_profile_message'.tr(context),
                          ),
                          const SizedBox(height: 32),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_fields.contains('name')) ...[
                                  buildLabel('what_is_your_name'.tr(context)),
                                  CustomTextField(
                                    hintText: 'name_hint'.tr(context),
                                    controller: _nameController,
                                    keyboardType: TextInputType.name,
                                    validator: (value) => Validator.validate(
                                      value,
                                      ValidationState.normal,
                                      context,
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                ],
                                if (_fields.contains('birthdate')) ...[
                                  buildLabel('birth_date'.tr(context)),
                                  BirthDateField(controller: _dateController),
                                  const SizedBox(height: 20),
                                ],
                                if (_fields.contains('gender')) ...[
                                  buildLabel('gender_question'.tr(context)),
                                  GenderSelector(
                                    selectedGender: _gender,
                                    onSelect: (value) =>
                                        setState(() => _gender = value),
                                  ),
                                  const SizedBox(height: 20),
                                ],
                                const SizedBox(height: 20),
                                if (isSaving)
                                  const PrimaryButtonLoading()
                                else
                                  PrimaryButton(
                                    text: 'save_changes'.tr(context),
                                    backgroundColor: AppColors.primaryColors,
                                    mainColor: AppColors.primaryTwoColors,
                                    onTap: () => _submit(context),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
