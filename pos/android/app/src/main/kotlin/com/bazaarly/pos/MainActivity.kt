package com.bazaarly.pos

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    private companion object {
        const val PRINTER_CHANNEL = "bazaarly/printer"
        const val BLUETOOTH_PERMISSION_CODE = 4821
        const val OPEN_DOCUMENT_CODE = 4822
        const val EXPORT_DIR = "Bazaarly"
    }

    private var pendingOpenResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRINTER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestBluetoothPermission" -> requestBluetoothPermission(result)
                "saveToDownloads" -> saveToDownloads(call.argument<String>("fileName") ?: "bazaarly.json", call.argument<ByteArray>("bytes") ?: ByteArray(0), call.argument<String>("mimeType") ?: "application/json", result)
                "openDocument" -> openDocument(call.argument<List<String>>("mimeTypes") ?: listOf("*/*"), result)
                "openWhatsApp" -> openWhatsApp(call.argument<String>("phone") ?: "", call.argument<String>("text") ?: "", result)
                else -> result.notImplemented()
            }
        }
    }

    private fun saveToDownloads(fileName: String, bytes: ByteArray, mimeType: String, result: MethodChannel.Result) {
        Thread {
            try {
                writeToDownloads(fileName, bytes, mimeType)
                runOnUiThread { result.success(Environment.DIRECTORY_DOWNLOADS + "/" + EXPORT_DIR + "/" + fileName) }
            } catch (error: Exception) {
                runOnUiThread { result.error("save_failed", error.message, null) }
            }
        }.start()
    }

    private fun writeToDownloads(fileName: String, bytes: ByteArray, mimeType: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            val folder = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS), EXPORT_DIR)
            folder.mkdirs()
            File(folder, fileName).writeBytes(bytes)
            return
        }
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, mimeType)
            put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/" + EXPORT_DIR)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: throw IllegalStateException("No download folder")
        try {
            val stream = contentResolver.openOutputStream(uri) ?: throw IllegalStateException("Download folder is not writable")
            stream.use { it.write(bytes) }
            contentResolver.update(uri, ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }, null, null)
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            throw error
        }
    }

    private fun openDocument(mimeTypes: List<String>, result: MethodChannel.Result) {
        if (pendingOpenResult != null) {
            result.error("busy", "A file picker is already open", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = if (mimeTypes.size == 1) mimeTypes[0] else "*/*"
            if (mimeTypes.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes.toTypedArray())
        }
        pendingOpenResult = result
        try {
            startActivityForResult(intent, OPEN_DOCUMENT_CODE)
        } catch (error: ActivityNotFoundException) {
            pendingOpenResult = null
            result.error("no_picker", error.message, null)
        }
    }

    private fun readDocument(uri: Uri, result: MethodChannel.Result) {
        Thread {
            try {
                val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                runOnUiThread { result.success(bytes) }
            } catch (error: Exception) {
                runOnUiThread { result.error("read_failed", error.message, null) }
            }
        }.start()
    }

    private fun openWhatsApp(phone: String, text: String, result: MethodChannel.Result) {
        val uri = Uri.parse("https://wa.me/" + phone + "?text=" + Uri.encode(text))
        try {
            startActivity(Intent(Intent.ACTION_VIEW, uri))
            result.success(true)
        } catch (error: ActivityNotFoundException) {
            result.success(false)
        }
    }

    private fun requestBluetoothPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            result.success(true)
            return
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.success(false)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.BLUETOOTH_CONNECT), BLUETOOTH_PERMISSION_CODE)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != OPEN_DOCUMENT_CODE) return
        val result = pendingOpenResult ?: return
        pendingOpenResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        readDocument(uri, result)
    }

    override fun onDestroy() {
        pendingOpenResult?.success(null)
        pendingOpenResult = null
        pendingPermissionResult?.success(false)
        pendingPermissionResult = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != BLUETOOTH_PERMISSION_CODE) return
        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        result.success(grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
    }
}
