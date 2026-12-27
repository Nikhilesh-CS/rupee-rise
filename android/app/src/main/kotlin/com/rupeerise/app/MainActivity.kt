package com.rupeerise.app

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val INSTALLER_CHANNEL = "com.rupeerise.app/installer"
        private const val APK_MIME_TYPE = "application/vnd.android.package-archive"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            INSTALLER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "canInstallPackages" -> {
                    val allowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        packageManager.canRequestPackageInstalls()
                    } else {
                        true
                    }
                    result.success(allowed)
                }

                "openInstallPermissionSettings" -> {
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName"),
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SETTINGS_ERROR", "Unable to open install settings.", null)
                    }
                }

                "installApk" -> {
                    val rawPath = call.argument<String>("path")
                    if (rawPath.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Missing APK path.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val updatesDir = File(cacheDir, "updates").canonicalFile
                        val apkFile = File(rawPath).canonicalFile
                        val insideUpdates = apkFile.path.startsWith(updatesDir.path + File.separator)
                        if (!insideUpdates || !apkFile.exists() || !apkFile.name.endsWith(".apk")) {
                            result.error("UNSAFE_PATH", "APK path is not valid.", null)
                            return@setMethodCallHandler
                        }

                        val contentUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            apkFile,
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(contentUri, APK_MIME_TYPE)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", "Could not launch package installer.", null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }
}
