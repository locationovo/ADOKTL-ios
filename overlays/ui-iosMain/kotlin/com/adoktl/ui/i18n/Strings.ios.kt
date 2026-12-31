package com.adoktl.ui.i18n

import com.adoktl.resources.ResourcePackManager
import platform.Foundation.NSLocale
import platform.Foundation.currentLocale
import platform.Foundation.languageCode

actual fun systemLanguageTag(): String {
    val lang = NSLocale.currentLocale.languageCode
    return if (lang.isNotBlank()) lang else "en"
}

actual fun languageNativeDisplayName(languageTag: String): String =
    when (languageTag.lowercase()) {
        "zh", "zh-cn", "zh_cn" -> "简体中文"
        "zh-tw", "zh_tw", "zh-hk", "zh_hk" -> "繁體中文"
        "ja", "ja-jp", "ja_jp" -> "日本語"
        "ko", "ko-kr", "ko_kr" -> "한국어"
        else -> "English"
    }

actual fun loadFullStringsForLanguage(resolvedLanguageCode: String): Map<String, String> {
    val folder = when (resolvedLanguageCode.lowercase()) {
        "zh", "zh-cn", "zh_cn" -> "values-zh-rCN"
        "zh-tw", "zh_tw" -> "values-zh-rTW"
        "ja", "ja-jp", "ja_jp" -> "values-ja"
        "ko", "ko-kr", "ko_kr" -> "values-ko"
        else -> "values"
    }
    return ResourcePackManager.loadI18nStrings(folder)
}
