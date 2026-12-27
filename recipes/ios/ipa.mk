IPA_NAME := $(APP_NAME)_$(VERSION).ipa

.PHONY: ipa

ipa: sign
	@echo "  IPA    $(IPA_NAME)"
	@rm -rf "$(CURDIR)/build/Payload"
	@mkdir -p "$(CURDIR)/build/Payload"
	@cp -R "$(APP_DIR)" "$(CURDIR)/build/Payload/"
	@cd "$(CURDIR)/build" && rm -f "$(IPA_NAME)" && zip -qr "$(IPA_NAME)" Payload
	@rm -rf "$(CURDIR)/build/Payload"
	@echo "  OUT    $(CURDIR)/build/$(IPA_NAME)"
