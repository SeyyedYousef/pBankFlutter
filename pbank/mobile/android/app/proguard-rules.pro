# PBank R8 Full Mode Obfuscation & Binary Hardening Rules (Android 15/16)
-repackageclasses 'af.pbank.internal'
-allowaccessmodification
-optimizationpasses 5

# Strip debug/verbose/info/warning logs and Kotlin parameter-name metadata from release DEX
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
    public static int w(...);
}
-assumenosideeffects class kotlin.jvm.internal.Intrinsics {
    public static void checkNotNullParameter(java.lang.Object, java.lang.String);
    public static void checkNotNullExpressionValue(java.lang.Object, java.lang.String);
}

# Preserve Flutter engine, BiometricPrompt & Play Integrity entrypoints
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class af.pbank.app.MainActivity { *; }
-keep class com.google.android.play.core.integrity.** { *; }
-keep class androidx.biometric.** { *; }
