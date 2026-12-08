package com.guus.photocleaner.ui

import android.content.Context
import android.text.format.Formatter
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext

/**
 * A file size in the system's short format ("4.2 MB", "1,2 GB"), or null when the size is
 * unknown (0 or less), so the UI never shows "0 MB" (specs/free-up-space.md).
 */
fun formatSize(context: Context, bytes: Long): String? =
    if (bytes <= 0) null else Formatter.formatShortFileSize(context, bytes)

@Composable
fun sizeText(bytes: Long): String? = formatSize(LocalContext.current, bytes)
