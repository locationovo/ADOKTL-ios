SIGN         ?= troll
ENTITLEMENTS ?= templates/Entitlements.$(SIGN).plist

.PHONY: sign

sign: bundle
	@echo "  SIGN   $(SIGN)"
	@set -e; if [ "$(SIGN)" = "troll" ]; then \
	  for f in "$(APP_DIR)"/Frameworks/*.framework; do \
	    [ -d "$$f" ] || continue; \
	    name="$$(basename "$$f" .framework)"; \
	    if file "$$f/$$name" 2>/dev/null | grep -q 'dynamically linked'; then \
	      echo "    ldid   Frameworks/$$name"; \
	      ldid -S "$$f/$$name"; \
	    fi; \
	  done; \
	  echo "    ldid   $(APP_NAME)"; \
	  ldid -S"$(CURDIR)/$(ENTITLEMENTS)" "$(APP_DIR)/$(APP_NAME)"; \
	elif [ "$(SIGN)" = "sim" ]; then \
	  codesign --force --deep --sign - --timestamp=none "$(APP_DIR)"; \
	elif [ "$(SIGN)" = "dev" ]; then \
	  codesign --force --deep --sign "$(IDENTITY)" --timestamp=none \
	           --entitlements "$(CURDIR)/$(ENTITLEMENTS)" \
	           --provisioning-profile "$(PROFILE)" \
	           "$(APP_DIR)"; \
	else \
	  echo "Unknown SIGN=$(SIGN)" >&2; exit 1; \
	fi
