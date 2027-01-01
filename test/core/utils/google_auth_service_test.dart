import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:roboo/core/utils/google_auth_service.dart';

void main() {
  GoogleAuthResult result(GoogleSignInExceptionCode code, [String? text]) =>
      GoogleAuthService.resultOf(
        GoogleSignInException(code: code, description: text),
      );

  test('closing the account sheet says nothing', () {
    for (final text in [null, '[16] Cancelled by user.']) {
      expect(
        result(GoogleSignInExceptionCode.canceled, text),
        isA<GoogleAuthCancelled>(),
      );
    }
  });

  test('a build whose signing key is not registered is an error', () {
    // What Android sends after the student has picked an account.
    final failure = result(
      GoogleSignInExceptionCode.canceled,
      '[16] Account reauth failed.',
    );
    expect(
      (failure as GoogleAuthFailure).messageKey,
      'google_login_unavailable',
    );
  });
}
