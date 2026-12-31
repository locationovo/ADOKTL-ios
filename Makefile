SHELL := /bin/bash
.DEFAULT_GOAL := ipa

PROJECT ?= projects/adoktl.mk
include $(PROJECT)

include recipes/common/version.mk
include recipes/common/sdk.mk

include recipes/ios/framework.mk
include recipes/ios/shell.mk
include recipes/ios/bundle.mk
include recipes/ios/sign.mk
include recipes/ios/ipa.mk

.PHONY: all fw shell bundle sign ipa clean distclean

all: ipa

clean:
	@rm -rf "$(CURDIR)/build"

distclean: clean
	@echo "  clean."
