JBROOT_DIR := $(shell find /var/containers/Bundle/Application/ /var/mobile/ -maxdepth 1 -name '.jbroot-*' -print -quit 2>/dev/null)

ifeq ($(wildcard $(SDK)/SDKSettings.plist),)
  SDK := $(shell xcrun --sdk iphoneos --show-sdk-path 2>/dev/null)
endif
ifeq ($(wildcard $(SDK)/SDKSettings.plist),)
  SDK := $(JBROOT_DIR)/usr/share/SDKs/iPhoneOS.sdk
endif
ifeq ($(wildcard $(SDK)/SDKSettings.plist),)
  $(error iPhoneOS SDK not found. Install Xcode CLT or set SDK=<path>)
endif

HAS_XCODE := $(shell xcrun --find swiftc >/dev/null 2>&1 && echo 1 || echo 0)
