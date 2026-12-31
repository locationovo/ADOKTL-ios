package com.adoktl.ui

import androidx.compose.material3.Text
import androidx.compose.ui.window.ComposeUIViewController
import kotlinx.cinterop.ExperimentalForeignApi
import platform.Foundation.NSDocumentDirectory
import platform.Foundation.NSFileManager
import platform.Foundation.NSLog
import platform.Foundation.NSSearchPathForDirectoriesInDomains
import platform.Foundation.NSString
import platform.Foundation.NSUTF8StringEncoding
import platform.Foundation.NSUserDomainMask
import platform.Foundation.create
import platform.Foundation.writeToFile
import platform.UIKit.UIViewController
import kotlin.experimental.ExperimentalNativeApi

@OptIn(ExperimentalNativeApi::class, ExperimentalForeignApi::class)
private fun installCrashHook() {
    setUnhandledExceptionHook { throwable ->
        val details = buildString {
            appendLine("=== Kotlin/Native Unhandled Exception ===")
            appendLine("Class: ${throwable::class.qualifiedName ?: throwable::class.simpleName}")
            appendLine("Message: ${throwable.message}")
            appendLine("StackTrace:")
            appendLine(throwable.stackTraceToString())
        }
        NSLog("%@", details)

        val paths = NSSearchPathForDirectoriesInDomains(
            NSDocumentDirectory,
            NSUserDomainMask,
            true
        )
        val docsDir = paths.firstOrNull() as? String
        if (docsDir != null) {
            val filePath = "$docsDir/kotlin_uncaught_exception.log"
            NSFileManager.defaultManager.createDirectoryAtPath(
                docsDir,
                withIntermediateDirectories = true,
                attributes = null,
                error = null
            )
            val nsStr = NSString.create(string = details)
            nsStr.writeToFile(filePath, atomically = true, encoding = NSUTF8StringEncoding, error = null)
        }
    }
}

fun MainViewController(): UIViewController {
    installCrashHook()
    return ComposeUIViewController {
        Text("Hello Compose")
    }
}
