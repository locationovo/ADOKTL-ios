package com.adoktl.settings

import platform.Foundation.NSUserDefaults

actual object SettingsStore {

    private const val KEY = "com.adoktl.settings"

    actual fun load(): AppSettings {
        val ud = NSUserDefaults.standardUserDefaults
        val raw = ud.stringForKey(KEY)
        return AppSettingsCodec.decodeOrDefault(raw)
    }

    actual fun save(settings: AppSettings) {
        val raw = AppSettingsCodec.encode(settings)
        val ud = NSUserDefaults.standardUserDefaults
        ud.setObject(raw, forKey = KEY)
        ud.synchronize()
    }
}
