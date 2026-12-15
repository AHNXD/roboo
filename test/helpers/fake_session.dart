import 'package:roboo/core/session/token_vault.dart';

/// In-memory [TokenVault]. Set [failWrites] / [failDeletes] to simulate a
/// storage failure.
class FakeTokenVault implements TokenVault {
  FakeTokenVault([this.stored]);

  String? stored;
  bool failWrites = false;
  bool failDeletes = false;

  @override
  Future<String?> read() async => stored;

  @override
  Future<void> write(String token) async {
    if (failWrites) throw StateError('storage unavailable');
    stored = token;
  }

  @override
  Future<void> delete() async {
    if (failDeletes) throw StateError('storage unavailable');
    stored = null;
  }
}
