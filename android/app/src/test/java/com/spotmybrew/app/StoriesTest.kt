package com.spotmybrew.app

import com.spotmybrew.app.data.CheckinUser
import com.spotmybrew.app.data.Kind
import com.spotmybrew.app.data.ReportTarget
import com.spotmybrew.app.data.Story
import com.spotmybrew.app.data.StoryArchivePage
import com.spotmybrew.app.data.StoryBodies
import com.spotmybrew.app.data.StoryGroup
import com.spotmybrew.app.data.StoryLogic
import com.spotmybrew.app.data.StoryLogic.Position
import com.spotmybrew.app.data.StoryRail
import com.spotmybrew.app.data.StoryUpload
import com.spotmybrew.app.data.StoryViewersPage
import com.spotmybrew.app.data.UiText
import com.spotmybrew.app.data.apiJson
import com.spotmybrew.app.data.reportBody
import com.spotmybrew.app.data.ReportReason
import kotlinx.serialization.json.jsonPrimitive
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

class StoriesTest {
    private val now = Instant.parse("2026-12-08T12:00:00Z")

    private fun story(id: Int, user: Int = 2, viewed: Boolean = false, minutesAgo: Long = 60, video: Boolean = false, durationMs: Int? = null, expired: Boolean? = null) = Story(
        id = id, user = CheckinUser(user, "u$user"), mediaType = if (video) "video" else "photo",
        durationMs = durationMs, createdAt = now.minusSeconds(minutesAgo * 60).toString(), viewed = viewed, expired = expired,
    )

    private fun group(user: Int, vararg stories: Story) = StoryGroup(CheckinUser(user, "u$user"), stories.toList())

    // MARK: Decodificar

    @Test fun decodesRailWithStoryJson() {
        val json = """{"items":[{"user":{"id":1,"username":"rafa"},"has_unseen":false,"stories":[
            {"id":7,"user":{"id":1,"username":"rafa"},"media_type":"video","media_url":"https://x/v.mp4","poster_url":"https://x/p.jpg",
             "duration_ms":12000,"caption":"Hola","cafe":{"id":3,"name":"La Mesa","kind":"beer"},"drink":"IPA",
             "created_at":"2026-12-08T10:00:00.123Z","expires_at":"2026-12-09T10:00:00.123Z","viewed":false,"views_count":4,
             "expired":false,"highlight_ids":[2,5],"extra":1}]},
            {"user":{"id":2,"username":"ana"},"stories":[{"id":8,"user":{"id":2},"media_type":"boomerang","media_url":"https://x/a.jpg",
             "cafe":"raro","created_at":"2026-12-08T11:00:00Z","expires_at":"2026-12-09T11:00:00Z"}]}]}"""
        val rail = apiJson.decodeFromString(StoryRail.serializer(), json)
        assertEquals(2, rail.items.size)
        val s = rail.items[0].stories[0]
        assertTrue(s.isVideo)
        assertEquals("https://x/p.jpg", s.thumbUrl)
        assertEquals(12000, s.durationMs)
        assertEquals(Kind.Beer, s.cafe?.kind)
        assertEquals(listOf(2, 5), s.highlightIds)
        assertEquals(4, s.viewsCount)
        val other = rail.items[1].stories[0]
        // Tipo desconocido = foto; un `cafe` mal formado no rompe la lista.
        assertFalse(other.isVideo)
        assertEquals("https://x/a.jpg", other.thumbUrl)
        assertNull(other.cafe)
        assertFalse(other.viewed)
    }

    @Test fun expiresDefaultsTo24hAfterCreation() {
        val s = Story(1, CheckinUser(2), createdAt = "2026-12-08T10:00:00Z")
        assertEquals(Instant.parse("2026-12-09T10:00:00Z"), s.expiresInstant)
        assertFalse(s.isExpired(Instant.parse("2026-12-09T09:59:00Z")))
        assertTrue(s.isExpired(Instant.parse("2026-12-09T10:00:00Z")))
        assertTrue(s.copy(expired = true).isExpired(Instant.parse("2026-12-08T10:01:00Z")))
    }

    @Test fun decodesArchiveAndViewers() {
        val archive = apiJson.decodeFromString(
            StoryArchivePage.serializer(),
            """{"items":[{"id":3,"user":{"id":1},"media_type":"photo","created_at":"2026-12-01T10:00:00Z","expired":true,"views_count":9}],"next_before":3}""",
        )
        assertEquals(3, archive.nextBefore)
        assertEquals(true, archive.items[0].expired)
        val viewers = apiJson.decodeFromString(
            StoryViewersPage.serializer(),
            """{"items":[{"user":{"id":4,"username":"beto"},"viewed_at":"2026-12-08T10:30:00.5Z"}],"next_before":null,"views_count":12}""",
        )
        assertEquals(12, viewers.viewsCount)
        assertEquals(Instant.parse("2026-12-08T10:30:00.5Z"), viewers.items[0].viewedInstant)
    }

    // MARK: Cuerpos

    @Test fun createBodyClampsVideoAndTrims() {
        val video = StoryBodies.create(StoryUpload("sig", "video", poster = "p", durationMs = 45_000, caption = "  hola  ", cafeId = 3, drink = "   "))
        assertEquals("sig", video["media"]!!.jsonPrimitive.content)
        assertEquals("30000", video["duration_ms"]!!.jsonPrimitive.content)
        assertEquals("hola", video["caption"]!!.jsonPrimitive.content)
        assertEquals("3", video["cafe_id"]!!.jsonPrimitive.content)
        assertFalse(video.containsKey("drink"))
        val photo = StoryBodies.create(StoryUpload("sig", "photo", caption = "x".repeat(300), drink = "y".repeat(80)))
        assertFalse(photo.containsKey("duration_ms"))
        assertFalse(photo.containsKey("poster"))
        assertEquals(200, photo["caption"]!!.jsonPrimitive.content.length)
        assertEquals(60, photo["drink"]!!.jsonPrimitive.content.length)
        assertEquals("1", StoryBodies.create(StoryUpload("s", "video", durationMs = 0))["duration_ms"]!!.jsonPrimitive.content)
    }

    @Test fun replyAndReportBodies() {
        assertEquals("qué rico", StoryBodies.reply("  qué rico ")["body"]!!.jsonPrimitive.content)
        val report = reportBody(ReportTarget.StoryTarget(7), ReportReason.Spam, null)
        assertEquals("story", report["target_type"]!!.jsonPrimitive.content)
        assertEquals("7", report["target_id"]!!.jsonPrimitive.content)
    }

    // MARK: Rail

    @Test fun liveDropsExpiredPutsMineFirstAndRecomputesUnseen() {
        val groups = listOf(
            group(2, story(1, 2, viewed = true), story(2, 2, viewed = false)),
            group(3, story(3, 3, minutesAgo = 60 * 25)),
            group(1, story(4, 1, viewed = false)),
            group(4, story(5, 4, viewed = true)),
        )
        val live = StoryLogic.live(groups, now, me = 1)
        assertEquals(listOf(1, 2, 4), live.map { it.user.id })
        assertFalse("mis stories nunca salen sin ver", live[0].hasUnseen)
        assertTrue(live[1].hasUnseen)
        assertFalse(live[2].hasUnseen)
    }

    @Test fun markViewedUpdatesRing() {
        val groups = listOf(group(2, story(1, 2), story(2, 2, viewed = true)))
        val after = StoryLogic.markViewed(1, groups, me = 1)
        assertTrue(after[0].stories.all { it.viewed })
        assertFalse(after[0].hasUnseen)
    }

    @Test fun startsAtFirstUnseen() {
        assertEquals(1, StoryLogic.startIndex(group(2, story(1, viewed = true), story(2), story(3))))
        assertEquals(0, StoryLogic.startIndex(group(2, story(1, viewed = true), story(2, viewed = true))))
    }

    // MARK: Visor

    @Test fun nextAndPreviousWalkAcrossGroups() {
        val groups = listOf(group(2, story(1), story(2)), group(3, story(3, 3, viewed = true), story(4, 3)))
        assertEquals(Position(0, 1), StoryLogic.next(Position(0, 0), groups))
        // Al pasar de persona empieza en la primera sin ver.
        assertEquals(Position(1, 1), StoryLogic.next(Position(0, 1), groups))
        assertNull(StoryLogic.next(Position(1, 1), groups))
        assertEquals(Position(1, 0), StoryLogic.previous(Position(1, 1), groups))
        assertEquals(Position(0, 1), StoryLogic.previous(Position(1, 0), groups))
        assertEquals(Position(0, 0), StoryLogic.previous(Position(0, 0), groups))
    }

    @Test fun swipeSkipsWholeGroups() {
        val groups = listOf(group(2, story(1), story(2)), group(3, story(3, 3, viewed = true), story(4, 3)))
        assertEquals(Position(1, 1), StoryLogic.skipGroup(Position(0, 0), groups, forward = true))
        assertNull(StoryLogic.skipGroup(Position(1, 0), groups, forward = true))
        assertEquals(Position(0, 0), StoryLogic.skipGroup(Position(1, 1), groups, forward = false))
        assertEquals(Position(0, 1), StoryLogic.skipGroup(Position(0, 1), groups, forward = false))
    }

    @Test fun barsFillUpToCurrent() {
        assertEquals(listOf(1.0, 0.25, 0.0), StoryLogic.bars(3, 1, 0.25))
        assertEquals(listOf(1.0, 1.0), StoryLogic.bars(2, 1, 1.7))
        assertEquals(emptyList<Double>(), StoryLogic.bars(0, 0, 0.5))
    }

    @Test fun secondsPerStory() {
        assertEquals(5.0, StoryLogic.seconds(story(1)), 0.0)
        assertEquals(12.5, StoryLogic.seconds(story(1, video = true, durationMs = 12_500)), 0.0)
        assertEquals(30.0, StoryLogic.seconds(story(1, video = true, durationMs = 90_000)), 0.0)
        assertEquals(5.0, StoryLogic.seconds(story(1, video = true, durationMs = null)), 0.0)
    }

    @Test fun tapZones() {
        assertTrue(StoryLogic.tapGoesBack(100f, 1080f))
        assertFalse(StoryLogic.tapGoesBack(400f, 1080f))
        assertFalse(StoryLogic.tapGoesBack(0f, 0f))
    }

    @Test fun removingMovesOnOrCloses() {
        val groups = listOf(group(2, story(1), story(2)), group(3, story(3, 3)))
        val (g1, p1) = StoryLogic.removing(2, groups, Position(0, 1))!!
        assertEquals(listOf(1), g1[0].stories.map { it.id })
        assertEquals(Position(0, 0), p1)
        val (g2, p2) = StoryLogic.removing(3, groups, Position(1, 0)) ?: (emptyList<StoryGroup>() to Position(-1, -1))
        assertEquals(emptyList<StoryGroup>(), g2)
        assertEquals(Position(-1, -1), p2)
        val single = listOf(group(2, story(1)), group(3, story(3, 3)))
        val (g3, p3) = StoryLogic.removing(1, single, Position(0, 0))!!
        assertEquals(listOf(3), g3.map { it.user.id })
        assertEquals(Position(0, 0), p3)
    }

    @Test fun remainingTime() {
        val s = Story(1, CheckinUser(2), createdAt = "2026-12-08T10:00:00Z")
        assertEquals(UiText.res(R.string.story_left_hours, 22), StoryLogic.remaining(s, now))
        assertEquals(UiText.res(R.string.story_left_minutes, 1), StoryLogic.remaining(s, Instant.parse("2026-12-09T09:59:50Z")))
        assertEquals(UiText.res(R.string.story_archived), StoryLogic.remaining(s, Instant.parse("2026-12-10T00:00:00Z")))
    }

    @Test fun archiveGroupsByDayNewestFirst() {
        val stories = listOf(
            Story(1, CheckinUser(1), createdAt = "2026-12-01T10:00:00Z"),
            Story(2, CheckinUser(1), createdAt = "2026-12-03T09:00:00Z"),
            Story(3, CheckinUser(1), createdAt = "2026-12-03T20:00:00Z"),
        )
        val days = StoryLogic.archiveDays(stories, ZoneOffset.UTC)
        assertEquals(listOf(LocalDate.of(2026, 12, 3), LocalDate.of(2026, 12, 1)), days.map { it.first })
        assertEquals(listOf(3, 2), days[0].second.map { it.id })
    }
}
