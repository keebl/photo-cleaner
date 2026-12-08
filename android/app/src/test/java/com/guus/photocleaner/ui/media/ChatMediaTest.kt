package com.guus.photocleaner.ui.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ChatMediaTest {
    @Test
    fun chatAppFolders_areRecognised() {
        listOf("WhatsApp Images", "WhatsApp Video", "WhatsApp Animated Gifs", "Telegram Images", "Signal").forEach {
            assertTrue(it, ChatMedia.isChatFolder(it))
        }
    }

    @Test
    fun otherFolders_areNot() {
        listOf("Camera", "Screenshots", "Download", "DCIM").forEach { assertFalse(it, ChatMedia.isChatFolder(it)) }
        assertFalse(ChatMedia.isChatFolder(null))
    }
}
