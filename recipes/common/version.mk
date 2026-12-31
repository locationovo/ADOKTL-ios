VERSION_FILE ?= $(CURDIR)/VERSION
VERSION      ?= $(shell cat $(VERSION_FILE) 2>/dev/null || echo 1.0.0)
GIT_HASH     ?= $(shell git -C $(PROJECT_DIR) rev-parse --short HEAD 2>/dev/null || echo nogit)
