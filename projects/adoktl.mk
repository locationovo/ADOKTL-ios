PROJECT_DIR      ?= $(HOME)/ADOKTL
APP_NAME         := ADOKTL
BUNDLE_ID        := com.locationovo.adoktl
APP_GROUP        := group.$(BUNDLE_ID)
IOS_MIN          := 14.0
CONFIG           ?= Release
SIGN             ?= troll

FW_BASE_NAME     := ADOKTL
FW_KOTLIN_TARGET := iosArm64
FW_SOURCE        := $(PROJECT_DIR)/build/xcode-frameworks
FW_GRADLE_TASK   := :core:link$(CONFIG)FrameworkIosArm64
PREBUILT_FW_DIR  := $(CURDIR)/prebuilt

FW_REPO          ?= locationovo/ADOKTL-ios
FW_RELEASE_TAG   ?= latest
FW_ARCHIVE_NAME  ?= $(FW_BASE_NAME)-$(FW_KOTLIN_TARGET)-$(CONFIG).tar.gz
FW_DOWNLOAD_URL  ?= $(if $(filter latest,$(FW_RELEASE_TAG)),https://github.com/$(FW_REPO)/releases/latest/download/$(FW_ARCHIVE_NAME),https://github.com/$(FW_REPO)/releases/download/$(FW_RELEASE_TAG)/$(FW_ARCHIVE_NAME))
FW_SHA256        ?=

SHELL_SWIFT      := $(CURDIR)/templates/main.swift
SHELL_SWIFT_DIR  := $(CURDIR)/shell-ios
SHELL_SWIFT_SRCS := $(sort $(wildcard $(SHELL_SWIFT_DIR)/*.swift $(SHELL_SWIFT_DIR)/*/*.swift))

SHELL_OBJC       := $(CURDIR)/templates/main.m
FRAMEWORKS       := UIKit Foundation

RESOURCES_ASSETS := $(PROJECT_DIR)/shared-assets
RESOURCES_I18N   := $(PROJECT_DIR)/shared-i18n/full
LICENSE_FILE     := $(PROJECT_DIR)/LICENSE
LICENSES_DIR     := $(PROJECT_DIR)/LICENSES

debug            ?= 0
SHELL_SWIFT_FLAGS ?= $(if $(filter 1 true yes,$(debug) $(DEBUG)),-DDEBUG -DDEBUG_OVERLAY,)
