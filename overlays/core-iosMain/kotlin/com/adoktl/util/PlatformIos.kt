package com.adoktl.util

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlin.concurrent.AtomicInt
import platform.Foundation.NSMutableURLRequest
import platform.Foundation.NSProcessInfo
import platform.Foundation.NSString
import platform.Foundation.NSURL
import platform.Foundation.NSURLSession
import platform.Foundation.NSURLSessionConfiguration
import platform.Foundation.NSUTF8StringEncoding
import platform.Foundation.create
import platform.darwin.DISPATCH_TIME_NOW
import platform.darwin.dispatch_semaphore_create
import platform.darwin.dispatch_semaphore_signal
import platform.darwin.dispatch_semaphore_wait
import platform.darwin.dispatch_time
import kotlin.system.getTimeMillis

@Suppress("DEPRECATION")
actual fun currentTimeMillis(): Long = getTimeMillis()

@OptIn(ExperimentalForeignApi::class)
actual fun httpGetText(url: String, headers: Map<String, String>): String {
    val nsUrl = NSURL.URLWithString(url) ?: return ""
    val config = NSURLSessionConfiguration.ephemeralSessionConfiguration()
    val session = NSURLSession.sessionWithConfiguration(config)
    val request = NSMutableURLRequest.requestWithURL(nsUrl)

    for ((k, v) in headers) {
        request.setValue(v, forHTTPHeaderField = k)
    }

    var result = ""
    val sem = dispatch_semaphore_create(0L)
    val task = session.dataTaskWithRequest(
        request,
        completionHandler = { data, _, _ ->
            if (data != null) {
                val text = NSString.create(data = data, encoding = NSUTF8StringEncoding) as String?
                if (text != null) result = text
            }
            dispatch_semaphore_signal(sem)
        }
    )
    task.resume()
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 30_000_000_000L))
    session.invalidateAndCancel()
    return result
}

actual fun availableParallelism(): Int =
    NSProcessInfo.processInfo.activeProcessorCount.toInt().coerceAtLeast(1)

actual fun runParallelWorkers(workerCount: Int, block: (workerIndex: Int) -> Unit) {
    if (workerCount <= 1) {
        for (i in 0 until workerCount) block(i)
        return
    }
    runBlocking {
        val jobs = (0 until workerCount).map { i ->
            launch(Dispatchers.Default) { block(i) }
        }
        jobs.forEach { it.join() }
    }
}

actual class AtomicCounter actual constructor(initial: Int) {
    private val value = AtomicInt(initial)
    actual fun get(): Int = value.value
    actual fun incrementAndGet(): Int = value.addAndGet(1)
    actual fun addAndGet(delta: Int): Int = value.addAndGet(delta)
}

actual class MonotonicProgress actual constructor(
    total: Int,
    callback: (done: Int, total: Int) -> Unit
) {
    private val totalCount = total
    private val onProgress = callback
    private var done = 0
    actual fun add(delta: Int) {
        done = (done + delta).coerceAtMost(totalCount)
        onProgress(done, totalCount)
    }
    actual fun finish() {
        done = totalCount
        onProgress(totalCount, totalCount)
    }
}
