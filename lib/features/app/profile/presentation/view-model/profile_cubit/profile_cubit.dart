import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../data/models/profile_model.dart';
import '../../../data/repos/profile_repo.dart';
import '../../../../../../core/utils/safe_emit.dart';

part 'profile_state.dart';

class ProfileCubit extends Cubit<ProfileState> with SafeEmit<ProfileState> {
  final ProfileRepo _profileRepo;

  ProfileCubit(this._profileRepo) : super(ProfileInitial());

  Future<void> getProfile() async {
    emit(ProfileLoading());
    final result = await _profileRepo.getProfile();
    result.fold(
      (failure) => emit(ProfileError(errorMsg: failure.message)),
      (profile) => emit(ProfileLoaded(profile: profile)),
    );
  }

  Future<void> updateProfile({
    required String name,
    required String nameAr,
    required String birthdate,
    String? gender,
    required String language,
    required List<String> heardAbout,
    String? fcmToken,
    String? imagePath,
    String? imageName,
  }) async {
    emit(ProfileSubmitting());
    final result = await _profileRepo.updateProfile(
      name: name,
      nameAr: nameAr,
      birthdate: birthdate,
      gender: gender,
      language: language,
      heardAbout: heardAbout,
      fcmToken: fcmToken,
      imagePath: imagePath,
      imageName: imageName,
    );
    result.fold(
      (failure) => emit(ProfileError(errorMsg: failure.message)),
      (profile) => emit(ProfileUpdateSuccess(profile: profile)),
    );
  }

  /// Saves the details the backend reported missing.
  Future<void> completeProfile({
    String? name,
    String? birthdate,
    String? gender,
  }) async {
    emit(ProfileSubmitting());
    final result = await _profileRepo.completeProfile(
      name: name,
      birthdate: birthdate,
      gender: gender,
    );
    result.fold(
      (failure) => emit(ProfileError(errorMsg: failure.message)),
      (profile) => emit(ProfileUpdateSuccess(profile: profile)),
    );
  }
}
