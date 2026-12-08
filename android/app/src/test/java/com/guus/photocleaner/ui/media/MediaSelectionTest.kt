package com.guus.photocleaner.ui.media

import com.guus.photocleaner.model.MediaKind
import com.guus.photocleaner.model.PhotoAsset
import com.guus.photocleaner.model.PhotoCategory
import java.time.LocalDate
import java.time.ZoneOffset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaSelectionTest {

    private val zone = ZoneOffset.UTC

    private fun item(
        id: String,
        date: String?,
        kind: MediaKind = MediaKind.PHOTO,
        categories: Set<PhotoCategory> = emptySet(),
        bytes: Long = 1,
        folder: String? = null,
    ) = PhotoAsset(
        id = id,
        kind = kind,
        capturedAtMillis = date?.let { LocalDate.parse(it).atTime(12, 0).toInstant(ZoneOffset.UTC).toEpochMilli() },
        modifiedAtMillis = null,
        pixelWidth = 10,
        pixelHeight = 10,
        byteSize = bytes,
        filename = null,
        folder = folder,
        categories = categories,
    )

    private val library = listOf(
        item("a", "2019-11-10"),
        item("b", "2023-11-10", categories = setOf(PhotoCategory.SCREENSHOT)),
        item("c", "2023-11-25"),
        item("d", "2024-02-03", categories = setOf(PhotoCategory.FAVORITE)),
        item("v", "2022-11-10", kind = MediaKind.VIDEO),
        item("noDate", null),
    )

    private fun select(
        kind: MediaTab = MediaTab.PHOTOS,
        browse: Browse = Browse.DAY,
        category: CategoryFilter = CategoryFilter.ALL,
        date: String = "2026-11-10",
        sort: SortOrder = SortOrder.NEWEST,
        seed: Long = 1,
        folder: String? = null,
        from: List<PhotoAsset> = library,
    ) = MediaSelection.select(from, kind, browse, category, LocalDate.parse(date), zone, sort, seed, folder)
        .map { it.id }

    @Test
    fun day_matchesMonthAndDayInAnyYear_newestFirst() {
        assertEquals(listOf("b", "a"), select())
    }

    @Test
    fun oldestFirst_reversesTheOrder() {
        assertEquals(listOf("a", "b"), select(sort = SortOrder.OLDEST))
    }

    @Test
    fun month_matchesTheMonthInAnyYear() {
        assertEquals(listOf("c", "b", "a"), select(browse = Browse.MONTH))
    }

    @Test
    fun year_matchesTheYear() {
        assertEquals(listOf("c", "b"), select(browse = Browse.YEAR, date = "2023-01-01"))
    }

    @Test
    fun videosTab_showsOnlyVideos() {
        assertEquals(listOf("v"), select(kind = MediaTab.VIDEOS))
    }

    @Test
    fun category_filtersPhotos_andAllShowsEverything() {
        assertEquals(listOf("b"), select(category = CategoryFilter.SCREENSHOTS))
        assertEquals(listOf("d"), select(browse = Browse.RANDOM, category = CategoryFilter.FAVORITES))
        assertEquals(emptyList<String>(), select(category = CategoryFilter.PANORAMAS))
    }

    @Test
    fun category_isIgnoredForVideos() {
        assertEquals(listOf("v"), select(kind = MediaTab.VIDEOS, category = CategoryFilter.SCREENSHOTS))
    }

    @Test
    fun random_containsAllPhotosIncludingUndated_andIsStablePerSeed() {
        val first = select(browse = Browse.RANDOM, seed = 7)
        assertEquals(setOf("a", "b", "c", "d", "noDate"), first.toSet())
        assertEquals(first, select(browse = Browse.RANDOM, seed = 7))
    }

    @Test
    fun nextDay_findsTheNextDayWithUndecidedItems_wrappingAroundTheYear() {
        val photos = library.filter { !it.isVideo }
        val next = MediaSelection.nextPeriod(photos, emptySet(), Browse.DAY, LocalDate.parse("2026-11-10"), zone)
        assertEquals(LocalDate.parse("2026-11-25"), next)

        val wrapped = MediaSelection.nextPeriod(photos, emptySet(), Browse.DAY, LocalDate.parse("2026-11-25"), zone)
        assertEquals(LocalDate.parse("2027-02-03"), wrapped)
    }

    @Test
    fun nextPeriod_skipsDecidedItems() {
        val photos = library.filter { !it.isVideo }
        val next = MediaSelection.nextPeriod(photos, setOf("c"), Browse.DAY, LocalDate.parse("2026-11-10"), zone)
        assertEquals(LocalDate.parse("2027-02-03"), next)
    }

    @Test
    fun nextMonth_andNextYear() {
        val photos = library.filter { !it.isVideo }
        assertEquals(
            LocalDate.parse("2027-02-10"),
            MediaSelection.nextPeriod(photos, emptySet(), Browse.MONTH, LocalDate.parse("2026-11-10"), zone),
        )
        assertEquals(
            LocalDate.parse("2024-11-10"),
            MediaSelection.nextPeriod(photos, emptySet(), Browse.YEAR, LocalDate.parse("2023-11-10"), zone),
        )
        // No later year left: wrap to the earliest year.
        assertEquals(
            LocalDate.parse("2019-11-10"),
            MediaSelection.nextPeriod(photos, emptySet(), Browse.YEAR, LocalDate.parse("2024-11-10"), zone),
        )
    }

    @Test
    fun nextPeriod_isNullWhenNothingIsLeftOrInRandom() {
        val photos = library.filter { !it.isVideo }
        assertNull(MediaSelection.nextPeriod(photos, photos.map { it.id }.toSet(), Browse.DAY, LocalDate.parse("2026-11-10"), zone))
        assertNull(MediaSelection.nextPeriod(photos, emptySet(), Browse.RANDOM, LocalDate.parse("2026-11-10"), zone))
    }

    @Test
    fun shift_movesByTheBrowseUnit() {
        val d = LocalDate.parse("2026-01-31")
        assertEquals(LocalDate.parse("2026-01-30"), MediaSelection.shift(d, Browse.DAY, -1))
        assertEquals(LocalDate.parse("2026-02-28"), MediaSelection.shift(d, Browse.MONTH, 1))
        assertEquals(LocalDate.parse("2027-01-31"), MediaSelection.shift(d, Browse.YEAR, 1))
    }

    @Test
    fun isCurrentPeriod_comparesTheBrowseUnit() {
        val today = LocalDate.parse("2026-11-10")
        assertTrue(MediaSelection.isCurrentPeriod(LocalDate.parse("2026-11-10"), Browse.DAY, today))
        assertFalse(MediaSelection.isCurrentPeriod(LocalDate.parse("2026-11-11"), Browse.DAY, today))
        assertTrue(MediaSelection.isCurrentPeriod(LocalDate.parse("2026-11-30"), Browse.MONTH, today))
        assertFalse(MediaSelection.isCurrentPeriod(LocalDate.parse("2025-11-30"), Browse.YEAR, today))
        assertTrue(MediaSelection.isCurrentPeriod(LocalDate.parse("2020-01-01"), Browse.RANDOM, today))
    }
    // specs/free-up-space.md

    private val sized = listOf(
        item("small", "2024-05-01", bytes = 100, folder = "Camera"),
        item("big", "2020-01-01", bytes = 9_000, folder = "WhatsApp Images"),
        item("mid1", "2021-01-01", bytes = 500, folder = "WhatsApp Images"),
        item("mid2", "2023-01-01", bytes = 500, folder = "Camera"),
        item("unknown", "2025-01-01", bytes = 0, folder = "Download"),
        item("undated", null, bytes = 50, folder = "Camera"),
        item("video", "2022-01-01", kind = MediaKind.VIDEO, bytes = 99_000, folder = "Camera"),
    )

    @Test
    fun all_showsEveryPhotoIncludingUndated() {
        assertEquals(
            listOf("unknown", "small", "mid2", "mid1", "big", "undated"),
            select(browse = Browse.ALL, from = sized),
        )
    }

    @Test
    fun largest_ordersBySizeThenNewestWithUnknownLast() {
        assertEquals(
            listOf("big", "mid2", "mid1", "small", "undated", "unknown"),
            select(browse = Browse.ALL, sort = SortOrder.LARGEST, from = sized),
        )
    }

    @Test
    fun largest_onVideosStartsWithTheLargestVideo() {
        assertEquals(listOf("video"), select(kind = MediaTab.VIDEOS, browse = Browse.ALL, sort = SortOrder.LARGEST, from = sized))
    }

    @Test
    fun largest_worksWithinAPeriodToo() {
        val day = listOf(item("x", "2020-11-10", bytes = 10), item("y", "2024-11-10", bytes = 20), item("z", "2022-11-10", bytes = 30))
        assertEquals(listOf("z", "y", "x"), select(sort = SortOrder.LARGEST, from = day))
    }

    @Test
    fun folder_limitsEveryBrowseMode() {
        assertEquals(listOf("mid1", "big"), select(browse = Browse.ALL, folder = "WhatsApp Images", from = sized))
        assertEquals(listOf("small", "mid2", "undated").sorted(), select(browse = Browse.RANDOM, folder = "Camera", from = sized).sorted())
        assertEquals(emptyList<String>(), select(browse = Browse.ALL, folder = "Nowhere", from = sized))
    }

    @Test
    fun folder_combinesWithCategory() {
        val shots = listOf(
            item("s1", "2024-01-01", categories = setOf(PhotoCategory.SCREENSHOT), folder = "Screenshots"),
            item("s2", "2024-01-02", categories = setOf(PhotoCategory.SCREENSHOT), folder = "WhatsApp Images"),
            item("p", "2024-01-03", folder = "WhatsApp Images"),
        )
        assertEquals(
            listOf("s2"),
            select(browse = Browse.ALL, category = CategoryFilter.SCREENSHOTS, folder = "WhatsApp Images", from = shots),
        )
    }

    @Test
    fun folders_largestFirstWithCountsAndWithoutDecidedItems() {
        val photos = MediaSelection.base(sized, MediaTab.PHOTOS, CategoryFilter.ALL)
        assertEquals(
            listOf(
                FolderSummary("WhatsApp Images", 2, 9_500),
                FolderSummary("Camera", 3, 650),
                FolderSummary("Download", 1, 0),
            ),
            MediaSelection.folders(photos, emptySet()),
        )
        assertEquals(
            listOf(FolderSummary("Camera", 3, 650), FolderSummary("WhatsApp Images", 1, 500), FolderSummary("Download", 1, 0)),
            MediaSelection.folders(photos, setOf("big")),
        )
    }

    @Test
    fun folders_skipItemsWithoutAFolder() {
        assertTrue(MediaSelection.folders(library, emptySet()).isEmpty())
    }

    @Test
    fun undecidedBytes_sumsOnlyWhatIsLeft() {
        val photos = MediaSelection.base(sized, MediaTab.PHOTOS, CategoryFilter.ALL)
        assertEquals(10_150L, MediaSelection.undecidedBytes(photos, emptySet()))
        assertEquals(1_150L, MediaSelection.undecidedBytes(photos, setOf("big")))
    }

    @Test
    fun all_hasNoNextPeriod() {
        assertNull(MediaSelection.nextPeriod(sized, emptySet(), Browse.ALL, LocalDate.parse("2026-11-10"), zone))
    }
}
