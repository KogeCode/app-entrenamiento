package com.kogecode.entrenamiento.entrenamiento_cliente

import android.app.Activity
import android.app.AlertDialog
import android.os.Build
import android.os.Bundle
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.lifecycle.lifecycleScope
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.time.Instant
import kotlinx.coroutines.launch

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private val readSteps by lazy { HealthPermission.getReadPermission(StepsRecord::class) }
    private val request = registerForActivityResult(
        PermissionController.createRequestPermissionResultContract()
    ) { granted ->
        pending?.success(readSteps in granted)
        pending = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("stepSync", MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "entrenamiento/steps")
            .setMethodCallHandler { call, result ->
                val uid = call.argument<String>("uid")
                when (call.method) {
                    "enabled" -> result.success(prefs.getString("account", null) == uid)
                    "setEnabled" -> {
                        if (call.argument<Boolean>("enabled") == true) {
                            prefs.edit().putString("account", uid).apply()
                        } else if (prefs.getString("account", null) == uid) {
                            prefs.edit().remove("account").apply()
                        }
                        result.success(null)
                    }
                    "authorize", "read" -> lifecycleScope.launch {
                        try {
                            if (Build.VERSION.SDK_INT < 28 ||
                                HealthConnectClient.getSdkStatus(this@MainActivity) != HealthConnectClient.SDK_AVAILABLE
                            ) {
                                result.error("unavailable", null, null)
                                return@launch
                            }
                            val client = HealthConnectClient.getOrCreate(this@MainActivity)
                            val allowed = readSteps in client.permissionController.getGrantedPermissions()
                            if (call.method == "authorize") {
                                when {
                                    allowed -> result.success(true)
                                    pending != null -> result.error("busy", null, null)
                                    else -> {
                                        pending = result
                                        request.launch(setOf(readSteps))
                                    }
                                }
                            } else if (!allowed) {
                                result.error("denied", null, null)
                            } else {
                                val start = Instant.ofEpochMilli(call.argument<Number>("start")!!.toLong())
                                val end = Instant.ofEpochMilli(call.argument<Number>("end")!!.toLong())
                                // Sin filtro de origen: Health Connect prioriza las fuentes.
                                val total = client.aggregate(AggregateRequest(
                                    metrics = setOf(StepsRecord.COUNT_TOTAL),
                                    timeRangeFilter = TimeRangeFilter.between(start, end)
                                ))
                                result.success(total[StepsRecord.COUNT_TOTAL])
                            }
                        } catch (e: Exception) {
                            if (pending === result) pending = null
                            result.error(if (e is SecurityException) "denied" else "read", null, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

// Disponible desde Health Connect incluso sin sesión de Firebase.
class StepsPrivacyActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        AlertDialog.Builder(this)
            .setTitle("Privacidad de tus pasos")
            .setMessage("Con tu autorización leemos solo los pasos de los últimos siete días al abrir o volver a la app. Guardamos el total diario en tu ficha para que tú y tu entrenador podáis consultar el progreso. No escribimos en Health Connect. Puedes desconectar en Hoy o retirar el permiso en Health Connect. Los totales guardados se pueden corregir en Progreso y se borran con la cuenta en Privacidad y datos.")
            .setPositiveButton("Cerrar") { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }
}
