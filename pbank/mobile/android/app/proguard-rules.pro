# PBank R8 Full Mode Obfuscation & Binary Hardening Rules
-repackageclasses 'af.pbank.internal'
-allowaccessmodification
-optimizationpasses 5

# Strip all Android debug/verbose log calls from release DEX bytecode
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}

# Preserve Flutter engine & Play Integrity entrypoints
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class af.pbank.app.MainActivity { *; }
-keep class com.google.android.play.core.integrity.** { *; }
