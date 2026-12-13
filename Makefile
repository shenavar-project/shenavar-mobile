# شناور برای موبایل. `make help` lists the tasks.
#
# The core is the `core/` submodule (shenavar-project/shenavar-core, the desktop's too): `crates/mobile-ffi`,
# app-core behind one C function. `git submodule update --init` fills it after a plain clone.
CORE_DIR ?= core

# The Flutter toolchain sits in the user's home, not on the system PATH, and this network needs the
# mirrors for Flutter's artifacts and packages; every target here runs with both.
MOBILE_ENV := PATH="$(HOME)/jdk21/bin:$(HOME)/flutter/bin:$$PATH" JAVA_HOME="$(HOME)/jdk21" \
	ANDROID_HOME="$(HOME)/Apps/Android" ANDROID_SDK_ROOT="$(HOME)/Apps/Android" \
	FLUTTER_STORAGE_BASE_URL="https://mirrors.sjtug.sjtu.edu.cn/flutter" \
	PUB_HOSTED_URL="https://mirrors.tuna.tsinghua.edu.cn/dart-pub"

# Cargo runs in the core's own workspace, so its lock file and target/ are the ones used.
CORE := cd $(CORE_DIR) && cargo
# The host build of the core, for the widget tests (lib/data/core.dart reads SHENAVAR_CORE).
HOST_CORE := $(abspath $(CORE_DIR))/target/debug/libmobile_ffi.so
APK_DIR := build/app/outputs/flutter-apk
# The address the login starts with, from the environment (the release workflow's secret
# SHENAVAR_DEFAULT_SERVER; the source names no server). Without it the field starts empty.
DEFINES = $${SHENAVAR_DEFAULT_SERVER:+--dart-define=SHENAVAR_DEFAULT_SERVER=$$SHENAVAR_DEFAULT_SERVER}

# The core for the phone, one library per ABI, built with the NDK installed here (API 24 = the app's
# minSdk) and copied where Gradle packs it. Phones are arm64-v8a, the emulator x86_64; the APK is
# limited to those two (android/app/build.gradle.kts).
NDK_BIN := $(HOME)/Apps/Android/ndk/30.0.15729638/toolchains/llvm/prebuilt/linux-x86_64/bin
JNI_DIR := android/app/src/main/jniLibs
CORE_ANDROID_ENV := export CC_aarch64_linux_android=$(NDK_BIN)/aarch64-linux-android24-clang \
	AR_aarch64_linux_android=$(NDK_BIN)/llvm-ar \
	CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER=$(NDK_BIN)/aarch64-linux-android24-clang \
	CC_x86_64_linux_android=$(NDK_BIN)/x86_64-linux-android24-clang AR_x86_64_linux_android=$(NDK_BIN)/llvm-ar \
	CARGO_TARGET_X86_64_LINUX_ANDROID_LINKER=$(NDK_BIN)/x86_64-linux-android24-clang &&

.DEFAULT_GOAL := help

.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z_-]+:.*##/ {printf "  \033[36m%-16s\033[0m %s\n", $$1, $$2} /^##@/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 5)}' $(MAKEFILE_LIST)

.PHONY: core-check
core-check:
	@test -f $(CORE_DIR)/crates/mobile-ffi/Cargo.toml || { \
		echo "$(CORE_DIR)/ is empty: git submodule update --init"; exit 1; }

##@ Core

.PHONY: host-core
host-core: core-check ## Build the core for this computer (the widget tests load it)
	$(CORE) build -p mobile-ffi

.PHONY: mobile-core
mobile-core: core-check ## Build the core for Android arm64 and x86_64 into android/
	$(CORE_ANDROID_ENV) $(CORE) build -p mobile-ffi --profile mobile --target aarch64-linux-android --target x86_64-linux-android
	mkdir -p $(JNI_DIR)/arm64-v8a $(JNI_DIR)/x86_64
	cp $(CORE_DIR)/target/aarch64-linux-android/mobile/libmobile_ffi.so $(JNI_DIR)/arm64-v8a/
	cp $(CORE_DIR)/target/x86_64-linux-android/mobile/libmobile_ffi.so $(JNI_DIR)/x86_64/
	@ls -la $(JNI_DIR)/*/libmobile_ffi.so

##@ Check

.PHONY: get
get: ## Fetch the Flutter packages
	$(MOBILE_ENV) flutter pub get

.PHONY: check
check: host-core ## Analyze, render every screen in a widget test (on the host's core), compile
	$(MOBILE_ENV) flutter analyze
	SHENAVAR_CORE=$(HOST_CORE) $(MOBILE_ENV) flutter test
	$(MOBILE_ENV) flutter build bundle

.PHONY: shots
shots: host-core ## Every screen, light and dark, as PNGs in build/shots/
	SHOTS=1 SHENAVAR_CORE=$(HOST_CORE) $(MOBILE_ENV) flutter test test/screens_test.dart
	@echo "Shots: build/shots/"

.PHONY: icons
icons: ## The launcher icons (Android, iOS) and the in-app mark, from assets/brand/source.png
	python3 -I scripts/make-icons.py assets/brand/source.png .

.PHONY: licenses
licenses: ## The Rust crates the core is built from, with their licenses («مجوزها»), from the desktop checkout
	python3 -I scripts/make-licenses.py $(CORE_DIR) assets/licenses/rust.json

##@ Build

.PHONY: android-debug
android-debug: mobile-core ## The debug APK for a phone or emulator (compiles the Kotlin too)
	$(MOBILE_ENV) flutter build apk --debug $(DEFINES)
	@echo "APK: $(APK_DIR)/app-debug.apk"

.PHONY: android-release
android-release: mobile-core ## The release APK, AOT (signed with android/key.properties' key, else the debug key)
	$(MOBILE_ENV) flutter build apk --release $(DEFINES)
	@echo "APK: $(APK_DIR)/app-release.apk"

.PHONY: clean
clean: ## Remove Flutter's build output
	$(MOBILE_ENV) flutter clean

##@ iOS (on a Mac with Xcode)

.PHONY: ios-core
ios-core: core-check ## The core for the phone and the simulator, in ios/Frameworks/<platform>/
	CORE_DIR=$(CORE_DIR) scripts/core-ios.sh

.PHONY: ios-project
ios-project: ## Wire the core, the widget extension and the entitlements into the Xcode project (any OS; xcodeproj gem)
	ruby scripts/ios-project.rb

.PHONY: ios
ios: ios-core ## The release build, unsigned (checks it compiles; signing is the release workflow's)
	$(MOBILE_ENV) flutter build ios --release --no-codesign $(DEFINES)
	@echo "App: build/ios/iphoneos/Runner.app (unsigned: not installable)"

##@ Release

VERSION := $(shell sed -n 's/^version: *\([^+]*\).*/\1/p' pubspec.yaml)

.PHONY: version
version: ## Print the phone app's version (pubspec's, without the build number)
	@echo $(VERSION)

.PHONY: tag
tag: ## Tag v$(VERSION) on a clean tree (bump pubspec's version and lib/version.dart first)
	@git diff --quiet && git diff --cached --quiet || { echo "commit your changes first"; exit 1; }
	@! git rev-parse -q --verify "refs/tags/v$(VERSION)" >/dev/null || { echo "v$(VERSION) exists; bump the version"; exit 1; }
	git tag -a "v$(VERSION)" -m "Shenavar mobile $(VERSION)"
	@echo "Now: git push origin v$(VERSION)   (the release workflow checks, builds Android and iOS, and drafts the release)"
