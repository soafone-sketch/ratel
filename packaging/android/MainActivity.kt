// Copyright (c) 2026 contributeurs RATEL
// SPDX-License-Identifier: GPL-3.0-or-later
package fr.soafone.ratel

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.os.Build
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

/** Ajoute au lecteur l'installation de ses propres mises à jour. */
class MainActivity : AudioServiceActivity() {
    private val action = "fr.soafone.ratel.UPDATE_STATUS"
    private var pending: MethodChannel.Result? = null
    private var receiver: BroadcastReceiver? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ratel/update")
            .setMethodCallHandler { call, result ->
                if (call.method != "install") return@setMethodCallHandler result.notImplemented()
                pending?.error("aborted", null, null)
                pending = result
                listen()
                val file = File(call.argument<String>("path")!!)
                thread {
                    try {
                        install(file)
                    } catch (e: Exception) {
                        runOnUiThread { finish("failed", e.message) }
                    }
                }
            }
    }

    private fun finish(code: String, message: String?) {
        pending?.error(code, message, null)
        pending = null
    }

    /** Suit l'installation : demande de confirmation, refus ou erreur. */
    private fun listen() {
        if (receiver != null) return
        val listener = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                val status = intent.getIntExtra(
                    PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE
                )
                when (status) {
                    PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                        @Suppress("DEPRECATION")
                        val confirm = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                        try {
                            // À part, pour ne pas retrouver ces écrans en
                            // rouvrant RATEL.
                            startActivity(confirm!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                        } catch (e: Exception) {
                            finish("failed", e.message)
                        }
                    }
                    PackageInstaller.STATUS_SUCCESS -> {
                        pending?.success(null)
                        pending = null
                    }
                    PackageInstaller.STATUS_FAILURE_ABORTED -> finish("aborted", null)
                    else -> finish(
                        "failed", intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)
                    )
                }
            }
        }
        val filter = IntentFilter(action)
        if (Build.VERSION.SDK_INT >= 33) {
            registerReceiver(listener, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(listener, filter)
        }
        receiver = listener
    }

    private fun install(file: File) {
        val installer = packageManager.packageInstaller
        // Restes d'une tentative interrompue.
        installer.mySessions.forEach { installer.abandonSession(it.sessionId) }
        val params =
            PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        params.setAppPackageName(packageName)
        params.setSize(file.length())
        if (Build.VERSION.SDK_INT >= 31) {
            // Android s'en passe quand RATEL a déjà installé la version en place.
            params.setRequireUserAction(
                PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED
            )
        }
        val id = installer.createSession(params)
        installer.openSession(id).use { session ->
            session.openWrite("ratel.apk", 0, file.length()).use { output ->
                file.inputStream().use { it.copyTo(output) }
                session.fsync(output)
            }
            val mutable = if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
            val status = PendingIntent.getBroadcast(
                this, id, Intent(action).setPackage(packageName),
                PendingIntent.FLAG_UPDATE_CURRENT or mutable
            )
            session.commit(status.intentSender)
        }
    }

    override fun onDestroy() {
        receiver?.let { unregisterReceiver(it) }
        receiver = null
        super.onDestroy()
    }
}
