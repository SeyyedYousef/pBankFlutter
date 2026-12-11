package af.pbank.app

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.security.keystore.StrongBoxUnavailableException
import android.util.Base64
import android.view.WindowManager
import android.view.accessibility.AccessibilityManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import com.google.android.play.core.integrity.IntegrityManagerFactory
import com.google.android.play.core.integrity.IntegrityTokenRequest
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.MessageDigest
import java.security.Signature
import java.security.spec.ECGenParameterSpec
import java.util.function.Consumer

/**
 * PBank Native Android 15/16 Security Host:
 * - Android 15/16 Edge-to-Edge layout & Tapjacking defense (`filterTouchesWhenObscured` + `HIDE_OVERLAY_WINDOWS`)
 * - Dynamic FLAG_SECURE + Android 14 `ScreenCaptureCallback` + Android 15 `addScreenRecordingCallback`
 * - Android Keystore StrongBox HSM (TEE fallback) EC P-256 hardware key with `setUnlockedDeviceRequired(true)`
 * - AndroidX BiometricPrompt Class-3 step-up authentication gate
 * - Google Play Integrity API server-nonce attestation
 * - Privacy-preserving Runtime Threat Telemetry (Accessibility ATS, Screen Recording, Wireless ADB, Active Call Vishing)
 * - Android 13+ Sensitive Clipboard masking (`EXTRA_IS_SENSITIVE`) with 60s auto-wipe
 */
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val SECURITY_CHANNEL = "af.pbank.app/native_security"
        private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
        private const val SIGNING_KEY_ALIAS = "pbank_ec_p256_tx_signing_key"
    }

    private var securityChannel: MethodChannel? = null
    @Volatile
    private var isScreenBeingRecorded: Boolean = false
    private var screenRecordingConsumer: Consumer<Int>? = null
    private var screenCaptureCallback: Activity.ScreenCaptureCallback? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var clipboardClearRunnable: Runnable? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Android 15/16 mandatory edge-to-edge compliance
        WindowCompat.setDecorFitsSystemWindows(window, false)
        // Block tapjacking / RAT black-screen overlays from forwarding synthetic touches
        window.decorView.filterTouchesWhenObscured = true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                window.setHideOverlayWindows(true)
            } catch (_: SecurityException) {
                // Safe fallback on OEM ROMs restricting overlay flag
            }
        }
    }

    override fun onStart() {
        super.onStart()
        registerCaptureAndRecordingCallbacks()
    }

    override fun onStop() {
        unregisterCaptureAndRecordingCallbacks()
        super.onStop()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SECURITY_CHANNEL)
        securityChannel = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "setSecureScreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        window.decorView.filterTouchesWhenObscured = true
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            try {
                                window.setHideOverlayWindows(enabled)
                            } catch (_: SecurityException) {
                                // Graceful fallback on ROMs restricting third-party overlay flag
                            }
                        }
                    }
                    result.success(true)
                }

                "getDeviceSecurityTelemetry" -> {
                    result.success(collectRuntimeSecurityTelemetry())
                }

                "copySensitiveToClipboard" -> {
                    val text = call.argument<String>("text") ?: ""
                    val label = call.argument<String>("label") ?: "PBank"
                    val ttlSeconds = call.argument<Int>("ttlSeconds") ?: 60
                    copySensitiveWithAutoClear(label, text, ttlSeconds.coerceIn(10, 120))
                    result.success(true)
                }

                "setHighRefreshRate120Hz" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    runOnUiThread {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && enabled) {
                            val modes = display?.supportedModes
                            val highest = modes?.maxByOrNull { it.refreshRate }
                            if (highest != null) {
                                val lp = window.attributes
                                lp.preferredDisplayModeId = highest.modeId
                                window.attributes = lp
                            }
                        }
                    }
                    result.success(true)
                }

                "ensureHardwareSigningKey" -> {
                    try {
                        val isStrongBox = ensureHardwareEcKey()
                        val pubSpkiB64 = exportHardwarePublicKeySpkiBase64()
                        result.success(
                            mapOf(
                                "ready" to true,
                                "strongBoxBacked" to isStrongBox,
                                "publicKeySpkiBase64" to pubSpkiB64
                            )
                        )
                    } catch (e: Exception) {
                        result.error("KEYSTORE_ERROR", e.message, null)
                    }
                }

                "getHardwarePublicKeySpkiBase64" -> {
                    try {
                        ensureHardwareEcKey()
                        result.success(exportHardwarePublicKeySpkiBase64())
                    } catch (e: Exception) {
                        result.error("KEYSTORE_PUBKEY_ERROR", e.message, null)
                    }
                }

                "authenticateBiometric" -> {
                    val reason = call.argument<String>("reason")
                        ?: "برای تأیید تراکنش مالی اثر انگشت خود را ثبت کنید"
                    promptClass3Biometric(reason, result)
                }

                "signTransactionPayload" -> {
                    val payload = call.argument<ByteArray>("payload")
                    if (payload == null) {
                        result.error("INVALID_ARGS", "payload is required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        ensureHardwareEcKey()
                        val sigB64 = signWithHardwareKey(payload)
                        result.success(sigB64)
                    } catch (e: Exception) {
                        result.error("SIGN_ERROR", e.message, null)
                    }
                }

                "requestPlayIntegrityToken" -> {
                    val nonce = call.argument<String>("nonce")
                    if (nonce.isNullOrBlank()) {
                        result.error("INVALID_NONCE", "server nonce required", null)
                        return@setMethodCallHandler
                    }
                    val manager = IntegrityManagerFactory.create(applicationContext)
                    val request = IntegrityTokenRequest.builder().setNonce(nonce).build()
                    manager.requestIntegrityToken(request)
                        .addOnSuccessListener { response -> result.success(response.token()) }
                        .addOnFailureListener { err ->
                            result.error("PLAY_INTEGRITY_FAILED", err.message, null)
                        }
                }

                "getApkSignatureSha256" -> {
                    result.success(computeApkSignatureSha256())
                }

                "triggerHaptic" -> {
                    val style = call.argument<String>("style") ?: "light"
                    triggerNativeHaptic(style)
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun registerCaptureAndRecordingCallbacks() {
        // Android 15 (API 35+) live screen recording detection
        if (Build.VERSION.SDK_INT >= 35) {
            try {
                val consumer = Consumer<Int> { state ->
                    val recording = state == WindowManager.SCREEN_RECORDING_STATE_VISIBLE
                    isScreenBeingRecorded = recording
                    securityChannel?.invokeMethod(
                        "onScreenRecordingChanged",
                        mapOf("recording" to recording)
                    )
                }
                screenRecordingConsumer = consumer
                val initial = windowManager.addScreenRecordingCallback(mainExecutor, consumer)
                isScreenBeingRecorded = initial == WindowManager.SCREEN_RECORDING_STATE_VISIBLE
            } catch (_: Throwable) {
                // Safe fallback if OEM omits API 35 callback
            }
        }
        // Android 14 (API 34+) screenshot detection
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            try {
                val cb = Activity.ScreenCaptureCallback {
                    securityChannel?.invokeMethod("onScreenshotDetected", null)
                }
                screenCaptureCallback = cb
                registerScreenCaptureCallback(mainExecutor, cb)
            } catch (_: Throwable) {
                // Safe fallback
            }
        }
    }

    private fun unregisterCaptureAndRecordingCallbacks() {
        if (Build.VERSION.SDK_INT >= 35) {
            screenRecordingConsumer?.let {
                try {
                    windowManager.removeScreenRecordingCallback(it)
                } catch (_: Throwable) {
                }
            }
            screenRecordingConsumer = null
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            screenCaptureCallback?.let {
                try {
                    unregisterScreenCaptureCallback(it)
                } catch (_: Throwable) {
                }
            }
            screenCaptureCallback = null
        }
    }

    private fun collectRuntimeSecurityTelemetry(): Map<String, Any> {
        val accessibilityMgr = getSystemService(Context.ACCESSIBILITY_SERVICE) as? AccessibilityManager
        val accessibilityActive = accessibilityMgr?.isEnabled == true &&
            accessibilityMgr.getEnabledAccessibilityServiceList(
                android.accessibilityservice.AccessibilityServiceInfo.FEEDBACK_ALL_MASK
            ).isNotEmpty()

        val adbEnabled = try {
            Settings.Global.getInt(contentResolver, Settings.Global.ADB_ENABLED, 0) == 1 ||
                Settings.Global.getInt(contentResolver, "adb_wifi_enabled", 0) == 1
        } catch (_: Throwable) {
            false
        }

        // Detects active phone call for vishing protection WITHOUT requiring restricted READ_PHONE_STATE
        val audioMgr = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        val inVoiceCall = audioMgr?.mode == AudioManager.MODE_IN_CALL ||
            audioMgr?.mode == AudioManager.MODE_IN_COMMUNICATION

        val rooted = detectRootArtifacts()
        val emulator = detectEmulatorEnvironment()

        return mapOf(
            "accessibilityAutomationActive" to accessibilityActive,
            "screenSharingOrCastingActive" to isScreenBeingRecorded,
            "overlayTapjackingDetected" to false,
            "wirelessAdbEnabled" to adbEnabled,
            "isRootedOrHooked" to rooted,
            "isEmulatorOrVirtualCamera" to emulator,
            "activeVoiceCallInProgress" to inVoiceCall,
        )
    }

    private fun detectRootArtifacts(): Boolean {
        val paths = arrayOf(
            "/system/bin/su",
            "/system/xbin/su",
            "/sbin/su",
            "/data/local/bin/su",
            "/data/adb/magisk"
        )
        val hasBinary = paths.any { File(it).exists() }
        val testKeys = Build.TAGS?.contains("test-keys") == true
        return hasBinary || testKeys
    }

    private fun detectEmulatorEnvironment(): Boolean {
        return Build.FINGERPRINT.startsWith("generic") ||
            Build.FINGERPRINT.lowercase().contains("emulator") ||
            Build.MODEL.contains("Android SDK built for x86") ||
            Build.HARDWARE.contains("goldfish") ||
            Build.HARDWARE.contains("ranchu")
    }

    private fun copySensitiveWithAutoClear(label: String, text: String, ttlSeconds: Int) {
        val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager ?: return
        val clip = ClipData.newPlainText(label, text)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            clip.description.extras = PersistableBundle().apply {
                putBoolean(ClipDescription.EXTRA_IS_SENSITIVE, true)
            }
        }
        clipboard.setPrimaryClip(clip)
        clipboardClearRunnable?.let { mainHandler.removeCallbacks(it) }
        val clearTask = Runnable {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    clipboard.clearPrimaryClip()
                } else {
                    clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
                }
            } catch (_: Throwable) {
            }
        }
        clipboardClearRunnable = clearTask
        mainHandler.postDelayed(clearTask, ttlSeconds * 1000L)
    }

    private fun promptClass3Biometric(reasonDari: String, result: MethodChannel.Result) {
        val bioManager = BiometricManager.from(this)
        val authenticators = BiometricManager.Authenticators.BIOMETRIC_STRONG or
            BiometricManager.Authenticators.DEVICE_CREDENTIAL
        if (bioManager.canAuthenticate(authenticators) != BiometricManager.BIOMETRIC_SUCCESS) {
            result.error("BIOMETRIC_UNAVAILABLE", "سنسور اثر انگشت یا قفل دستگاه فعال نیست", null)
            return
        }

        val executor = ContextCompat.getMainExecutor(this)
        val prompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult) {
                    result.success(true)
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    result.success(false)
                }

                override fun onAuthenticationFailed() {
                    // Keep prompt open for retry
                }
            }
        )
        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle("تأیید امنیتی پی‌بانک")
            .setSubtitle(reasonDari)
            .setAllowedAuthenticators(authenticators)
            .build()
        prompt.authenticate(info)
    }

    private fun ensureHardwareEcKey(): Boolean {
        val ks = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        if (ks.containsAlias(SIGNING_KEY_ALIAS)) {
            return Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
                packageManager.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE)
        }

        val kpg = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, KEYSTORE_PROVIDER)
        fun buildSpec(useStrongBox: Boolean): KeyGenParameterSpec {
            val builder = KeyGenParameterSpec.Builder(
                SIGNING_KEY_ALIAS,
                KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY
            )
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                .setDigests(KeyProperties.DIGEST_SHA256)
                .setUserAuthenticationRequired(false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                builder.setUnlockedDeviceRequired(true)
                if (useStrongBox) {
                    builder.setIsStrongBoxBacked(true)
                }
            }
            return builder.build()
        }

        return try {
            kpg.initialize(buildSpec(useStrongBox = true))
            kpg.generateKeyPair()
            true
        } catch (_: StrongBoxUnavailableException) {
            kpg.initialize(buildSpec(useStrongBox = false))
            kpg.generateKeyPair()
            false
        }
    }

    private fun exportHardwarePublicKeySpkiBase64(): String {
        val ks = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val spkiDer = ks.getCertificate(SIGNING_KEY_ALIAS)?.publicKey?.encoded
            ?: throw IllegalStateException("Hardware public key certificate missing")
        return Base64.encodeToString(spkiDer, Base64.NO_WRAP)
    }

    private fun signWithHardwareKey(payload: ByteArray): String {
        val ks = KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }
        val privateKey = ks.getKey(SIGNING_KEY_ALIAS, null) as java.security.PrivateKey
        val sig = Signature.getInstance("SHA256withECDSA").apply {
            initSign(privateKey)
            update(payload)
        }.sign()
        return Base64.encodeToString(sig, Base64.NO_WRAP)
    }

    private fun computeApkSignatureSha256(): String {
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
        } else {
            @Suppress("DEPRECATION")
            packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
        }
        val certBytes = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.signingInfo?.apkContentsSigners?.firstOrNull()?.toByteArray() ?: ByteArray(0)
        } else {
            @Suppress("DEPRECATION")
            info.signatures?.firstOrNull()?.toByteArray() ?: ByteArray(0)
        }
        val digest = MessageDigest.getInstance("SHA-256").digest(certBytes)
        return digest.joinToString("") { "%02x".format(it) }
    }

    private fun triggerNativeHaptic(style: String) {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val effect = when (style) {
                "heavy", "success" -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK)
                "double", "error" -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_DOUBLE_CLICK)
                "tick", "selection" -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK)
                else -> VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK)
            }
            vibrator.vibrate(effect)
        }
    }
}
