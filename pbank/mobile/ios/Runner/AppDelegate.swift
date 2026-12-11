import CallKit
import CryptoKit
import DeviceCheck
import Flutter
import LocalAuthentication
import MachO
import Security
import UIKit

/// PBank Native iOS 18/26 Security Host:
/// - PT_DENY_ATTACH anti-debugger on launch (release builds)
/// - Fresh-install Keychain wipe preventing orphaned Secure Enclave tokens surviving reinstall
/// - iOS Secure Enclave EC P-256 hardware key generation, X.509 SPKI DER export & signing
/// - Hardware Keychain storage (zero sensitive secrets in UserDefaults)
/// - LocalAuthentication FaceID / TouchID biometric step-up verification & enrollment change detection
/// - Persistent Apple App Attest (`DCAppAttestService`) server-challenge attestation
/// - Live screen capture shield (`UIScreen.capturedDidChangeNotification`) + App Switcher blur
/// - Runtime Threat Telemetry (Screen Capture, Jailbreak/DYLD Injection, Active CallKit Voice Call Vishing)
/// - Local-only expiring UIPasteboard (`localOnly: true`, 60s TTL — blocks iCloud Universal Clipboard leaks)
@main
@objc class AppDelegate: FlutterAppDelegate {
    private let securityChannelName = "af.pbank.app/native_security"
    private let enclaveKeyTag = "af.pbank.app.secure_enclave.ec_p256"
    private let keychainService = "af.pbank.app.security.vault"
    private let appAttestKeyAccount = "app_attest_key_id"
    private let biometricDomainAccount = "biometric_domain_state_sha256"
    private let installMarkerKey = "af.pbank.app.has_launched_v2"
    private let callObserver = CXCallObserver()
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

        wipeOrphanedKeychainOnFreshInstall()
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

                case "getDeviceSecurityTelemetry":
                    result(self.collectRuntimeSecurityTelemetry())

                case "copySensitiveToClipboard":
                    let args = call.arguments as? [String: Any]
                    let text = args?["text"] as? String ?? ""
                    let ttl = min(max(args?["ttlSeconds"] as? Int ?? 60, 10), 120)
                    let expiry = Date().addingTimeInterval(TimeInterval(ttl))
                    UIPasteboard.general.setItems(
                        [[UIPasteboard.typeAutomatic: text]],
                        options: [
                            .expirationDate: expiry,
                            .localOnly: true,
                        ]
                    )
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
        if secureScreenActive {
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    private func wipeOrphanedKeychainOnFreshInstall() {
        if !UserDefaults.standard.bool(forKey: installMarkerKey) {
            let secQuery: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: keychainService,
            ]
            SecItemDelete(secQuery as CFDictionary)
            UserDefaults.standard.set(true, forKey: installMarkerKey)
        }
    }

    private func writeKeychainString(_ value: String, account: String) {
        guard let data = value.data(using: .utf8) else { return }
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(baseQuery as CFDictionary)
        var addQuery = baseQuery
        addQuery[kSecValueData as String] = data
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(addQuery as CFDictionary, nil)
    }

    private func readKeychainString(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func collectRuntimeSecurityTelemetry() -> [String: Any] {
        let screenCaptured = UIScreen.main.isCaptured
        let activeVoiceCall = callObserver.calls.contains { !$0.hasEnded }
        let jailbrokenOrHooked = detectJailbreakOrDyldInjection()
        #if targetEnvironment(simulator)
        let isSimulator = true
        #else
        let isSimulator = false
        #endif
        return [
            "accessibilityAutomationActive": false,
            "screenSharingOrCastingActive": screenCaptured,
            "overlayTapjackingDetected": false,
            "wirelessAdbEnabled": false,
            "isRootedOrHooked": jailbrokenOrHooked,
            "isEmulatorOrVirtualCamera": isSimulator,
            "activeVoiceCallInProgress": activeVoiceCall,
        ]
    }

    private func detectJailbreakOrDyldInjection() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        let suspiciousPaths = [
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/usr/sbin/sshd",
            "/bin/bash",
            "/etc/apt",
            "/private/var/lib/apt/",
            "/var/jb",
        ]
        if suspiciousPaths.contains(where: { FileManager.default.fileExists(atPath: $0) }) {
            return true
        }
        if getenv("DYLD_INSERT_LIBRARIES") != nil {
            return true
        }
        let imageCount = _dyld_image_count()
        for idx in 0..<imageCount {
            if let cName = _dyld_get_image_name(idx) {
                let name = String(cString: cName).lowercased()
                if name.contains("frida") || name.contains("substrate") || name.contains("cycript") {
                    return true
                }
            }
        }
        return false
        #endif
    }

    private func hasBiometricEnrollmentChanged() -> Bool {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error),
              let domainState = context.evaluatedPolicyDomainState else {
            return false
        }
        let currentHash = SHA256.hash(data: domainState).compactMap { String(format: "%02x", $0) }.joined()
        guard let previousHash = readKeychainString(account: biometricDomainAccount) else {
            writeKeychainString(currentHash, account: biometricDomainAccount)
            return false
        }
        if previousHash != currentHash {
            writeKeychainString(currentHash, account: biometricDomainAccount)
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
        if let savedKeyId = readKeychainString(account: appAttestKeyAccount) {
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
                self.writeKeychainString(keyId, account: self.appAttestKeyAccount)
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
