import CryptoKit
import DeviceCheck
import Flutter
import LocalAuthentication
import Security
import UIKit

/// PBank Native iOS Security Host:
/// - PT_DENY_ATTACH anti-debugger on launch (release builds)
/// - iOS Secure Enclave EC P-256 hardware key generation, X.509 SPKI DER export & signing
/// - LocalAuthentication FaceID / TouchID biometric step-up verification
/// - Persistent Apple App Attest (`DCAppAttestService`) server-challenge attestation
/// - Cycle-free screen capture / recording shield (`UIScreen.capturedDidChangeNotification`) + App Switcher blur
/// - Native CoreHaptics / UIImpactFeedbackGenerator tactile feedback
@main
@objc class AppDelegate: FlutterAppDelegate {
    private let securityChannelName = "af.pbank.app/native_security"
    private let enclaveKeyTag = "af.pbank.app.secure_enclave.ec_p256"
    private let appAttestKeyDefaultsId = "af.pbank.app.app_attest.key_id"
    private var privacyBlurView: UIVisualEffectView?
    private var captureShieldView: UIView?
    private var secureScreenActive: Bool = false

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if !DEBUG
        denyDebuggerAttach()
        #endif

        GeneratedPluginRegistrant.register(with: self)

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenCaptureChanged),
            name: UIScreen.capturedDidChangeNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUserScreenshotTaken),
            name: UIApplication.userDidTakeScreenshotNotification,
            object: nil
        )

        if let controller = window?.rootViewController as? FlutterViewController {
            let channel = FlutterMethodChannel(
                name: securityChannelName,
                binaryMessenger: controller.binaryMessenger
            )
            channel.setMethodCallHandler { [weak self] call, result in
                guard let self else { return }
                switch call.method {
                case "setSecureScreen":
                    let args = call.arguments as? [String: Any]
                    let enabled = args?["enabled"] as? Bool ?? true
                    self.toggleScreenshotShield(enabled: enabled)
                    result(true)

                case "ensureHardwareSigningKey":
                    do {
                        let key = try self.loadOrCreateSecureEnclaveKey()
                        let pubSpkiB64 = try self.exportSpkiBase64(from: key)
                        result([
                            "ready": true,
                            "secureEnclave": true,
                            "biometricDomainChanged": self.hasBiometricEnrollmentChanged(),
                            "publicKeySpkiBase64": pubSpkiB64,
                        ])
                    } catch {
                        result(FlutterError(code: "ENCLAVE_ERROR", message: error.localizedDescription, details: nil))
                    }

                case "getHardwarePublicKeySpkiBase64":
                    do {
                        let key = try self.loadOrCreateSecureEnclaveKey()
                        result(try self.exportSpkiBase64(from: key))
                    } catch {
                        result(FlutterError(code: "ENCLAVE_PUBKEY_ERROR", message: error.localizedDescription, details: nil))
                    }

                case "authenticateBiometric":
                    let args = call.arguments as? [String: Any]
                    let reason = args?["reason"] as? String ?? "تأیید هویت بیومتریک برای تراکنش پی‌بانک"
                    self.authenticateFaceOrTouchId(reason: reason, result: result)

                case "signTransactionPayload":
                    guard let args = call.arguments as? [String: Any],
                          let typedData = args["payload"] as? FlutterStandardTypedData else {
                        result(FlutterError(code: "INVALID_ARGS", message: "payload required", details: nil))
                        return
                    }
                    do {
                        let sigBase64 = try self.signPayloadWithSecureEnclave(typedData.data)
                        result(sigBase64)
                    } catch {
                        result(FlutterError(code: "SIGN_ERROR", message: error.localizedDescription, details: nil))
                    }

                case "requestAppAttest":
                    guard let args = call.arguments as? [String: Any],
                          let challenge = args["nonce"] as? String else {
                        result(FlutterError(code: "INVALID_NONCE", message: "nonce required", details: nil))
                        return
                    }
                    self.performAppAttest(challenge: challenge, result: result)

                case "triggerHaptic":
                    let args = call.arguments as? [String: Any]
                    let style = args?["style"] as? String ?? "light"
                    self.triggerNativeHaptic(style: style)
                    result(true)

                default:
                    result(FlutterMethodNotImplemented)
                }
            }
        }

        return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }

    override func applicationWillResignActive(_ application: UIApplication) {
        super.applicationWillResignActive(application)
        guard let win = window, privacyBlurView == nil else { return }
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        blur.frame = win.bounds
        blur.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        win.addSubview(blur)
        privacyBlurView = blur
    }

    override func applicationDidBecomeActive(_ application: UIApplication) {
        super.applicationDidBecomeActive(application)
        privacyBlurView?.removeFromSuperview()
        privacyBlurView = nil
        updateScreenRecordingOverlay()
    }

    @objc private func handleScreenCaptureChanged() {
        updateScreenRecordingOverlay()
    }

    @objc private func handleUserScreenshotTaken() {
        // Tactile warning when screenshot attempt occurs on sensitive financial surface
        if secureScreenActive {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    private func hasBiometricEnrollmentChanged() -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error),
              let domainState = context.evaluatedPolicyDomainState else {
            return false
        }
        let defaultsKey = "af.pbank.app.biometric_domain_state_sha256"
        let currentHash = SHA256.hash(data: domainState).compactMap { String(format: "%02x", $0) }.joined()
        guard let previousHash = UserDefaults.standard.string(forKey: defaultsKey) else {
            UserDefaults.standard.set(currentHash, forKey: defaultsKey)
            return false
        }
        if previousHash != currentHash {
            UserDefaults.standard.set(currentHash, forKey: defaultsKey)
            return true
        }
        return false
    }

    private func toggleScreenshotShield(enabled: Bool) {
        secureScreenActive = enabled
        updateScreenRecordingOverlay()
    }

    private func updateScreenRecordingOverlay() {
        guard let win = window else { return }
        let shouldBlock = secureScreenActive && UIScreen.main.isCaptured
        if shouldBlock {
            if captureShieldView == nil {
                let shield = UIView(frame: win.bounds)
                shield.backgroundColor = UIColor(red: 0.043, green: 0.051, blue: 0.047, alpha: 1.0)
                shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
                win.addSubview(shield)
                captureShieldView = shield
            }
        } else {
            captureShieldView?.removeFromSuperview()
            captureShieldView = nil
        }
    }

    private func authenticateFaceOrTouchId(reason: String, result: @escaping FlutterResult) {
        let context = LAContext()
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &authError) else {
            result(false)
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            DispatchQueue.main.async {
                result(success)
            }
        }
    }

    private func denyDebuggerAttach() {
        typealias PtraceType = @convention(c) (CInt, pid_t, CInt, CInt) -> CInt
        let handle = dlopen(nil, RTLD_NOW)
        defer { dlclose(handle) }
        if let sym = dlsym(handle, "ptrace") {
            let ptraceFn = unsafeBitCast(sym, to: PtraceType.self)
            _ = ptraceFn(31, 0, 0, 0) // PT_DENY_ATTACH
        }
    }

    private func loadOrCreateSecureEnclaveKey() throws -> SecKey {
        let tagData = enclaveKeyTag.data(using: .utf8)!
        let query: [String: Any] = [
            kSecClass as String: kSecClassKey,
            kSecAttrApplicationTag as String: tagData,
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecReturnRef as String: true,
        ]
        var item: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let key = item {
            return (key as! SecKey)
        }

        var error: Unmanaged<CFError>?
        guard let access = SecAccessControlCreateWithFlags(
            kCFAllocatorDefault,
            kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage],
            &error
        ) else {
            throw error!.takeRetainedValue() as Error
        }

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
            kSecAttrTokenID as String: kSecAttrTokenIDSecureEnclave,
            kSecPrivateKeyAttrs as String: [
                kSecAttrIsPermanent as String: true,
                kSecAttrApplicationTag as String: tagData,
                kSecAttrAccessControl as String: access,
            ],
        ]
        guard let key = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            throw error!.takeRetainedValue() as Error
        }
        return key
    }

    /// Exports Secure Enclave uncompressed ANSI X9.63 public point wrapped in standard RFC 5480 P-256 SPKI DER.
    private func exportSpkiBase64(from privateKey: SecKey) throws -> String {
        guard let pubKey = SecKeyCopyPublicKey(privateKey) else {
            throw NSError(domain: "af.pbank.enclave", code: -1, userInfo: [NSLocalizedDescriptionKey: "Public key unavailable"])
        }
        var error: Unmanaged<CFError>?
        guard let rawPoint = SecKeyCopyExternalRepresentation(pubKey, &error) as Data? else {
            throw error!.takeRetainedValue() as Error
        }
        // Standard ASN.1 SubjectPublicKeyInfo header for id-ecPublicKey + prime256v1 (26 bytes)
        let spkiHeader: [UInt8] = [
            0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01,
            0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00,
        ]
        var spki = Data(spkiHeader)
        spki.append(rawPoint)
        return spki.base64EncodedString()
    }

    private func signPayloadWithSecureEnclave(_ payload: Data) throws -> String {
        let key = try loadOrCreateSecureEnclaveKey()
        var error: Unmanaged<CFError>?
        guard let sig = SecKeyCreateSignature(
            key,
            .ecdsaSignatureMessageX962SHA256,
            payload as CFData,
            &error
        ) as Data? else {
            throw error!.takeRetainedValue() as Error
        }
        return sig.base64EncodedString()
    }

    private func performAppAttest(challenge: String, result: @escaping FlutterResult) {
        let service = DCAppAttestService.shared
        guard service.isSupported else {
            result(FlutterError(code: "UNSUPPORTED", message: "App Attest unsupported", details: nil))
            return
        }
        let clientHash = Data(SHA256.hash(data: Data(challenge.utf8)))
        if let savedKeyId = UserDefaults.standard.string(forKey: appAttestKeyDefaultsId) {
            service.generateAssertion(savedKeyId, clientDataHash: clientHash) { assertion, err in
                if let err {
                    result(FlutterError(code: "ASSERTION_ERR", message: err.localizedDescription, details: nil))
                    return
                }
                result([
                    "keyId": savedKeyId,
                    "attestationBase64": assertion?.base64EncodedString() ?? "",
                ])
            }
            return
        }

        service.generateKey { [weak self] keyId, err in
            if let err {
                result(FlutterError(code: "ATTEST_KEY_ERR", message: err.localizedDescription, details: nil))
                return
            }
            guard let self, let keyId else { return }
            service.attestKey(keyId, clientDataHash: clientHash) { attestation, attestErr in
                if let attestErr {
                    result(FlutterError(code: "ATTEST_ERR", message: attestErr.localizedDescription, details: nil))
                    return
                }
                UserDefaults.standard.set(keyId, forKey: self.appAttestKeyDefaultsId)
                result([
                    "keyId": keyId,
                    "attestationBase64": attestation?.base64EncodedString() ?? "",
                ])
            }
        }
    }

    private func triggerNativeHaptic(style: String) {
        switch style {
        case "success":
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "error":
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        case "warning":
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "selection", "tick":
            UISelectionFeedbackGenerator().selectionChanged()
        case "heavy":
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case "medium":
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        default:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}
