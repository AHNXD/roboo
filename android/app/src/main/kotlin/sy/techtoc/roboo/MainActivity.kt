package sy.techtoc.roboo

import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.renderer.FlutterRenderer
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // True when Android re-creates the activity from saved state: the system
    // killed the app in the background and the user came back to it (from the
    // recent apps list or the launcher). A fresh start has no saved state.
    private var restoredFromSavedState = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Set before super.onCreate, which starts the engine and the Dart code.
        restoredFromSavedState = savedInstanceState != null
        // Video on SurfaceTexture instead of ImageReader: the player stays
        // black on some Huawei and Infinix phones otherwise (flutter#154068).
        // Needs Impeller on OpenGL ES, set in the manifest.
        FlutterRenderer.debugForceSurfaceProducerGlTextures = true
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // The API binds an account to one phone by `X-Device-Id`, and the id
        // must survive a reinstall. ANDROID_ID does (it is scoped to the app's
        // signing key and the device user), which no Dart-side id can.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "roboo/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "androidId" -> result.success(
                        Settings.Secure.getString(contentResolver, Settings.Secure.ANDROID_ID)
                    )
                    // Read once by the splash screen to skip its animation when
                    // the user is only returning to an app Android had killed.
                    "wasRestored" -> result.success(restoredFromSavedState)
                    else -> result.notImplemented()
                }
            }

        // Counterpart of lib/core/video/screen_awake.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "roboo/screen")
            .setMethodCallHandler { call, result ->
                if (call.method == "keepOn") {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
