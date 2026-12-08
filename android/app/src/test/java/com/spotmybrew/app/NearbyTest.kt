package com.spotmybrew.app

import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.NearbyEntry
import com.spotmybrew.app.data.NearbyLimits
import com.spotmybrew.app.data.NearbyLogic
import com.spotmybrew.app.data.NearbyMessage
import com.spotmybrew.app.data.NearbyStore
import com.spotmybrew.app.data.NearbyWatchlist
import com.spotmybrew.app.data.PushPrefs
import com.spotmybrew.app.data.PushTarget
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.UserSettings
import com.spotmybrew.app.data.apiJson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime

/** Contrato v9: lista, límites (1 al día, 7 días por lugar, recordatorio aparte), textos y guardia de apagado. */
class NearbyTest {
    private val zone = ZoneId.of("America/Tijuana")
    private fun at(day: Int, hour: Int, minute: Int = 0) = ZonedDateTime.of(2026, 12, day, hour, minute, 0, 0, zone).toInstant().toEpochMilli()

    private class Memory : NearbyStore {
        val longs = mutableMapOf<String, Long>()
        val strings = mutableMapOf<String, String>()
        override fun getLong(key: String) = longs[key]
        override fun putLong(key: String, value: Long?) { if (value == null) longs.remove(key) else longs[key] = value }
        override fun getString(key: String) = strings[key]
        override fun putString(key: String, value: String?) { if (value == null) strings.remove(key) else strings[key] = value }
    }

    private val json = """{"refresh_radius_m":3000,"places":[
        {"cafe":{"id":12,"name":"Tostador Norte","kind":"coffee","lat":32.5149,"lng":-117.0382,"rating":4.5,"city_name":"Tijuana"},
         "reason":"friend","friend":{"id":7,"username":"beto","display_name":"Beto","avatar_url":null},"friend_checkin_at":"2026-12-06T18:20:00Z","radius_m":150},
        {"cafe":{"id":30,"name":"Cartel","kind":"coffee","lat":32.52,"lng":-117.03,"rating":null,"city_name":null},
         "reason":"favorite","friend":null,"friend_checkin_at":null,"radius_m":150},
        {"cafe":{"id":30,"name":"Cartel","kind":"coffee","lat":32.52,"lng":-117.03},"reason":"top"},
        {"cafe":{"id":31,"name":"Lupulosa","kind":"beer","lat":32.5,"lng":-117.0},"reason":"razon_nueva"}
    ]}"""

    @Test fun decodesWatchlistAndDedupes() {
        val list = apiJson.decodeFromString(NearbyWatchlist.serializer(), json)
        assertEquals(3000f, list.refreshRadius)
        assertEquals(listOf(12, 30), list.watched.map { it.cafe.id })
        assertEquals("beto", list.watched[0].friend?.username)
        assertEquals(150f, list.watched[0].radius)
        assertNull(list.watched[1].cafe.rating)
        assertEquals(3000f, NearbyWatchlist().refreshRadius)
    }

    @Test fun capsAtNineteenPlaces() {
        val places = (1..40).joinToString(",") { """{"cafe":{"id":$it,"name":"L$it","lat":32.5,"lng":-117.0},"reason":"top"}""" }
        val list = apiJson.decodeFromString(NearbyWatchlist.serializer(), """{"places":[$places]}""")
        assertEquals(19, list.watched.size)
        assertEquals(NearbyLogic.MAX_PLACES, list.watched.size)
    }

    @Test fun oneAlertPerDayAndSevenDaysPerPlace() {
        val limits = NearbyLimits(Memory(), zone)
        assertEquals(NearbyEntry.Alert, limits.enter(1, at(1, 9)))
        // Otro lugar el mismo día: ya no hay aviso, pero sí recordatorio (cuenta aparte).
        val second = limits.enter(2, at(1, 11))
        assertTrue(second is NearbyEntry.Remind)
        assertEquals(at(1, 11, 15), (second as NearbyEntry.Remind).at)
        // Un tercero mientras hay uno pendiente: nada.
        assertEquals(NearbyEntry.None, limits.enter(3, at(1, 11, 5)))
        // Al día siguiente, otro lugar sí avisa; el mismo lugar 1 no (7 días).
        assertEquals(NearbyEntry.Alert, limits.enter(4, at(2, 10)))
        assertFalse(limits.canAlert(1, at(5, 10)))
        assertTrue(limits.canAlert(1, at(8, 10)))
    }

    @Test fun reminderOncePerDayAndNeverSamePlaceTwiceSameDay() {
        val limits = NearbyLimits(Memory(), zone)
        assertEquals(NearbyEntry.Alert, limits.enter(1, at(1, 9)))
        // Mismo lugar el mismo día: ni aviso ni recordatorio.
        assertEquals(NearbyEntry.None, limits.enter(1, at(1, 12)))
        assertTrue(limits.enter(2, at(1, 13)) is NearbyEntry.Remind)
        // Ya salió el de hoy (pasaron 15 min): otro hoy no.
        assertEquals(NearbyEntry.None, limits.enter(3, at(1, 18)))
        // Lugar con recordatorio hoy: no avisa hoy aunque el aviso del día estuviera libre.
        val fresh = NearbyLimits(Memory(), zone)
        fresh.lastAlert = at(1, 8)
        assertTrue(fresh.enter(5, at(1, 9)) is NearbyEntry.Remind)
        assertFalse(fresh.canAlert(5, at(1, 23)))
    }

    @Test fun exitBeforeFifteenMinutesCancelsReminder() {
        val limits = NearbyLimits(Memory(), zone)
        limits.lastAlert = at(1, 8)
        assertTrue(limits.enter(2, at(1, 10)) is NearbyEntry.Remind)
        assertFalse(limits.exit(9, at(1, 10, 5))) // otro lugar
        assertTrue(limits.exit(2, at(1, 10, 5)))
        assertNull(limits.reminder)
        // Cancelado no cuenta: otro recordatorio el mismo día sí.
        assertTrue(limits.enter(3, at(1, 12)) is NearbyEntry.Remind)
        // Salir después de que salió: ya contó.
        assertFalse(limits.exit(3, at(1, 12, 20)))
        limits.cancelPendingReminder(at(1, 13))
        assertEquals(3, limits.reminder?.first)
    }

    @Test fun turningOffDropsPendingReminder() {
        val limits = NearbyLimits(Memory(), zone)
        limits.lastAlert = at(1, 8)
        limits.enter(2, at(1, 10))
        limits.cancelPendingReminder(at(1, 10, 1))
        assertNull(limits.reminder)
        // El aviso del día sigue usado.
        assertFalse(limits.canAlert(7, at(1, 20)))
    }

    @Test fun messagePerReason() {
        val list = apiJson.decodeFromString(NearbyWatchlist.serializer(), json)
        val now = Instant.parse("2026-12-08T20:00:00Z")
        val friend = list.watched[0]
        val favorite = list.watched[1]
        assertEquals(
            UiText.res(R.string.nearby_alert_friend, "beto", "Tostador Norte", UiText.plural(R.plurals.nearby_ago_days, 2, 2)),
            NearbyMessage.alert(friend, now, zone),
        )
        assertEquals(UiText.res(R.string.nearby_alert_favorite_plain, "Cartel"), NearbyMessage.alert(favorite, now, zone))
        val rated = favorite.copy(cafe = favorite.cafe.copy(rating = 4.75))
        assertEquals(UiText.res(R.string.nearby_alert_favorite, "Cartel", "4.8"), NearbyMessage.alert(rated, now, zone))
        val top = favorite.copy(reason = "top", cafe = favorite.cafe.copy(rating = 4.3))
        assertEquals(UiText.res(R.string.nearby_alert_top, "Cartel", "4.3"), NearbyMessage.alert(top, now, zone))
        val anon = friend.copy(friend = null, friendCheckinAt = null)
        assertEquals(UiText.res(R.string.nearby_alert_friend_anon, "Tostador Norte", UiText.res(R.string.nearby_ago_recently)), NearbyMessage.alert(anon, now, zone))
        assertEquals(UiText.res(R.string.nearby_reminder, "Cartel"), NearbyMessage.reminder("Cartel"))
        assertEquals(UiText.res(R.string.nearby_ago_today), NearbyMessage.ago("2026-12-08T18:00:00Z", now, zone))
        assertEquals(UiText.res(R.string.nearby_ago_yesterday), NearbyMessage.ago("2026-12-07T18:00:00Z", now, zone))
    }

    @Test fun tapTargets() {
        val w = apiJson.decodeFromString(NearbyWatchlist.serializer(), json).watched[0]
        assertEquals(PushTarget.Cafe(12), NearbyMessage.target(w, reminder = false))
        assertEquals(PushTarget.Rate(12, "Tostador Norte", Kind.Coffee), NearbyMessage.target(w, reminder = true))
    }

    @Test fun offGuardRoundingAndRefreshInterval() {
        assertFalse(NearbyLogic.mayRun(enabled = false, signedIn = true))
        assertFalse(NearbyLogic.mayRun(enabled = true, signedIn = false))
        assertTrue(NearbyLogic.mayRun(enabled = true, signedIn = true))
        assertEquals("32.53", NearbyLogic.rounded(32.5251))
        assertEquals("-117.04", NearbyLogic.rounded(-117.0382))
        assertEquals("0.00", NearbyLogic.rounded(-0.001))
        val h = 3600_000L
        assertTrue(NearbyLogic.shouldRefresh(null, 10 * h, force = false))
        assertFalse(NearbyLogic.shouldRefresh(5 * h, 10 * h, force = false))
        assertTrue(NearbyLogic.shouldRefresh(4 * h, 10 * h, force = false))
        assertTrue(NearbyLogic.shouldRefresh(9 * h, 10 * h, force = true))
        assertEquals("place-12", NearbyLogic.geofenceId(12))
        assertEquals(12, NearbyLogic.placeId("place-12"))
        assertNull(NearbyLogic.placeId(NearbyLogic.REFRESH_ID))
    }

    @Test fun nearbySettingIsOffByDefault() {
        assertFalse(PushPrefs().nearby)
        val s = apiJson.decodeFromString(UserSettings.serializer(), """{"push":{"follow":true}}""")
        assertFalse(s.push.nearby)
        assertTrue(s.push.inviteJoined)
        assertTrue(s.push.followRequest)
        assertTrue(apiJson.decodeFromString(UserSettings.serializer(), """{"push":{"nearby":true}}""").push.nearby)
    }
}
