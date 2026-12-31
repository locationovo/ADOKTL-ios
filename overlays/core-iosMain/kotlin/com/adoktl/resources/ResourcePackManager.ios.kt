package com.adoktl.resources

import kotlinx.cinterop.BooleanVar
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.addressOf
import kotlinx.cinterop.alloc
import kotlinx.cinterop.memScoped
import kotlinx.cinterop.ptr
import kotlinx.cinterop.usePinned
import kotlinx.cinterop.value
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlin.concurrent.AtomicInt
import platform.Foundation.NSBundle
import platform.Foundation.NSData
import platform.Foundation.NSFileManager
import platform.Foundation.NSString
import platform.Foundation.NSUTF8StringEncoding
import platform.Foundation.create
import platform.posix.memcpy

actual object ResourcePackManager {

    private val _state = MutableStateFlow(ResourcePackState())
    private val initialized = AtomicInt(0)

    actual val state: StateFlow<ResourcePackState> = _state

    actual fun initializeIfNeeded() {
        if (initialized.compareAndSet(0, 1)) {
            _state.value = scanBundled()
        }
    }

    actual fun refreshState(): ResourcePackState {
        _state.value = scanBundled()
        return _state.value
    }

    actual fun openAssetBytes(relativePath: String): ByteArray? {
        val root = resourceRoot() ?: return null
        val data = NSFileManager.defaultManager.contentsAtPath("$root/$relativePath") ?: return null
        return data.toByteArray()
    }

    @OptIn(ExperimentalForeignApi::class)
    actual fun readTextAsset(relativePath: String): String? {
        val root = resourceRoot() ?: return null
        return NSString.create(
            contentsOfFile = "$root/$relativePath",
            encoding = NSUTF8StringEncoding,
            error = null
        ) as String?
    }

    actual fun listRelativeFiles(prefix: String): List<String> {
        val root = resourceRoot() ?: return emptyList()
        val clean = prefix.trimEnd('/')
        val startDir = if (clean.isEmpty()) root else "$root/$clean"
        val fm = NSFileManager.defaultManager
        if (!dirExists(fm, startDir)) return emptyList()
        val enumerator = fm.enumeratorAtPath(startDir) ?: return emptyList()
        val out = ArrayList<String>()
        while (true) {
            val item = enumerator.nextObject() as? String ?: break
            val full = "$startDir/$item"
            if (!dirExists(fm, full)) {
                out.add(if (clean.isEmpty()) item else "$clean/$item")
            }
        }
        return out
    }

    actual fun loadI18nStrings(languageFolder: String): Map<String, String> {
        val xml = readTextAsset("i18n/$languageFolder/strings.xml") ?: return emptyMap()
        return XmlStringsParser.parse(xml)
    }

    actual fun installFromLocalPath(path: String): ResourcePackState = _state.value

    actual fun downloadAndInstall(
        url: String,
        isCancelled: () -> Boolean,
        onProgress: (ResourceTransferProgress) -> Unit
    ): ResourcePackState = _state.value

    actual fun clearExternalOverride(): ResourcePackState = _state.value
}

private fun resourceRoot(): String? = NSBundle.mainBundle.resourcePath

@OptIn(ExperimentalForeignApi::class)
private fun dirExists(fm: NSFileManager, path: String): Boolean = memScoped {
    val isDir = alloc<BooleanVar>()
    fm.fileExistsAtPath(path, isDirectory = isDir.ptr) && isDir.value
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

private fun scanBundled(): ResourcePackState {
    val root = resourceRoot() ?: return ResourcePackState()
    val hasAssets = hasAnyFile(root, "assets")
    val hasSounds = hasAnyFile(root, "sounds")
    val hasI18n = hasAnyFile(root, "i18n")
    if (!hasAssets && !hasSounds && !hasI18n) return ResourcePackState()

    val available = if (hasI18n) discoverLanguages(root) else emptyList()
    val count = countFiles(root, "assets") + countFiles(root, "sounds") + countFiles(root, "i18n")

    return ResourcePackState(
        source = ResourceSource.BUNDLED,
        versionTag = "bundled",
        hasBundledFallback = true,
        hasExternalOverride = false,
        activeFileCount = count,
        availableLanguages = available
    )
}

private fun hasAnyFile(root: String, subdir: String): Boolean {
    val fm = NSFileManager.defaultManager
    val path = "$root/$subdir"
    if (!dirExists(fm, path)) return false
    val enumerator = fm.enumeratorAtPath(path) ?: return false
    while (true) {
        val item = enumerator.nextObject() as? String ?: break
        if (!dirExists(fm, "$path/$item")) return true
    }
    return false
}

private fun countFiles(root: String, subdir: String): Int {
    val fm = NSFileManager.defaultManager
    val path = "$root/$subdir"
    if (!dirExists(fm, path)) return 0
    val enumerator = fm.enumeratorAtPath(path) ?: return 0
    var n = 0
    while (true) {
        val item = enumerator.nextObject() as? String ?: break
        if (!dirExists(fm, "$path/$item")) n++
    }
    return n
}

@OptIn(ExperimentalForeignApi::class)
private fun discoverLanguages(root: String): List<String> {
    val fm = NSFileManager.defaultManager
    val i18nPath = "$root/i18n"
    if (!dirExists(fm, i18nPath)) return emptyList()
    val entries = fm.contentsOfDirectoryAtPath(i18nPath, error = null) as? List<*> ?: return emptyList()
    val tags = entries.mapNotNull { raw ->
        val name = raw as? String ?: return@mapNotNull null
        if (!dirExists(fm, "$i18nPath/$name")) return@mapNotNull null
        I18nLocaleFolders.folderToLanguageTag(name)
    }
    return I18nLocaleFolders.sortLanguageTags(tags)
}
