package com.adoktl.ui

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.window.ComposeUIViewController
import platform.UIKit.UIViewController

fun MainViewController(): UIViewController = ComposeUIViewController {
    var isFullscreen by remember { mutableStateOf(false) }

    ADOKTLApp(
        isFullscreen = isFullscreen,
        onToggleFullscreen = {
            isFullscreen = !isFullscreen
        }
    )
}
