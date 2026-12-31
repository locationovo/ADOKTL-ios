FW_DIR          := build/Frameworks
FW_PATH         := $(FW_DIR)/$(FW_BASE_NAME).framework
FW_CACHE_DIR    := .cache/fw
FW_ARCHIVE_BIN  := $(FW_CACHE_DIR)/$(FW_ARCHIVE_NAME)
PREBUILT_DIR    := prebuilt
FETCH_FW        ?= 0
FORCE_REMOTE_FW ?= 0

.PHONY: fw fetch-fw

fetch-fw:
	@mkdir -p "$(FW_CACHE_DIR)" "$(PREBUILT_DIR)"
	@set -e; \
	downloaded=0; \
	if [ -n "$(FW_DOWNLOAD_URL)" ]; then \
	  echo "  FETCH  $(FW_DOWNLOAD_URL)"; \
	  if command -v curl >/dev/null 2>&1; then \
	    if curl -fsSL "$(FW_DOWNLOAD_URL)" -o "$(FW_ARCHIVE_BIN)"; then \
	      downloaded=1; \
	    fi; \
	  elif command -v wget >/dev/null 2>&1; then \
	    if wget -qO "$(FW_ARCHIVE_BIN)" "$(FW_DOWNLOAD_URL)"; then \
	      downloaded=1; \
	    fi; \
	  fi; \
	fi; \
	if [ "$$downloaded" != "1" ] && command -v gh >/dev/null 2>&1; then \
	  echo "  GH     fallback $(FW_ARCHIVE_NAME) (tag: $(FW_RELEASE_TAG))"; \
	  if [ "$(FW_RELEASE_TAG)" = "latest" ] || [ -z "$(FW_RELEASE_TAG)" ]; then \
	    gh release download -R "$(FW_REPO)" -p "$(FW_ARCHIVE_NAME)" -D "$(FW_CACHE_DIR)" --clobber; \
	  else \
	    gh release download "$(FW_RELEASE_TAG)" -R "$(FW_REPO)" -p "$(FW_ARCHIVE_NAME)" -D "$(FW_CACHE_DIR)" --clobber; \
	  fi; \
	  if [ "$(FW_RELEASE_TAG)" = "latest" ] || [ -z "$(FW_RELEASE_TAG)" ]; then \
	    gh release download -R "$(FW_REPO)" -p "upstream-info.txt" -D "$(FW_CACHE_DIR)" --clobber 2>/dev/null || true; \
	  else \
	    gh release download "$(FW_RELEASE_TAG)" -R "$(FW_REPO)" -p "upstream-info.txt" -D "$(FW_CACHE_DIR)" --clobber 2>/dev/null || true; \
	  fi; \
	  downloaded=1; \
	fi; \
	if [ "$$downloaded" != "1" ] || [ ! -f "$(FW_ARCHIVE_BIN)" ]; then \
	  echo "ERROR: failed to download $(FW_ARCHIVE_NAME)" >&2; \
	  exit 1; \
	fi; \
	if [ -n "$(FW_SHA256)" ]; then \
	  if command -v sha256sum >/dev/null 2>&1; then \
	    printf '%s  %s\n' "$(FW_SHA256)" "$(FW_ARCHIVE_BIN)" | sha256sum -c -; \
	  elif command -v shasum >/dev/null 2>&1; then \
	    printf '%s  %s\n' "$(FW_SHA256)" "$(FW_ARCHIVE_BIN)" | shasum -a 256 -c -; \
	  else \
	    echo "ERROR: no sha256 tool found" >&2; \
	    exit 1; \
	  fi; \
	fi; \
	rm -rf "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework"; \
	case "$(FW_ARCHIVE_BIN)" in \
	  *.zip) unzip -q "$(FW_ARCHIVE_BIN)" -d "$(PREBUILT_DIR)" ;; \
	  *.tar.gz|*.tgz) tar -xzf "$(FW_ARCHIVE_BIN)" -C "$(PREBUILT_DIR)" ;; \
	  *) echo "ERROR: unsupported archive format: $(FW_ARCHIVE_BIN)" >&2; exit 1 ;; \
	esac; \
	if [ -f "$(FW_CACHE_DIR)/upstream-info.txt" ]; then \
	  cp "$(FW_CACHE_DIR)/upstream-info.txt" "$(PREBUILT_DIR)/upstream-info.txt"; \
	fi

fw:
	@mkdir -p "$(FW_DIR)"
	@set -e; \
	if [ "$(FETCH_FW)" = "1" ] || [ "$(FORCE_REMOTE_FW)" = "1" ]; then \
	  $(MAKE) --no-print-directory fetch-fw; \
	  if [ ! -d "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" ]; then \
	    echo "ERROR: framework missing after fetch: $(PREBUILT_DIR)/$(FW_BASE_NAME).framework" >&2; \
	    exit 1; \
	  fi; \
	  echo "  FW     remote"; \
	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; \
	elif [ -d "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" ]; then \
	  echo "  FW     prebuilt"; \
	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; \
	elif [ "$(HAS_XCODE)" = "1" ]; then \
	  echo "  GRADLE $(FW_GRADLE_TASK)"; \
	  ( cd "$(PROJECT_DIR)" && ./gradlew $(FW_GRADLE_TASK) ) && \
	  rm -rf "$(FW_PATH)" && \
	  cp -R "$(FW_SOURCE)/$(FW_KOTLIN_TARGET)/$(CONFIG)Framework/$(FW_BASE_NAME).framework" "$(FW_PATH)"; \
	else \
	  $(MAKE) --no-print-directory fetch-fw; \
	  if [ ! -d "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" ]; then \
	    echo "ERROR: framework missing after fetch: $(PREBUILT_DIR)/$(FW_BASE_NAME).framework" >&2; \
	    exit 1; \
	  fi; \
	  echo "  FW     remote"; \
	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; \
	fi
	@echo "  FW     $(FW_PATH)"
