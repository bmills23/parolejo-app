package com.bryanmills.parolejo

import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ageCheck = AgeCheck { AgeSignalsManagerFactory.create(applicationContext) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AGE_CHECK_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Android leaves this folder out of backups.
                    "folder" -> result.success(noBackupFilesDir.path)
                    "ask" -> ageCheck.ask(this) { result.success(it) }
                    else -> result.notImplemented()
                }
            }
    }

    private companion object {
        const val AGE_CHECK_CHANNEL = "com.bryanmills.parolejo/age_check"
    }
}
