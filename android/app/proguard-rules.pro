# Keep Flutter embedding and notification receiver classes under R8 minification.
-keep class io.flutter.embedding.** { *; }
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-dontwarn java.lang.invoke.StringConcatFactory

# Flutter references Play Core deferred components optionally; RupeeRise does not use them.
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
