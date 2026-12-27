PLIST_TMPL := $(CURDIR)/templates/Info.plist.tmpl

.PHONY: bundle

bundle: shell
	@echo "  BUNDLE $(APP_DIR)"
	@mkdir -p "$(APP_DIR)/Frameworks"
	@rm -rf "$(APP_DIR)/Frameworks/$(FW_BASE_NAME).framework"
	@cp -R "$(FW_PATH)" "$(APP_DIR)/Frameworks/"
	@set -e; APP_NAME="$(APP_NAME)" BUNDLE_ID="$(BUNDLE_ID)" VERSION="$(VERSION)" 	 GIT_HASH="$(GIT_HASH)" IOS_MIN="$(IOS_MIN)" 	 python3 "$(CURDIR)/scripts/render_plist.py" 	    "$(PLIST_TMPL)" "$(APP_DIR)/Info.plist"
	@printf 'APPL????' > "$(APP_DIR)/PkgInfo"
	@set -e; if [ -d "$(RESOURCES_ASSETS)/assets" ]; then rm -rf "$(APP_DIR)/assets"; cp -R "$(RESOURCES_ASSETS)/assets" "$(APP_DIR)/assets"; fi
	@set -e; if [ -d "$(RESOURCES_ASSETS)/sounds" ]; then rm -rf "$(APP_DIR)/sounds"; cp -R "$(RESOURCES_ASSETS)/sounds" "$(APP_DIR)/sounds"; fi
	@set -e; if [ -d "$(RESOURCES_I18N)" ]; then rm -rf "$(APP_DIR)/i18n"; mkdir -p "$(APP_DIR)/i18n"; cp -R "$(RESOURCES_I18N)"/* "$(APP_DIR)/i18n/" 2>/dev/null || true; fi
	@set -e; 	if [ -f "$(LICENSE_FILE)" ] || [ -d "$(LICENSES_DIR)" ] || [ -f "$(PREBUILT_FW_DIR)/upstream-info.txt" ]; then 	  rm -rf "$(APP_DIR)/LICENSES"; 	  mkdir -p "$(APP_DIR)/LICENSES"; 	  if [ -f "$(LICENSE_FILE)" ]; then cp "$(LICENSE_FILE)" "$(APP_DIR)/LICENSES/LICENSE"; fi; 	  if [ -d "$(LICENSES_DIR)" ]; then cp -R "$(LICENSES_DIR)"/* "$(APP_DIR)/LICENSES/" 2>/dev/null || true; fi; 	  if [ -f "$(PREBUILT_FW_DIR)/upstream-info.txt" ]; then cp "$(PREBUILT_FW_DIR)/upstream-info.txt" "$(APP_DIR)/LICENSES/upstream-info.txt"; fi; 	fi
