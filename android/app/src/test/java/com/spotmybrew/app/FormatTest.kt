package com.spotmybrew.app

import java.util.Locale
import com.spotmybrew.app.data.likesText
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.Cafe
import com.spotmybrew.app.data.Checkin
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.ui.Format
import org.junit.Assert.assertEquals
import org.junit.Test
import java.time.Instant
import java.time.ZoneOffset

class FormatTest {
    @Test fun rating() {
        assertEquals("4.5", Format.rating(4.5))
        assertEquals("—", Format.rating(null))
    }

    @Test fun distance() {
        assertEquals("40 m", Format.distance(40))
        assertEquals("1.5 km", Format.distance(1500))
    }

    @Test fun decodesCheckinFromApi() {
        val json = """
            {"id":1,"rating":4.5,"drink":"Latte","created_at":"2026-12-01T10:00:00Z",
             "user":{"id":2,"username":"ana"},"cafe":{"id":7,"name":"Tostador Norte","rating_avg":4.6}}
        """
        val checkin = apiJson.decodeFromString(Checkin.serializer(), json)
        assertEquals("Tostador Norte", checkin.cafe.name)
        assertEquals(4.6, checkin.cafe.ratingAvg!!, 0.0)
    }

    @Test fun ratingWordUsesFloorWithMinimumOne() {
        assertEquals(UiText.res(R.string.fmt_word_1), Format.ratingWordText(0.5))
        assertEquals(UiText.res(R.string.fmt_word_1), Format.ratingWordText(1.5))
        assertEquals(UiText.res(R.string.fmt_word_2), Format.ratingWordText(2.0))
        assertEquals(UiText.res(R.string.fmt_word_3), Format.ratingWordText(3.5))
        assertEquals(UiText.res(R.string.fmt_word_4), Format.ratingWordText(4.5))
        assertEquals(UiText.res(R.string.fmt_word_5), Format.ratingWordText(5.0))
    }

    @Test fun plurals() {
        assertEquals(UiText.Plural(R.plurals.fmt_ratings, 1, listOf(1)), Format.ratingsText(1))
        assertEquals(UiText.Plural(R.plurals.fmt_ratings, 21, listOf(21)), Format.ratingsText(21))
        assertEquals(UiText.Plural(R.plurals.fmt_places, 12, listOf(12)), Format.placesText(12))
        assertEquals(UiText.Plural(R.plurals.fmt_likes, 5, listOf(5)), likesText(5))
    }

    @Test fun historyDay() {
        val now = Instant.parse("2026-12-10T18:00:00Z")
        val utc = ZoneOffset.UTC
        assertEquals(UiText.res(R.string.fmt_today), Format.dayText("2026-12-10T08:00:00Z", now, utc))
        assertEquals(UiText.res(R.string.fmt_yesterday_title), Format.dayText("2026-12-09T23:00:00Z", now, utc))
        assertEquals(UiText.plural(R.plurals.fmt_days_ago_title, 3), Format.dayText("2026-12-07T12:00:00Z", now, utc))
    }

    @Test fun oldDatesFollowTheLanguage() {
        val now = Instant.parse("2026-12-20T18:00:00Z")
        val utc = ZoneOffset.UTC
        assertEquals("Dec 4", (Format.dayText("2026-12-04T12:00:00Z", now, utc, Locale.forLanguageTag("en")) as UiText.Raw).text)
        val es = (Format.dayText("2026-12-04T12:00:00Z", now, utc, Locale.forLanguageTag("es")) as UiText.Raw).text
        assertEquals(true, es.startsWith("4 dic"))
    }

    @Test fun timeAgo() {
        val now = Instant.parse("2026-12-10T18:00:00Z")
        assertEquals(UiText.res(R.string.fmt_just_now), Format.timeAgoText("2026-12-10T17:59:30Z", now))
        assertEquals(UiText.res(R.string.fmt_minutes_ago, 5L), Format.timeAgoText("2026-12-10T17:55:00Z", now))
        assertEquals(UiText.res(R.string.fmt_hours_ago, 3L), Format.timeAgoText("2026-12-10T15:00:00Z", now))
        assertEquals(UiText.res(R.string.fmt_yesterday), Format.timeAgoText("2026-12-09T10:00:00Z", now))
        assertEquals(UiText.plural(R.plurals.fmt_days_ago, 3), Format.timeAgoText("2026-12-07T10:00:00Z", now))
        assertEquals(UiText.Raw(""), Format.timeAgoText("nope", now))
    }

    @Test fun decodesCafeWithRankAndPhoto() {
        val json = """{"id":7,"name":"Tostador Norte","lat":32.5,"lng":-117.0,"rating_avg":4.6,"checkins_count":39,
            "rank":2,"photo_url":"https://x/y.jpg","distance_m":40}"""
        val cafe = apiJson.decodeFromString(Cafe.serializer(), json)
        assertEquals(2, cafe.rank)
        assertEquals("https://x/y.jpg", cafe.photoUrl)
        assertEquals(40, cafe.distanceM)
        val bare = apiJson.decodeFromString(Cafe.serializer(), """{"id":1,"name":"X","lat":0,"lng":0}""")
        assertEquals(null, bare.rank)
    }
}
