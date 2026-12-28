package com.bryanmills.parolejo

import android.app.Activity
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManager
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature

/**
 * Asks Google Play for the user's age range, only where Play says sharing it is mandatory.
 * The Dart side is lib/age/age_check.dart. Never save or log a reply.
 *
 * https://developer.android.com/google/play/age-signals/use-age-signals-api (read 2026-12-28)
 */
class AgeCheck(private val createManager: () -> AgeSignalsManager) {

    fun ask(activity: Activity, reply: (Map<String, Any?>) -> Unit) {
        val unavailable = { reply(mapOf("status" to "unavailable")) }
        val manager = try {
            createManager()
        } catch (e: RuntimeException) {
            unavailable()
            return
        }
        manager.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build())
            .addOnFailureListener { unavailable() }
            .addOnSuccessListener { result ->
                if (ApplicableAgeFeature.MANDATORY_SHARING in result.features()) {
                    requestAccess(manager, activity, reply, unavailable)
                } else {
                    reply(mapOf("status" to "notApplicable"))
                }
            }
    }

    private fun requestAccess(
        manager: AgeSignalsManager,
        activity: Activity,
        reply: (Map<String, Any?>) -> Unit,
        unavailable: () -> Unit,
    ) {
        val request = AgeSignalsAccessRequest.builder().setActivity(activity).build()
        manager.requestAgeSignalsAccess(request)
            .addOnFailureListener { unavailable() }
            .addOnSuccessListener { access ->
                when (access.ageSignalsStatus()) {
                    AgeSignalsStatus.SHARED -> readBounds(manager, reply, unavailable)
                    AgeSignalsStatus.NOT_SHARED -> reply(mapOf("status" to "declined"))
                    else -> unavailable()
                }
            }
    }

    private fun readBounds(
        manager: AgeSignalsManager,
        reply: (Map<String, Any?>) -> Unit,
        unavailable: () -> Unit,
    ) {
        manager.checkAgeSignals(AgeSignalsRequest.builder().build())
            .addOnFailureListener { unavailable() }
            .addOnSuccessListener { signals ->
                reply(
                    mapOf(
                        "status" to "shared",
                        "lower" to signals.ageLower(),
                        "upper" to signals.ageUpper(),
                    )
                )
            }
    }
}
