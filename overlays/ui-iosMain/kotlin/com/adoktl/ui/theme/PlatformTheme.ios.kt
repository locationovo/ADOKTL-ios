package com.adoktl.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.text.font.FontFamily
import platform.UIKit.UIApplication
import platform.UIKit.UIStatusBarStyleDarkContent
import platform.UIKit.UIStatusBarStyleLightContent
import platform.UIKit.setStatusBarStyle

@Composable
actual fun rememberPlatformColorScheme(
    darkTheme: Boolean,
    dynamicColor: Boolean,
    preset: ThemePreset
): ColorScheme {
    val seed = preset.seedColor
    return if (darkTheme) {
        darkColorScheme(
            primary = seed,
            secondary = seed.copy(alpha = 0.8f),
            tertiary = seed.copy(alpha = 0.65f)
        )
    } else {
        lightColorScheme(
            primary = seed,
            secondary = seed.copy(alpha = 0.8f),
            tertiary = seed.copy(alpha = 0.65f)
        )
    }
}

@Composable
actual fun rememberPlatformFontFamily(): FontFamily = FontFamily.SansSerif

@Composable
actual fun rememberAppIconPainter(): Painter? = null

@Composable
actual fun SyncPlatformSystemBars(darkTheme: Boolean) {
    val style = if (darkTheme) UIStatusBarStyleLightContent else UIStatusBarStyleDarkContent
    UIApplication.sharedApplication.setStatusBarStyle(style, animated = false)
}

actual fun supportsDynamicColor(): Boolean = false

actual fun supportsDirectX(): Boolean = false

actual fun supportsVulkan(): Boolean = false
