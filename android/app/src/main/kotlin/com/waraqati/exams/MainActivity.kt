package com.waraqati.exams

import android.accounts.AccountManager
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.os.CancellationSignal
import androidx.core.content.FileProvider
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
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
                    "google" -> google(call, result)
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

    // نافذة Google لاختيار حساب. يعيد رمز هوية مؤقتاً، ولا يصل التطبيق كلمة سر.
    private fun google(call: MethodCall, result: MethodChannel.Result) {
        val option = GetSignInWithGoogleOption.Builder(call.argument<String>("client")!!).build()
        val request = GetCredentialRequest.Builder().addCredentialOption(option).build()
        CredentialManager.create(this).getCredentialAsync(
            this,
            request,
            CancellationSignal(),
            mainExecutor(),
            object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                override fun onResult(response: GetCredentialResponse) {
                    val credential = response.credential
                    if (credential is CustomCredential &&
                        credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
                    ) {
                        try {
                            result.success(GoogleIdTokenCredential.createFrom(credential.data).idToken)
                        } catch (error: Exception) {
                            result.error("failed", error.message, null)
                        }
                    } else {
                        result.error("failed", credential.type, null)
                    }
                }

                override fun onError(error: GetCredentialException) {
                    val code = when (error) {
                        is GetCredentialCancellationException -> "cancelled"
                        is NoCredentialException -> "none"
                        else -> "failed"
                    }
                    result.error(code, "${error.type}: ${error.message}", null)
                }
            },
        )
    }

    private fun mainExecutor() = androidx.core.content.ContextCompat.getMainExecutor(this)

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
