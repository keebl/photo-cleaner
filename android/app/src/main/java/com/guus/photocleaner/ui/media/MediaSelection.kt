package com.guus.photocleaner.ui.media

import com.guus.photocleaner.model.PhotoAsset
import com.guus.photocleaner.model.PhotoCategory
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.random.Random

/** What the Media tab shows. Port of iOS `MediaTab`. */
enum class MediaTab { PHOTOS, VIDEOS, DUPLICATES }

/**
 * How to browse photos and videos. Port of iOS `Browse`. [ALL] is the whole library without a
 * period (specs/free-up-space.md), mostly used with [SortOrder.LARGEST].
 */
enum class Browse { RANDOM, DAY, MONTH, YEAR, ALL }

/** Order within a deck or grid; not used for [Browse.RANDOM]. */
enum class SortOrder { NEWEST, OLDEST, LARGEST }

/** One folder (MediaStore bucket or NAS folder) in the folder filter, with what it holds. */
data class FolderSummary(val name: String, val count: Int, val bytes: Long)

/** Category filter for photos (spec: no Selfies on Android). Port of iOS `CategoryFilter`. */
enum class CategoryFilter(val category: PhotoCategory?) {
    ALL(null),
    SCREENSHOTS(PhotoCategory.SCREENSHOT),
    FAVORITES(PhotoCategory.FAVORITE),
    PANORAMAS(PhotoCategory.PANORAMA),
}

/** Pure selection logic behind the Media tab, ported from iOS `MediaView`. */
object MediaSelection {

    /**
     * Items for the deck or grid: photos or videos, the category (photos only) and [folder],
     * then either a shuffle for [Browse.RANDOM], the whole set for [Browse.ALL], or the period
     * around [date], ordered by [sort]. Items without any date only appear in random browsing
     * and in [Browse.ALL].
     */
    fun select(
        all: List<PhotoAsset>,
        tab: MediaTab,
        browse: Browse,
        category: CategoryFilter,
        date: LocalDate,
        zone: ZoneId,
        sort: SortOrder,
        seed: Long,
        folder: String? = null,
    ): List<PhotoAsset> {
        val base = base(all, tab, category, folder)
        if (browse == Browse.RANDOM) return base.shuffled(Random(seed))
        val chosen = if (browse == Browse.ALL) {
            base
        } else {
            base.filter { asset ->
                val d = asset.localDate(zone) ?: return@filter false
                when (browse) {
                    Browse.DAY -> d.monthValue == date.monthValue && d.dayOfMonth == date.dayOfMonth
                    Browse.MONTH -> d.monthValue == date.monthValue
                    Browse.YEAR -> d.year == date.year
                    Browse.RANDOM, Browse.ALL -> true
                }
            }
        }
        return sorted(chosen, sort)
    }

    /**
     * [items] in [sort] order. Newest/oldest go by browse date (undated last); largest goes by
     * size, ties newest first, unknown sizes (0) last (specs/free-up-space.md AC 7).
     */
    fun sorted(items: List<PhotoAsset>, sort: SortOrder): List<PhotoAsset> = when (sort) {
        SortOrder.NEWEST -> items.sortedWith(compareByDescending<PhotoAsset, Long?>(nullsFirst<Long>()) { it.browseDateMillis })
        SortOrder.OLDEST -> items.sortedWith(compareBy<PhotoAsset, Long?>(nullsLast<Long>()) { it.browseDateMillis })
        SortOrder.LARGEST -> items.sortedWith(
            compareByDescending<PhotoAsset> { it.byteSize }
                .thenByDescending { it.browseDateMillis ?: Long.MIN_VALUE },
        )
    }

    /**
     * Photos or videos (empty for duplicates), with the category applied to photos and, when
     * [folder] is set, only the items in that folder.
     */
    fun base(
        all: List<PhotoAsset>,
        tab: MediaTab,
        category: CategoryFilter,
        folder: String? = null,
    ): List<PhotoAsset> {
        val wanted = category.category
        val kind = when (tab) {
            MediaTab.PHOTOS -> all.filter { !it.isVideo && (wanted == null || wanted in it.categories) }
            MediaTab.VIDEOS -> all.filter { it.isVideo }
            MediaTab.DUPLICATES -> emptyList()
        }
        return if (folder == null) kind else kind.filter { it.folder == folder }
    }

    /**
     * The folders in [items] that still hold undecided items, largest total size first (ties by
     * name), for the folder filter (AC 10). Items without a folder are left out.
     */
    fun folders(items: List<PhotoAsset>, decidedIds: Set<String>): List<FolderSummary> =
        items.asSequence()
            .filter { it.folder != null && it.id !in decidedIds }
            .groupBy { it.folder!! }
            .map { (name, inFolder) -> FolderSummary(name, inFolder.size, inFolder.sumOf { it.byteSize }) }
            .sortedWith(compareByDescending<FolderSummary> { it.bytes }.thenBy { it.name })

    /** Total size of [items] that are not in [decidedIds]; unknown sizes count as 0. */
    fun undecidedBytes(items: List<PhotoAsset>, decidedIds: Set<String>): Long =
        items.sumOf { if (it.id in decidedIds) 0L else it.byteSize }

    /**
     * The next period after [date] that still has undecided items in [base], wrapping around
     * the calendar (day, month) or to the earliest year; null when nothing is left.
     */
    fun nextPeriod(
        base: List<PhotoAsset>,
        decidedIds: Set<String>,
        browse: Browse,
        date: LocalDate,
        zone: ZoneId,
    ): LocalDate? {
        val dates = base.filter { it.id !in decidedIds }.mapNotNull { it.localDate(zone) }
        if (dates.isEmpty()) return null
        return when (browse) {
            Browse.RANDOM, Browse.ALL -> null
            Browse.DAY -> {
                val keys = dates.mapTo(HashSet()) { it.monthValue * 100 + it.dayOfMonth }
                (1..366).asSequence()
                    .map { date.plusDays(it.toLong()) }
                    .firstOrNull { it.monthValue * 100 + it.dayOfMonth in keys }
            }
            Browse.MONTH -> {
                val months = dates.mapTo(HashSet()) { it.monthValue }
                (1..12).asSequence()
                    .map { date.plusMonths(it.toLong()) }
                    .firstOrNull { it.monthValue in months }
            }
            Browse.YEAR -> {
                val years = dates.mapTo(HashSet()) { it.year }
                val target = years.filter { it > date.year }.minOrNull()
                    ?: years.filter { it < date.year }.minOrNull()
                    ?: return null
                date.withYear(target)
            }
        }
    }

    /** Moves [date] by [delta] days, months or years. */
    fun shift(date: LocalDate, browse: Browse, delta: Int): LocalDate = when (browse) {
        Browse.DAY, Browse.RANDOM, Browse.ALL -> date.plusDays(delta.toLong())
        Browse.MONTH -> date.plusMonths(delta.toLong())
        Browse.YEAR -> date.plusYears(delta.toLong())
    }

    /** Whether [date] is in the same day/month/year as [today] (the "back to now" check). */
    fun isCurrentPeriod(date: LocalDate, browse: Browse, today: LocalDate): Boolean = when (browse) {
        Browse.DAY -> date == today
        Browse.MONTH -> date.year == today.year && date.monthValue == today.monthValue
        Browse.YEAR -> date.year == today.year
        Browse.RANDOM, Browse.ALL -> true
    }

    private fun PhotoAsset.localDate(zone: ZoneId): LocalDate? =
        browseDateMillis?.let { Instant.ofEpochMilli(it).atZone(zone).toLocalDate() }
}
