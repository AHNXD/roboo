import 'package:flutter/material.dart';

import '../../../../../core/app_gate/app_gate.dart';
import '../../../../../core/errors/failuer.dart';
import '../../../../../core/utils/app_localizations.dart';
import '../../../../../core/utils/app_settings_holder.dart';
import '../../../../../core/utils/assets_data.dart';
import '../../../../../core/utils/colors.dart';
import '../../../../../core/utils/services_locater.dart';
import '../../../../../core/widgets/primary_button.dart';
import '../../../../../core/widgets/primary_button_loading.dart';
import '../../../../../core/widgets/status_display_widget.dart';

/// Covers the whole app while the backend is under maintenance
/// (`503 app.maintenance`, or `maintenance_mode` in `GET settings`), or when
/// the backend asks for a newer app (`403 auth.app_update_required`).
///
/// The session is kept: "try again" asks `GET settings` and, once maintenance
/// is over, restarts from the splash, which signs the student straight back in.
class MaintenanceScreen extends StatefulWidget {
  static const String routeName = '/maintenance';

  /// A [MaintenanceFailure] (server texts) or an [AppUpdateRequiredFailure].
  final ServerFailure reason;

  const MaintenanceScreen({super.key, required this.reason});

  factory MaintenanceScreen.fromRouteArgs(Object? args) => MaintenanceScreen(
    reason: args is ServerFailure ? args : const MaintenanceFailure(),
  );

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  late ServerFailure _reason = widget.reason;
  bool _checking = false;

  String _message(BuildContext context) {
    final reason = _reason;
    if (reason is MaintenanceFailure) {
      final isArabic = Localizations.localeOf(context).languageCode == 'ar';
      final server = isArabic ? reason.messageAr : reason.messageEn;
      final other = isArabic ? reason.messageEn : reason.messageAr;
      if (server.isNotEmpty) return server;
      if (other.isNotEmpty) return other;
    }
    return reason.message.tr(context);
  }

  Future<void> _retry() async {
    final gate = getit.get<AppGate>();
    if (_reason is! MaintenanceFailure) {
      gate.blockEnded();
      return;
    }

    setState(() => _checking = true);
    final holder = getit.get<AppSettingsHolder>();
    final stillDown = await holder.load(notify: false);
    if (!mounted) return;
    setState(() => _checking = false);

    if (!stillDown) {
      gate.blockEnded();
      return;
    }
    final settings = holder.current;
    setState(
      () => _reason = MaintenanceFailure(
        messageEn: settings.maintenanceMessage ?? '',
        messageAr: settings.maintenanceMessageAr ?? '',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: MediaQuery.sizeOf(context).height * 0.6,
                      ),
                      child: StatusDisplayWidget(
                        message: _message(context),
                        imagePath: AssetsData.sadRoboo,
                        withAnimation: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_checking)
                  const PrimaryButtonLoading()
                else
                  PrimaryButton(
                    text: 'retry'.tr(context),
                    backgroundColor: AppColors.primaryColors,
                    mainColor: AppColors.primaryTwoColors,
                    onTap: _retry,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
