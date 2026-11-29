import CryptoKit
import DeviceCheck
import Flutter
import Security
import UIKit

/// PBank Native iOS Security Host:
/// - PT_DENY_ATTACH anti-debugger on launch (release builds)
/// - iOS Secure Enclave EC P-256 hardware transaction signing (`kSecAttrTokenIDSecureEnclave`)
/// - Apple App Attest (`DCAppAttestService`) server-challenge attestation
/// - Hidden secure UITextField screenshot shield + Gaussian privacy blur in App Switcher
/// - UIImpactFeedbackGenerator / UISelectionFeedbackGenerator / UINotificationFeedbackGenerator
@main
@objc class AppDelegate: FlutterAppDelegate {
    private let securityChannelName = "af.pbank.app/native_security"
    private let enclaveKeyTag = "af.pbank.app.secure_enclave.ec_p256"
    private var privacyBlurView: UIVisualEffectView?
    private var secureField: UITextField?

    override func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        #if !DEBUG
        denyDebuggerAttach()
        #endif

        GeneratedPluginRegistrant.register(with: self)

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
                        _ = try self.loadOrCreateSecureEnclaveKey()
                        result(["ready": true, "secureEnclave": true])
                    } catch {
                        result(FlutterError(code: "ENCLAVE_ERROR", message: error.localizedDescription, details: nil))
                    }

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

    private func toggleScreenshotShield(enabled: Bool) {
        guard let win = window else { return }
        if enabled {
            if secureField == nil {
                let field = UITextField()
                field.isSecureTextEntry = true
                win.addSubview(field)
                field.layer.superlayer?.addSublayer(win.layer)
                field.layer.sublayers?.last?.addSublayer(win.layer)
                secureField = field
            }
            secureField?.isSecureTextEntry = true
        } else {
            secureField?.isSecureTextEntry = false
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
            [.privateKeyUsage, .biometryCurrentSet],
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
        service.generateKey { keyId, err in
            if let err {
                result(FlutterError(code: "ATTEST_KEY_ERR", message: err.localizedDescription, details: nil))
                return
            }
            guard let keyId else { return }
            service.attestKey(keyId, clientDataHash: clientHash) { attestation, attestErr in
                if let attestErr {
                    result(FlutterError(code: "ATTEST_ERR", message: attestErr.localizedDescription, details: nil))
                    return
                }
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
        case "selection":
            UISelectionFeedbackGenerator().selectionChanged()
        case "heavy":
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        default:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }
}
