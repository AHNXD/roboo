/// Contact details the admin dashboard owns, so a number or a link can change
/// without an app release. Every field is nullable — the dashboard may not have
/// filled it in yet — and a control whose value is missing stays hidden rather
/// than opening a broken chat.
class AppSettingsModel {
  final String? whatsAppNumber;
  final String? facebookUrl;
  final String? instagramUrl;

  /// The dashboard's maintenance switch. `GET settings` keeps answering while
  /// it is on, so the app checks it at start-up.
  final bool maintenanceMode;
  final String? maintenanceMessage;
  final String? maintenanceMessageAr;

  const AppSettingsModel({
    this.whatsAppNumber,
    this.facebookUrl,
    this.instagramUrl,
    this.maintenanceMode = false,
    this.maintenanceMessage,
    this.maintenanceMessageAr,
  });

  static const AppSettingsModel empty = AppSettingsModel();

  factory AppSettingsModel.fromJson(Map<String, dynamic> json) {
    return AppSettingsModel(
      whatsAppNumber: _clean(json['whatsapp_number']),
      facebookUrl: _clean(json['facebook_url']),
      instagramUrl: _clean(json['instagram_url']),
      maintenanceMode: _bool(json['maintenance_mode']),
      maintenanceMessage: _clean(json['maintenance_message']),
      maintenanceMessageAr: _clean(json['maintenance_message_ar']),
    );
  }

  static bool _bool(dynamic value) =>
      value == true || value == 1 || value == '1' || value == 'true';

  bool get hasWhatsApp => whatsAppNumber != null;
  bool get hasFacebook => facebookUrl != null;
  bool get hasInstagram => instagramUrl != null;

  /// Treats an empty string the same as a missing value: both mean "not set".
  static String? _clean(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty || text == 'null') ? null : text;
  }
}
