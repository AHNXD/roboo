import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roboo/core/Api_services/api_services.dart';
import 'package:roboo/core/Api_services/app_gate_interceptor.dart';
import 'package:roboo/core/Api_services/urls.dart';
import 'package:roboo/core/device/device_identity.dart';
import 'package:roboo/core/errors/failuer.dart';
import 'package:roboo/core/session/session_store.dart';
import 'package:roboo/core/utils/cache_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_http.dart';
import '../helpers/fake_session.dart';

class _RecordingGate implements AppGateHandler {
  final List<MaintenanceFailure> maintenance = [];
  final List<ServerFailure> deviceBlocks = [];
  final List<List<String>> profileAsks = [];

  @override
  void onMaintenance(MaintenanceFailure info) => maintenance.add(info);

  @override
  void onDeviceBlocked(ServerFailure failure) => deviceBlocks.add(failure);

  @override
  void onProfileIncomplete(List<String> missingFields) =>
      profileAsks.add(missingFields);
}

class _FixedSource implements DeviceIdSource {
  _FixedSource(this.id);
  final String? id;

  @override
  Future<String?> read() async => id;
}

const _deviceMismatch = FakeReply(403, {
  'success': false,
  'message': 'auth.device_mismatch',
});

void main() {
  late SessionStore session;
  late _RecordingGate gate;
  late FakeHttpAdapter adapter;

  ApiServices apiWith(Map<String, FakeReply> routes, {String? deviceId}) {
    adapter = FakeHttpAdapter(routes);
    return ApiServices(
      Dio()..httpClientAdapter = adapter,
      session,
      logRequests: false,
      gate: gate,
      deviceIdentity: DeviceIdentity(source: _FixedSource(deviceId)),
    );
  }

  Future<void> send(ApiServices api, String endPoint) async {
    try {
      await api.get(endPoint: endPoint);
    } on DioException {
      // The caller still gets the error; the test looks at the gate.
    }
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await CacheHelper.init();
    session = SessionStore(FakeTokenVault('token'));
    await session.load();
    gate = _RecordingGate();
  });

  test('every request carries X-Device-Id', () async {
    final api = apiWith({
      Urls.authMe: const FakeReply(200, {'success': true}),
    }, deviceId: 'android-id-1');

    await api.get(endPoint: Urls.authMe);

    expect(
      adapter.requests.single.headers[ApiServices.deviceIdHeader],
      'android-id-1',
    );
  });

  test('maintenance on any request opens the maintenance page', () async {
    final api = apiWith({
      Urls.authMe: const FakeReply(503, {
        'success': false,
        'message': 'app.maintenance',
        'data': {'message': 'Back soon', 'message_ar': ''},
      }),
    });

    await send(api, Urls.authMe);

    expect(gate.maintenance.single.messageEn, 'Back soon');
    expect(session.token, 'token', reason: 'maintenance never signs out');
  });

  test('device mismatch on a signed-in request goes to the gate', () async {
    final api = apiWith({Urls.authMe: _deviceMismatch});

    await send(api, Urls.authMe);

    expect(gate.deviceBlocks.single, isA<DeviceMismatchFailure>());
  });

  test('device mismatch on login is left to the login screen', () async {
    final api = apiWith({Urls.authLogin: _deviceMismatch});

    try {
      await api.post(endPoint: Urls.authLogin, data: {});
    } on DioException {
      // expected
    }

    expect(gate.deviceBlocks, isEmpty);
  });

  test('profile.incomplete asks for the missing fields, except from the '
      'profile endpoint itself', () async {
    const incomplete = FakeReply(403, {
      'success': false,
      'message': 'profile.incomplete',
      'data': {
        'missing_fields': ['gender'],
      },
    });
    final api = apiWith({
      Urls.authMe: incomplete,
      Urls.authProfile: incomplete,
    });

    await send(api, Urls.authMe);
    await send(api, Urls.authProfile);

    expect(gate.profileAsks, [
      ['gender'],
    ]);
  });

  test('an ordinary 403 is not taken over by the gate', () async {
    final api = apiWith({
      Urls.authMe: const FakeReply(403, {
        'success': false,
        'message': 'quiz.locked',
      }),
    });

    await send(api, Urls.authMe);

    expect(gate.maintenance, isEmpty);
    expect(gate.deviceBlocks, isEmpty);
    expect(gate.profileAsks, isEmpty);
    expect(session.token, 'token');
  });
}
