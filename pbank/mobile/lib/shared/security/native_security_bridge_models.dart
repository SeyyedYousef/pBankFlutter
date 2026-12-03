class KycForensicsResult {
  const KycForensicsResult({
    required this.passed,
    required this.magicValid,
    required this.meanLuma,
    required this.laplacianVariance,
    required this.glareRatio,
    required this.edgeCoverageRatio,
    required this.failureFlags,
    required this.sha256Hex,
  });

  final bool passed;
  final bool magicValid;
  final double meanLuma;
  final double laplacianVariance;
  final double glareRatio;
  final double edgeCoverageRatio;
  final int failureFlags;
  final String sha256Hex;
}

class RaspSecurityStatus {
  const RaspSecurityStatus({
    required this.isCompromised,
    required this.debuggerDetected,
    required this.hookFrameworkDetected,
    required this.rootOrJailbreakDetected,
    required this.fridaPortDetected,
    required this.threatBitmask,
  });

  final bool isCompromised;
  final bool debuggerDetected;
  final bool hookFrameworkDetected;
  final bool rootOrJailbreakDetected;
  final bool fridaPortDetected;
  final int threatBitmask;

  bool get isClean => !isCompromised;
}
