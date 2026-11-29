import 'dart:async';

import 'package:flutter/widgets.dart';

import 'native_security_bridge.dart';

/// Enforces Android `FLAG_SECURE` and iOS hidden secure `UITextField` screenshot shield
/// for the exact lifecycle of sensitive banking screens (OTP, PIN, Card PAN/CVV, e-Tazkira KYC).
class SecureScreenGuard extends StatefulWidget {
  const SecureScreenGuard({super.key, required this.child});

  final Widget child;

  @override
  State<SecureScreenGuard> createState() => _SecureScreenGuardState();
}

class _SecureScreenGuardState extends State<SecureScreenGuard> {
  @override
  void initState() {
    super.initState();
    unawaited(NativeSecurityBridge.instance.setSecureScreen(true));
  }

  @override
  void dispose() {
    unawaited(NativeSecurityBridge.instance.setSecureScreen(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
