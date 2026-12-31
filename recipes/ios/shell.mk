TARGET   := arm64-apple-ios$(IOS_MIN)
APP_DIR  := $(CURDIR)/build/$(APP_NAME).app

SHELL_LANG    ?= auto
SHELL_SWIFT_BIN := $(shell command -v swiftc 2>/dev/null)
SHELL_CLANG_BIN := $(shell command -v clang 2>/dev/null)

ifneq ($(SHELL_LANG),auto)
  SHELL_KIND := $(SHELL_LANG)
else ifneq ($(SHELL_SWIFT_BIN),)
  SHELL_KIND := swift
else ifneq ($(SHELL_CLANG_BIN),)
  SHELL_KIND := objc
else
  SHELL_KIND := none
endif

.PHONY: shell

shell: fw
	@mkdir -p "$(APP_DIR)"
	@set -e; \
	if [ "$(SHELL_KIND)" = "swift" ]; then \
	  echo "  SWIFTC $(APP_NAME)"; \
          swift_srcs="$(strip $(SHELL_SWIFT_SRCS))"; \
          if [ -z "$$swift_srcs" ] && [ -n "$(SHELL_SWIFT)" ]; then \
            swift_srcs="$(SHELL_SWIFT)"; \
          fi; \
          if [ -z "$$swift_srcs" ]; then \
            echo "ERROR: no Swift source files found (check SHELL_SWIFT_SRCS / SHELL_SWIFT)." >&2; \
            exit 1; \
          fi; \
          "$(SHELL_SWIFT_BIN)" -sdk "$(SDK)" -target $(TARGET) $(SHELL_SWIFT_FLAGS) \
              -module-name $(APP_NAME)Shell \
              -F "$(FW_DIR)" -framework $(FW_BASE_NAME) \
              $(patsubst %,-framework %,$(FRAMEWORKS)) \
              -Xlinker -rpath -Xlinker @executable_path/Frameworks \
              $$swift_srcs -o "$(APP_DIR)/$(APP_NAME)"; \
	elif [ "$(SHELL_KIND)" = "objc" ]; then \
	  echo "  CLANG $(APP_NAME)"; \
	  "$(SHELL_CLANG_BIN)" -fobjc-arc -isysroot "$(SDK)" -target $(TARGET) \
	      -F "$(FW_DIR)" -framework $(FW_BASE_NAME) \
	      $(patsubst %,-framework %,$(FRAMEWORKS)) \
	      -Xlinker -rpath -Xlinker @executable_path/Frameworks \
	      "$(SHELL_OBJC)" -o "$(APP_DIR)/$(APP_NAME)"; \
	else \
	  echo "ERROR: neither swiftc nor clang found on host." >&2; \
	  echo "  install llvm (clang) via apt, or run this target on macOS." >&2; \
	  exit 1; \
	fi
	@echo "  BIN    $(APP_DIR)/$(APP_NAME)"
