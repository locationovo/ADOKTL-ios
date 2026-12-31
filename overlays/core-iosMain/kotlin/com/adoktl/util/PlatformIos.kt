package com.adoktl.util

import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.addressOf
import kotlinx.cinterop.usePinned
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlin.concurrent.AtomicInt
import platform.Foundation.NSData
import platform.Foundation.NSDate
import platform.Foundation.NSError
import platform.Foundation.NSMutableURLRequest
import platform.Foundation.NSMutableData
import platform.Foundation.NSOperationQueue
import platform.Foundation.NSProcessInfo
import platform.Foundation.NSURL
import platform.Foundation.NSURLSession
import platform.Foundation.NSURLSessionConfiguration
import platform.Foundation.NSURLSessionDataDelegateProtocol
import platform.Foundation.NSURLSessionDataTask
import platform.Foundation.NSURLSessionTask
import platform.Foundation.addValue
import platform.Foundation.appendData
import platform.Foundation.timeIntervalSince1970
import platform.darwin.DISPATCH_TIME_NOW
import platform.darwin.NSObject
import platform.darwin.dispatch_semaphore_create
import platform.darwin.dispatch_semaphore_signal
import platform.darwin.dispatch_semaphore_wait
import platform.darwin.dispatch_time
import platform.posix.memcpy

actual fun currentTimeMillis(): Long =
    (NSDate().timeIntervalSince1970 * 1000.0).toLong()

@OptIn(ExperimentalForeignApi::class)
actual fun httpGetText(url: String, headers: Map<String, String>): String {
    val nsUrl = NSURL.URLWithString(url) ?: return ""
    val config = NSURLSessionConfiguration.ephemeralSessionConfiguration()
    val buffer = NSMutableData()
    var result = ""
    val sem = dispatch_semaphore_create(0L)

    val delegate = object : NSObject(), NSURLSessionDataDelegateProtocol {
        override fun URLSession(
            session: NSURLSession,
            dataTask: NSURLSessionDataTask,
            didReceiveData: NSData
        ) {
            buffer.appendData(didReceiveData)
        }

        override fun URLSession(
            session: NSURLSession,
            task: NSURLSessionTask,
            didCompleteWithError: NSError?
        ) {
            if (didCompleteWithError == null) {
                val bytes = buffer.toByteArray()
                if (bytes.isNotEmpty()) {
                    result = bytes.decodeToString()
                }
            }
            dispatch_semaphore_signal(sem)
        }
    }

    val session = NSURLSession.sessionWithConfiguration(
        configuration = config,
        delegate = delegate,
        delegateQueue = NSOperationQueue.mainQueue
    )
    val request: NSMutableURLRequest = NSMutableURLRequest.requestWithURL(nsUrl)

    for ((k, v) in headers) {
        request.addValue(v, forHTTPHeaderField = k)
    }

    session.dataTaskWithRequest(request).resume()
    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 30_000_000_000L))
    session.invalidateAndCancel()
    return result
}

@OptIn(ExperimentalForeignApi::class)
private fun NSData.toByteArray(): ByteArray {
    val len = length.toInt()
    if (len <= 0) return ByteArray(0)
    val out = ByteArray(len)
    out.usePinned { pinned ->
        memcpy(pinned.addressOf(0), bytes, length)
    }
    return out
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
