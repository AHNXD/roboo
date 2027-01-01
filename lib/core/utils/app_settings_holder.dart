import '../../features/shared/settings/data/models/app_settings_model.dart';
import '../../features/shared/settings/data/repos/app_settings_repo.dart';
import '../errors/failuer.dart';

/// Holds the contact details for the whole app.
///
/// These are read from widget build methods that cannot await, so the values
/// live here rather than in a cubit: the fetch runs once at startup, and until
/// it lands `current` is [AppSettingsModel.empty], which hides the controls
/// that depend on it. A failed fetch is not surfaced — no phone number simply
/// means no WhatsApp button, exactly as before the values existed.
class AppSettingsHolder {
  final AppSettingsRepo _repo;

  /// Told when the settings say the app is under maintenance.
  final void Function(MaintenanceFailure info)? onMaintenance;

  AppSettingsHolder(this._repo, {this.onMaintenance});

  AppSettingsModel _current = AppSettingsModel.empty;

  AppSettingsModel get current => _current;

  /// Also the start-up maintenance check: returns whether maintenance is on,
  /// and with [notify] tells [onMaintenance] so the maintenance page opens.
  Future<bool> load({bool notify = true}) async {
    final result = await _repo.getSettings();
    return result.fold((failure) => failure is MaintenanceFailure, (settings) {
      _current = settings;
      if (!settings.maintenanceMode) return false;
      if (notify) {
        onMaintenance?.call(
          MaintenanceFailure(
            messageEn: settings.maintenanceMessage ?? '',
            messageAr: settings.maintenanceMessageAr ?? '',
          ),
        );
      }
      return true;
    });
  }
}
