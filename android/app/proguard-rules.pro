# Keep Flutter & release obfuscation safe rules here as plugins are added in later phases.
-keep class io.flutter.embedding.** { *; }
-dontwarn java.lang.invoke.StringConcatFactory
