package com.nuvio.app.core.network

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ServerConfigurationTest {
    private fun configuration(url: String, key: String) = ServerConfiguration(
        backendUrl = url,
        publishableKey = key,
        capabilities = ServerCapabilities(emailPasswordAuth = true, tvLogin = false),
        isCustom = false,
    )

    @Test
    fun accountBackendRequiresBothUrlAndKey() {
        assertFalse(configuration("", "").isConfigured)
        assertFalse(configuration("https://example.supabase.co", " ").isConfigured)
        assertFalse(configuration(" ", "publishable-key").isConfigured)
        assertTrue(configuration("https://example.supabase.co", "publishable-key").isConfigured)
    }
}
