package com.waraqati.exams

import android.accounts.AccountManager
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "waraqati/accounts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "choose" -> choose(result)
                    "gmail" -> gmail(call, result)
                    else -> result.notImplemented()
                }
            }
    }

    // يفتح Gmail برسالة فيها الورقة. المدرس يختار المستلم ويرسل بنفسه.
    private fun gmail(call: MethodCall, result: MethodChannel.Result) {
        try {
            val folder = File(cacheDir, "share").apply { mkdirs() }
            val file = File(folder, call.argument<String>("name")!!)
            file.writeBytes(call.argument<ByteArray>("bytes")!!)
            val uri = FileProvider.getUriForFile(this, "$packageName.flutter.printing", file)
            val intent = Intent(Intent.ACTION_SEND).apply {
                type = "application/pdf"
                putExtra(Intent.EXTRA_STREAM, uri)
                putExtra(Intent.EXTRA_SUBJECT, call.argument<String>("subject"))
                putExtra(Intent.EXTRA_TEXT, call.argument<String>("body"))
                clipData = ClipData.newRawUri(null, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            try {
                startActivity(Intent(intent).setPackage("com.google.android.gm"))
            } catch (missing: ActivityNotFoundException) {
                startActivity(Intent.createChooser(intent, null))
            }
            result.success(null)
        } catch (error: Exception) {
            result.error("unavailable", error.message, null)
        }
    }

    // نافذة النظام لاختيار حساب. لا تحتاج صلاحية، ولا يصل التطبيق إلا ما اختير.
    private fun choose(result: MethodChannel.Result) {
        waiting?.success(null)
        waiting = result
        val intent = AccountManager.newChooseAccountIntent(
            null, null, arrayOf("com.google"), null, null, null, null,
        )
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, CHOOSE_ACCOUNT)
        } catch (error: Exception) {
            waiting = null
            result.error("unavailable", error.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != CHOOSE_ACCOUNT) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val name = if (resultCode == Activity.RESULT_OK) {
            data?.getStringExtra(AccountManager.KEY_ACCOUNT_NAME)
        } else {
            null
        }
        waiting?.success(name)
        waiting = null
    }

    private companion object {
        const val CHOOSE_ACCOUNT = 7301
    }
}
