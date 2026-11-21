# Project-specific R8 rules.
# Keep Flutter plugin entry points and Android components that are discovered by
# reflection or registered by the Flutter engine.
-keep class io.flutter.** { *; }
-keep class com.example.android_wifi_scanner.** { *; }
-dontwarn io.flutter.**
