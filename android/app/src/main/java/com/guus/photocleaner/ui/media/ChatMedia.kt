package com.guus.photocleaner.ui.media

/**
 * Folders that chat apps write their media to (WhatsApp Images, Telegram Video, ...). On
 * Android the chat shows such a file from that folder, so deleting it leaves "media not
 * available" in the chat (specs/free-up-space.md, Edge cases).
 */
object ChatMedia {
    private val chatApp = Regex("whatsapp|telegram|signal|messenger|viber", RegexOption.IGNORE_CASE)

    fun isChatFolder(folder: String?): Boolean = folder != null && chatApp.containsMatchIn(folder)
}
