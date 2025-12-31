// File: android/app/src/main/kotlin/com/lavalite/mash_social_media/MediaStoreHelper.kt

package com.lavalite.mash_social_media

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.io.FileInputStream

/**
 * ✅ GOOGLE PLAY COMPLIANT: Uses MediaStore API to save media files
 * This replaces direct file system access and satisfies Google Play requirements
 */
class MediaStoreHelper(private val context: Context) {

    /**
     * Save video to MediaStore (Downloads/Movies folder)
     * ✅ This is the COMPLIANT way to save videos on Android 10+
     */
    fun saveVideoToMediaStore(filePath: String, fileName: String, mimeType: String): String {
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

        // Insert into MediaStore
        val resolver = context.contentResolver
        val videoUri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, contentValues)
            ?: throw Exception("Failed to create MediaStore entry")

        try {
            // Copy file to MediaStore
            resolver.openOutputStream(videoUri)?.use { outputStream ->
                FileInputStream(file).use { inputStream ->
                    inputStream.copyTo(outputStream)
                }
            } ?: throw Exception("Failed to open output stream")

            // Mark as complete
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                contentValues.clear()
                contentValues.put(MediaStore.Video.Media.IS_PENDING, 0)
                resolver.update(videoUri, contentValues, null, null)
            }

            return videoUri.toString()
            
        } catch (e: Exception) {
            // Clean up on failure
            resolver.delete(videoUri, null, null)
            throw e
        }
    }

    /**
     * Save image to MediaStore (Pictures/Mash folder)
     * ✅ COMPLIANT with Google Play requirements
     */
    fun saveImageToMediaStore(filePath: String, fileName: String, mimeType: String): String {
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

        val resolver = context.contentResolver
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

    /**
     * Save audio to MediaStore (Music/Mash folder)
     * ✅ COMPLIANT with Google Play requirements
     */
    fun saveAudioToMediaStore(filePath: String, fileName: String, mimeType: String): String {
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

        val resolver = context.contentResolver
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