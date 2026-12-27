FW_DIR          := $(CURDIR)/build/Frameworks
FW_PATH         := $(FW_DIR)/$(FW_BASE_NAME).framework
FW_CACHE_DIR    := $(CURDIR)/.cache/fw
FW_ARCHIVE_BIN  := $(FW_CACHE_DIR)/$(FW_ARCHIVE_NAME)
FETCH_FW        ?= 0
FORCE_REMOTE_FW ?= 0

.PHONY: fw fetch-fw

fetch-fw:
	@mkdir -p "$(FW_CACHE_DIR)" "$(PREBUILT_FW_DIR)"
	@set -e; 	if [ -z "$(FW_DOWNLOAD_URL)" ]; then 	  echo "ERROR: FW_DOWNLOAD_URL is empty" >&2; 	  exit 1; 	fi; 	echo "  FETCH  $(FW_DOWNLOAD_URL)"; 	if command -v curl >/dev/null 2>&1; then 	  curl -fsSL "$(FW_DOWNLOAD_URL)" -o "$(FW_ARCHIVE_BIN)"; 	elif command -v wget >/dev/null 2>&1; then 	  wget -qO "$(FW_ARCHIVE_BIN)" "$(FW_DOWNLOAD_URL)"; 	else 	  echo "ERROR: neither curl nor wget found" >&2; 	  exit 1; 	fi; 	if [ -n "$(FW_SHA256)" ]; then 	  if command -v sha256sum >/dev/null 2>&1; then 	    printf '%s  %s\n' "$(FW_SHA256)" "$(FW_ARCHIVE_BIN)" | sha256sum -c -; 	  elif command -v shasum >/dev/null 2>&1; then 	    printf '%s  %s\n' "$(FW_SHA256)" "$(FW_ARCHIVE_BIN)" | shasum -a 256 -c -; 	  else 	    echo "ERROR: no sha256 tool found" >&2; 	    exit 1; 	  fi; 	fi; 	rm -rf "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework"; 	case "$(FW_ARCHIVE_BIN)" in 	  *.zip) unzip -q "$(FW_ARCHIVE_BIN)" -d "$(PREBUILT_FW_DIR)" ;; 	  *.tar.gz|*.tgz) tar -xzf "$(FW_ARCHIVE_BIN)" -C "$(PREBUILT_FW_DIR)" ;; 	  *) echo "ERROR: unsupported archive format: $(FW_ARCHIVE_BIN)" >&2; exit 1 ;; 	esac

fw:
	@mkdir -p "$(FW_DIR)"
	@set -e; 	if [ "$(FETCH_FW)" = "1" ] || [ "$(FORCE_REMOTE_FW)" = "1" ]; then 	  $(MAKE) --no-print-directory fetch-fw; 	  if [ ! -d "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" ]; then 	    echo "ERROR: framework missing after fetch: $(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" >&2; 	    exit 1; 	  fi; 	  echo "  FW     remote"; 	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; 	elif [ -d "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" ]; then 	  echo "  FW     prebuilt"; 	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; 	elif [ "$(HAS_XCODE)" = "1" ]; then 	  echo "  GRADLE $(FW_GRADLE_TASK)"; 	  ( cd "$(PROJECT_DIR)" && ./gradlew $(FW_GRADLE_TASK) ) && 	  rm -rf "$(FW_PATH)" && 	  cp -R "$(FW_SOURCE)/$(FW_KOTLIN_TARGET)/$(CONFIG)Framework/$(FW_BASE_NAME).framework" "$(FW_PATH)"; 	else 	  $(MAKE) --no-print-directory fetch-fw; 	  if [ ! -d "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" ]; then 	    echo "ERROR: framework missing after fetch: $(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" >&2; 	    exit 1; 	  fi; 	  echo "  FW     remote"; 	  rm -rf "$(FW_PATH)" && cp -R "$(PREBUILT_FW_DIR)/$(FW_BASE_NAME).framework" "$(FW_PATH)"; 	fi
	@echo "  FW     $(FW_PATH)"
