package com.bryanmills.parolejo

import android.app.Activity
import android.os.Looper
import com.google.android.play.agesignals.AgeSignalsAccessResult
import com.google.android.play.agesignals.AgeSignalsException
import com.google.android.play.agesignals.AgeSignalsResult
import com.google.android.play.agesignals.ApplicableAgeFeaturesResult
import com.google.android.play.agesignals.model.AgeSignalsErrorCode
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature
import com.google.android.play.agesignals.testing.FakeAgeSignalsManager
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

/** Runs the check against Google's own fake of the Play service. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = android.app.Application::class)
class AgeCheckTest {
    private val play = FakeAgeSignalsManager()

    private fun features(vararg features: Int) = play.setNextApplicableAgeFeaturesResult(
        ApplicableAgeFeaturesResult.builder().setFeatures(features.toSet()).build()
    )

    private fun access(status: Int) = play.setNextAgeSignalsAccessResult(
        AgeSignalsAccessResult.builder().setAgeSignalsStatus(status).build()
    )

    private fun ask(): Map<String, Any?> {
        val replies = mutableListOf<Map<String, Any?>>()
        val activity = Robolectric.buildActivity(Activity::class.java).get()
        AgeCheck { play }.ask(activity) { replies.add(it) }
        shadowOf(Looper.getMainLooper()).idle()
        return replies.single()
    }

    @Test
    fun sharesOnlyTheBounds() {
        features(ApplicableAgeFeature.MANDATORY_SHARING)
        access(AgeSignalsStatus.SHARED)
        play.setNextAgeSignalsResult(
            AgeSignalsResult.builder()
                .setAgeLower(13).setAgeUpper(15).setInstallId("fake").build()
        )
        assertEquals(mapOf("status" to "shared", "lower" to 13, "upper" to 15), ask())
    }

    @Test
    fun theTopBandHasNoUpperBound() {
        features(ApplicableAgeFeature.MANDATORY_SHARING)
        access(AgeSignalsStatus.SHARED)
        play.setNextAgeSignalsResult(AgeSignalsResult.builder().setAgeLower(18).build())
        assertEquals(mapOf("status" to "shared", "lower" to 18, "upper" to null), ask())
    }

    /** The later steps would answer, so this fails if they are reached. */
    @Test
    fun whereNoLawAppliesNothingIsRequested() {
        features()
        access(AgeSignalsStatus.SHARED)
        play.setNextAgeSignalsResult(AgeSignalsResult.builder().setAgeLower(18).build())
        assertEquals(mapOf("status" to "notApplicable"), ask())
    }

    @Test
    fun aRefusalIsDeclined() {
        features(ApplicableAgeFeature.MANDATORY_SHARING)
        access(AgeSignalsStatus.NOT_SHARED)
        assertEquals(mapOf("status" to "declined"), ask())
    }

    @Test
    fun unfinishedVerificationIsUnavailable() {
        features(ApplicableAgeFeature.MANDATORY_SHARING)
        access(AgeSignalsStatus.VERIFICATION_REQUIRED)
        assertEquals(mapOf("status" to "unavailable"), ask())
    }

    @Test
    fun anErrorInAnyStepIsUnavailable() {
        val error = AgeSignalsException(AgeSignalsErrorCode.NETWORK_ERROR)
        val unavailable = mapOf("status" to "unavailable")

        play.setNextApplicableAgeFeaturesException(error)
        assertEquals(unavailable, ask())

        features(ApplicableAgeFeature.MANDATORY_SHARING)
        play.setNextRequestAgeSignalsAccessException(error)
        assertEquals(unavailable, ask())

        features(ApplicableAgeFeature.MANDATORY_SHARING)
        access(AgeSignalsStatus.SHARED)
        play.setNextAgeSignalsException(error)
        assertEquals(unavailable, ask())
    }

    @Test
    fun aPhoneWhereTheLibraryFailsIsUnavailable() {
        val replies = mutableListOf<Map<String, Any?>>()
        val activity = Robolectric.buildActivity(Activity::class.java).get()
        AgeCheck { throw IllegalStateException() }.ask(activity) { replies.add(it) }
        assertEquals(listOf(mapOf("status" to "unavailable")), replies)
    }
}
