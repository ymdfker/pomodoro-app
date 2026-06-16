APP_NAME := Pomodoro
BUILD_DIR := .build
APP_BUNDLE := $(BUILD_DIR)/$(APP_NAME).app
DMG_NAME := $(APP_NAME)-1.0.dmg

.PHONY: build run clean dmg

build:
	swift build -c release
	bash scripts/build-app.sh

run:
	swift build -c release
	bash scripts/build-app.sh
	open $(APP_BUNDLE)

dmg:
	bash scripts/create-dmg.sh

clean:
	rm -rf $(BUILD_DIR) $(DMG_NAME)
