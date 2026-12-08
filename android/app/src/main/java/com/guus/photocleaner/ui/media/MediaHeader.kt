package com.guus.photocleaner.ui.media

import androidx.annotation.DrawableRes
import androidx.annotation.StringRes
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.DropdownMenu
import androidx.compose.material3.DropdownMenuItem
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.FilledTonalIconButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.guus.photocleaner.R
import com.guus.photocleaner.ui.pro.LockBadge
import com.guus.photocleaner.ui.pro.Lockable
import com.guus.photocleaner.ui.sizeText
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

/** One option in a header dropdown. */
data class MenuOption<T>(val value: T, @param:StringRes val label: Int, @param:DrawableRes val icon: Int)

val TabOptions = listOf(
    MenuOption(MediaTab.PHOTOS, R.string.media_tab_photos, R.drawable.ic_image),
    MenuOption(MediaTab.VIDEOS, R.string.media_tab_videos, R.drawable.ic_videocam),
    MenuOption(MediaTab.DUPLICATES, R.string.media_tab_duplicates, R.drawable.ic_filter_none),
)

val BrowseOptions = listOf(
    MenuOption(Browse.RANDOM, R.string.media_browse_random, R.drawable.ic_shuffle),
    MenuOption(Browse.DAY, R.string.media_browse_day, R.drawable.ic_calendar_today),
    MenuOption(Browse.MONTH, R.string.media_browse_month, R.drawable.ic_calendar_today),
    MenuOption(Browse.YEAR, R.string.media_browse_year, R.drawable.ic_calendar_today),
    MenuOption(Browse.ALL, R.string.media_browse_all, R.drawable.ic_photo_library),
)

val SortOptions = listOf(
    SortOrder.NEWEST to R.string.media_sort_newest,
    SortOrder.OLDEST to R.string.media_sort_oldest,
    SortOrder.LARGEST to R.string.media_sort_largest,
)

val CategoryOptions = listOf(
    MenuOption(CategoryFilter.ALL, R.string.media_category_all, R.drawable.ic_grid_view),
    MenuOption(CategoryFilter.SCREENSHOTS, R.string.media_category_screenshots, R.drawable.ic_screenshot),
    MenuOption(CategoryFilter.FAVORITES, R.string.media_category_favorites, R.drawable.ic_favorite),
    MenuOption(CategoryFilter.PANORAMAS, R.string.media_category_panoramas, R.drawable.ic_panorama),
)

/**
 * Top row: the photo source menu (leading, as on iOS), "scan again" for a NAS, the grid/deck
 * toggle and the number of items in the trash, which opens it.
 */
@Composable
fun MediaTopBar(
    showGridToggle: Boolean,
    gridMode: Boolean,
    onToggleGrid: () -> Unit,
    trashCount: Int,
    onOpenTrash: () -> Unit,
    sourceMenu: @Composable () -> Unit = {},
    onRescan: (() -> Unit)? = null,
    /** Free user: the toggle shows a lock and opens the Pro sheet. */
    gridLocked: Boolean = false,
) {
    Row(
        Modifier.fillMaxWidth().padding(horizontal = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.End,
    ) {
        sourceMenu()
        Spacer(Modifier.weight(1f))
        if (onRescan != null) {
            IconButton(onClick = onRescan) {
                Icon(painterResource(R.drawable.ic_refresh), contentDescription = stringResource(R.string.media_rescan))
            }
        }
        if (showGridToggle) {
            Lockable(gridLocked) {
                IconButton(onClick = onToggleGrid) {
                    Icon(
                        painterResource(if (gridMode) R.drawable.ic_crop_portrait else R.drawable.ic_grid_view),
                        contentDescription = stringResource(if (gridMode) R.string.media_show_deck else R.string.media_show_grid),
                    )
                }
            }
        }
        if (trashCount > 0) {
            val description = stringResource(R.string.media_open_trash, trashCount)
            TextButton(onClick = onOpenTrash, modifier = Modifier.semantics { contentDescription = description }) {
                Icon(
                    painterResource(R.drawable.ic_delete),
                    contentDescription = null,
                    tint = MaterialTheme.colorScheme.onSurfaceVariant,
                    modifier = Modifier.size(20.dp),
                )
                Spacer(Modifier.width(4.dp))
                Text(trashCount.toString(), color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
    }
}

/**
 * Row of dropdown chips: kind, browse mode, (photos only) category and the folder filter.
 * Scrolls horizontally.
 */
@Composable
fun MediaChips(
    tab: MediaTab,
    browse: Browse,
    category: CategoryFilter,
    onTab: (MediaTab) -> Unit,
    onBrowse: (Browse) -> Unit,
    onCategory: (CategoryFilter) -> Unit,
    /** False for a NAS: plain files have no screenshot/favourite/panorama flags. */
    showCategory: Boolean = true,
    /** Options that need Pro: shown with a lock; choosing one is still reported to the caller. */
    lockedTab: (MediaTab) -> Boolean = { false },
    lockedBrowse: (Browse) -> Boolean = { false },
    /** Folders to filter on, largest first (specs/free-up-space.md); the chip hides when empty. */
    folders: List<FolderSummary> = emptyList(),
    folder: String? = null,
    onFolder: (String?) -> Unit = {},
) {
    Row(
        Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()).padding(horizontal = 16.dp),
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        DropdownChip(TabOptions, tab, onTab, lockedTab)
        if (tab != MediaTab.DUPLICATES) DropdownChip(BrowseOptions, browse, onBrowse, lockedBrowse)
        if (tab == MediaTab.PHOTOS && showCategory) DropdownChip(CategoryOptions, category, onCategory)
        if (tab != MediaTab.DUPLICATES && (folders.size > 1 || folder != null)) FolderChip(folders, folder, onFolder)
    }
}

@Composable
private fun ChipSurface(label: String, @DrawableRes icon: Int, onClick: () -> Unit) {
    Surface(
        onClick = onClick,
        shape = RoundedCornerShape(50),
        color = MaterialTheme.colorScheme.primaryContainer,
        contentColor = MaterialTheme.colorScheme.primary,
    ) {
        Row(
            Modifier.padding(horizontal = 12.dp, vertical = 8.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Icon(painterResource(icon), contentDescription = null, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(6.dp))
            Text(
                label,
                style = MaterialTheme.typography.labelLarge,
                fontWeight = FontWeight.Medium,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.widthIn(max = 180.dp),
            )
            Icon(painterResource(R.drawable.ic_expand_more), contentDescription = null, modifier = Modifier.size(18.dp))
        }
    }
}

/** The folder filter: "All folders" plus each folder with its count and size (AC 10). */
@Composable
private fun FolderChip(folders: List<FolderSummary>, selected: String?, onSelect: (String?) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        ChipSurface(selected ?: stringResource(R.string.media_folder_all), R.drawable.ic_folder) { open = true }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            DropdownMenuItem(
                text = { Text(stringResource(R.string.media_folder_all)) },
                trailingIcon = { if (selected == null) Icon(painterResource(R.drawable.ic_check), contentDescription = null) },
                onClick = {
                    open = false
                    onSelect(null)
                },
            )
            folders.forEach { summary ->
                val detail = listOfNotNull(summary.count.toString(), sizeText(summary.bytes)).joinToString(" · ")
                DropdownMenuItem(
                    text = {
                        Column {
                            Text(summary.name, maxLines = 1, overflow = TextOverflow.Ellipsis)
                            Text(
                                detail,
                                style = MaterialTheme.typography.bodySmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                        }
                    },
                    trailingIcon = { if (summary.name == selected) Icon(painterResource(R.drawable.ic_check), contentDescription = null) },
                    onClick = {
                        open = false
                        onSelect(summary.name)
                    },
                )
            }
        }
    }
}

@Composable
private fun <T> DropdownChip(
    options: List<MenuOption<T>>,
    selected: T,
    onSelect: (T) -> Unit,
    locked: (T) -> Boolean = { false },
) {
    var open by remember { mutableStateOf(false) }
    val current = options.first { it.value == selected }
    Box {
        ChipSurface(stringResource(current.label), current.icon) { open = true }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            options.forEach { option ->
                DropdownMenuItem(
                    text = { Text(stringResource(option.label)) },
                    leadingIcon = { Icon(painterResource(option.icon), contentDescription = null) },
                    trailingIcon = {
                        when {
                            option.value == selected -> Icon(painterResource(R.drawable.ic_check), contentDescription = null)
                            locked(option.value) -> Icon(
                                painterResource(R.drawable.ic_lock),
                                contentDescription = stringResource(R.string.pro_locked),
                                tint = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.size(18.dp),
                            )
                        }
                    },
                    onClick = {
                        open = false
                        onSelect(option.value)
                    },
                )
            }
        }
    }
}

/** Previous/next period, the period title (opens a date picker), back to now and sort order. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PeriodBar(
    title: String,
    date: LocalDate,
    showBackToNow: Boolean,
    @StringRes backToNowLabel: Int,
    sort: SortOrder,
    onShift: (Int) -> Unit,
    onPickDate: (LocalDate) -> Unit,
    onBackToNow: () -> Unit,
    onSort: (SortOrder) -> Unit,
    /** Free user: previous/next and the date picker show a lock and call [onLocked] instead. */
    locked: Boolean = false,
    onLocked: () -> Unit = {},
) {
    var picking by remember { mutableStateOf(false) }

    Row(Modifier.fillMaxWidth().padding(horizontal = 8.dp), verticalAlignment = Alignment.CenterVertically) {
        Lockable(locked) {
            IconButton(onClick = { if (locked) onLocked() else onShift(-1) }) {
                Icon(painterResource(R.drawable.ic_chevron_left), stringResource(R.string.media_previous), tint = MaterialTheme.colorScheme.primary)
            }
        }
        TextButton(
            onClick = { if (locked) onLocked() else picking = true },
            modifier = Modifier.weight(1f),
            contentPadding = PaddingValues(horizontal = 4.dp),
        ) {
            Icon(painterResource(R.drawable.ic_calendar_today), contentDescription = null, modifier = Modifier.size(18.dp))
            Spacer(Modifier.width(6.dp))
            // Long titles ("12 november") next to the back-to-now button shrink instead of wrapping.
            Text(
                title,
                style = MaterialTheme.typography.titleLarge,
                fontWeight = FontWeight.Bold,
                color = MaterialTheme.colorScheme.onSurface,
                maxLines = 1,
                autoSize = TextAutoSize.StepBased(minFontSize = 14.sp, maxFontSize = 22.sp, stepSize = 1.sp),
            )
        }
        Lockable(locked) {
            IconButton(onClick = { if (locked) onLocked() else onShift(1) }) {
                Icon(painterResource(R.drawable.ic_chevron_right), stringResource(R.string.media_next), tint = MaterialTheme.colorScheme.primary)
            }
        }
        if (showBackToNow) {
            OutlinedButton(onClick = onBackToNow, contentPadding = PaddingValues(horizontal = 12.dp)) {
                Text(stringResource(backToNowLabel), maxLines = 1)
            }
        }
        SortButton(sort, onSort)
    }

    if (picking) {
        val state = rememberDatePickerState(
            initialSelectedDateMillis = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli(),
        )
        DatePickerDialog(
            onDismissRequest = { picking = false },
            confirmButton = {
                TextButton(onClick = {
                    picking = false
                    state.selectedDateMillis?.let {
                        onPickDate(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate())
                    }
                }) { Text(stringResource(R.string.media_ok)) }
            },
            dismissButton = { TextButton(onClick = { picking = false }) { Text(stringResource(R.string.media_cancel)) } },
        ) {
            Column { DatePicker(state = state, title = { Text(stringResource(R.string.media_pick_date), Modifier.padding(16.dp)) }) }
        }
    }
}

/** The sort order menu: newest, oldest or largest first. */
@Composable
fun SortButton(sort: SortOrder, onSort: (SortOrder) -> Unit) {
    var open by remember { mutableStateOf(false) }
    Box {
        FilledTonalIconButton(onClick = { open = true }) {
            Icon(painterResource(R.drawable.ic_swap_vert), stringResource(R.string.media_sort))
        }
        DropdownMenu(expanded = open, onDismissRequest = { open = false }) {
            SortOptions.forEach { (value, label) ->
                DropdownMenuItem(
                    text = { Text(stringResource(label)) },
                    trailingIcon = { if (value == sort) Icon(painterResource(R.drawable.ic_check), null) },
                    onClick = {
                        open = false
                        onSort(value)
                    },
                )
            }
        }
    }
}

/**
 * Header for "Alles" (no period): how many items are left and how much space they take, plus
 * the sort order (specs/free-up-space.md AC 8).
 */
@Composable
fun AllBar(count: Int, bytes: Long, itemNoun: String, sort: SortOrder, onSort: (SortOrder) -> Unit) {
    Row(
        Modifier.fillMaxWidth().padding(start = 16.dp, end = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        val size = sizeText(bytes)
        Text(
            if (size == null) stringResource(R.string.grid_count, count, itemNoun) else stringResource(R.string.media_all_summary, count, itemNoun, size),
            style = MaterialTheme.typography.titleMedium,
            fontWeight = FontWeight.Bold,
            modifier = Modifier.weight(1f),
        )
        SortButton(sort, onSort)
    }
}

/**
 * One-line card above the deck: "Start with your largest files" with the space they take.
 * Tapping it opens "Alles" + "Grootste eerst" (Pro); the cross hides it for good (AC 16, 18).
 */
@Composable
fun SpaceCard(bytes: Long, itemNoun: String, locked: Boolean, onOpen: () -> Unit, onHide: () -> Unit) {
    val size = sizeText(bytes) ?: return
    Surface(
        onClick = onOpen,
        shape = RoundedCornerShape(16.dp),
        color = MaterialTheme.colorScheme.primaryContainer,
        contentColor = MaterialTheme.colorScheme.primary,
        modifier = Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 4.dp),
    ) {
        Row(Modifier.padding(start = 14.dp, top = 6.dp, bottom = 6.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(painterResource(R.drawable.ic_hard_drive), contentDescription = null, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(10.dp))
            Column(Modifier.weight(1f)) {
                Text(stringResource(R.string.space_card_title), style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold)
                Text(
                    stringResource(R.string.space_card_detail, size, itemNoun),
                    style = MaterialTheme.typography.bodySmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
            }
            if (locked) LockBadge() else Icon(painterResource(R.drawable.ic_chevron_right), contentDescription = null)
            IconButton(onClick = onHide) {
                Icon(painterResource(R.drawable.ic_close), stringResource(R.string.space_card_hide), modifier = Modifier.size(18.dp))
            }
        }
    }
}
