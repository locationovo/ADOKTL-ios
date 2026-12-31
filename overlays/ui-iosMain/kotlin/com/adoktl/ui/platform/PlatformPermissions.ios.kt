package com.adoktl.ui.platform

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow

actual object PlatformPermissions {
    private val _status = MutableStateFlow(
        AndroidPermissionStatus(
            allFilesGranted = true,
            notificationGranted = false
        )
    )

    actual val isSupported: Boolean = false
    actual val status: StateFlow<AndroidPermissionStatus> = _status.asStateFlow()

    actual fun refresh() {}

    actual fun requestAllFilesAccess() {}

    actual fun requestNotificationPermission() {}
}
