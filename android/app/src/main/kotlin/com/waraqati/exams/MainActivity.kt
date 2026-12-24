package com.waraqati.exams

import android.accounts.AccountManager
import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var waiting: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "waraqati/accounts")
            .setMethodCallHandler { call, result ->
                if (call.method == "choose") choose(result) else result.notImplemented()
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
