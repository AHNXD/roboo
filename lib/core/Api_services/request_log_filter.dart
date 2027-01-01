import 'auth_interceptor.dart';

final _lessonDownload = RegExp(r'^lessons/\d+/download$');

/// Whether the debug log may print this request ([isAnswer] false) or what came
/// back for it. The answer of `lessons/{id}/download` is a link that opens the
/// video file for two hours to anyone who has it.
bool mayLog(String path, {required bool isAnswer}) =>
    !isAnswer || !_lessonDownload.hasMatch(apiEndpointOf(path));
