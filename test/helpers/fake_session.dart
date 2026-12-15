import 'package:roboo/core/session/token_vault.dart';

/// In-memory [TokenVault]. Set [failWrites] to simulate a storage failure.
class FakeTokenVault implements TokenVault {
  FakeTokenVault([this.stored]);

  String? stored;
  bool failWrites = false;

  @override
  Future<String?> read() async => stored;

  @override
  Future<void> write(String token) async {
    if (failWrites) throw StateError('storage unavailable');
    stored = token;
  }

  @override
  Future<void> delete() async => stored = null;
}
