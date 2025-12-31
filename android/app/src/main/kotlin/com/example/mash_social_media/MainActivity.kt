// File: android/app/src/main/kotlin/com/lavalite/mash_social_media/MainActivity.kt

package com.lavalite.mash_social_media

import android.content.ContentValues
import android.content.Intent
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity: FlutterActivity() {
    // Legacy media scanner channel
    private val MEDIA_SCANNER_CHANNEL = "com.lavalite.mash_social_media/media_scanner"
    
    // ✅ NEW: MediaStore channel (Google Play compliant)
    private val MEDIASTORE_CHANNEL = "com.lavalite.mash_social_media/mediastore"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AudioStoryPlugin.registerWith(flutterEngine, this)
        
        // Legacy media scanner channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_SCANNER_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "scanFile") {
                    val filePath = call.argument<String>("path")
                    if (filePath != null) {
                        scanFile(filePath, result)
                    } else {
                        result.error("INVALID_ARGUMENT", "File path is null", null)
                    }
                } else {
                    result.notImplemented()
                }
            }
        
        // ✅ NEW: MediaStore channel (Google Play compliant)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIASTORE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveVideoToMediaStore" -> {
                        try {
                            val filePath = call.argument<String>("filePath")
                                ?: throw IllegalArgumentException("filePath required")
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName required")
                            val mimeType = call.argument<String>("mimeType") ?: "video/mp4"
                            
                            val savedPath = saveVideoToMediaStore(filePath, fileName, mimeType)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_VIDEO_ERROR", e.message, null)
                        }
                    }
                    
                    "saveImageToMediaStore" -> {
                        try {
                            val filePath = call.argument<String>("filePath")
                                ?: throw IllegalArgumentException("filePath required")
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName required")
                            val mimeType = call.argument<String>("mimeType") ?: "image/jpeg"
                            
                            val savedPath = saveImageToMediaStore(filePath, fileName, mimeType)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_IMAGE_ERROR", e.message, null)
                        }
                    }
                    
                    "saveAudioToMediaStore" -> {
                        try {
                            val filePath = call.argument<String>("filePath")
                                ?: throw IllegalArgumentException("filePath required")
                            val fileName = call.argument<String>("fileName")
                                ?: throw IllegalArgumentException("fileName required")
                            val mimeType = call.argument<String>("mimeType") ?: "audio/mpeg"
                            
                            val savedPath = saveAudioToMediaStore(filePath, fileName, mimeType)
                            result.success(savedPath)
                        } catch (e: Exception) {
                            result.error("SAVE_AUDIO_ERROR", e.message, null)
                        }
                    }
                    
                    else -> {
                        result.notImplemented()
                    }
                }
            }
    }

    // Legacy media scanner method
    private fun scanFile(filePath: String, result: MethodChannel.Result) {
        try {
            MediaScannerConnection.scanFile(
                applicationContext,
                arrayOf(filePath),
                null
            ) { path, uri ->
                println("✅ Media scanned: $path -> $uri")
            }

            val mediaScanIntent = Intent(Intent.ACTION_MEDIA_SCANNER_SCAN_FILE)
            mediaScanIntent.data = Uri.parse("file://$filePath")
            sendBroadcast(mediaScanIntent)

            result.success(true)
        } catch (e: Exception) {
            println("❌ Error scanning media: ${e.message}")
            result.error("SCAN_ERROR", e.message, null)
        }
    }

    // ✅ NEW: Save video using MediaStore API (Google Play Compliant)
    private fun saveVideoToMediaStore(filePath: String, fileName: String, mimeType: String): String {
        val file = File(filePath)
        if (!file.exists()) {
            throw IllegalArgumentException("File does not exist: $filePath")
        }

        val contentValues = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Video.Media.MIME_TYPE, mimeType)
            
            // ✅ For Android 10+ (API 29+), use MediaStore with relative path
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Video.Media.RELATIVE_PATH, Environment.DIRECTORY_MOVIES + "/Mash")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
        }

        val resolver = contentResolver
        val videoUri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, contentValues)
            ?: throw Exception("Failed to create MediaStore entry")

        try {
            resolver.openOutputStream(videoUri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            } ?: throw Exception("Failed to open output stream")

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.Video.Media.IS_PENDING, 0)
                resolver.update(videoUri, contentValues, null, null)
            }

            println("✅ Video saved via MediaStore: $videoUri")
            return videoUri.toString()
            
        } catch (e: Exception) {
            resolver.delete(videoUri, null, null)
            throw e
        }
    }

    // ✅ NEW: Save image using MediaStore API
    private fun saveImageToMediaStore(filePath: String, fileName: String, mimeType: String): String {
        val file = File(filePath)
        if (!file.exists()) {
            throw IllegalArgumentException("File does not exist: $filePath")
        }

        val contentValues = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Images.Media.MIME_TYPE, mimeType)
            
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Mash")
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
        }

        val resolver = contentResolver
        val imageUri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, contentValues)
            ?: throw Exception("Failed to create MediaStore entry")

        try {
            resolver.openOutputStream(imageUri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            } ?: throw Exception("Failed to open output stream")

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.Images.Media.IS_PENDING, 0)
                resolver.update(imageUri, contentValues, null, null)
            }

            return imageUri.toString()
            
        } catch (e: Exception) {
            resolver.delete(imageUri, null, null)
            throw e
        }
    }

    // ✅ NEW: Save audio using MediaStore API
    private fun saveAudioToMediaStore(filePath: String, fileName: String, mimeType: String): String {
        val file = File(filePath)
        if (!file.exists()) {
            throw IllegalArgumentException("File does not exist: $filePath")
        }

        val contentValues = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
            
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                put(MediaStore.Audio.Media.RELATIVE_PATH, Environment.DIRECTORY_MUSIC + "/Mash")
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
        }

        val resolver = contentResolver
        val audioUri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, contentValues)
            ?: throw Exception("Failed to create MediaStore entry")

        try {
            resolver.openOutputStream(audioUri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            } ?: throw Exception("Failed to open output stream")

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.Audio.Media.IS_PENDING, 0)
                resolver.update(audioUri, contentValues, null, null)
            }

            return audioUri.toString()
            
        } catch (e: Exception) {
            resolver.delete(audioUri, null, null)
            throw e
        }
    }
}