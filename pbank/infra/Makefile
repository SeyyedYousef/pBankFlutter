.PHONY: verify dev-up build-native-android build-native-ios build-backend test-all release-apk

verify:
	node pbank/scripts/verify_monorepo.mjs

dev-up:
	docker compose -f pbank/infra/docker-compose.yml up -d

build-native-android:
	cd pbank/native_core && cargo ndk -t arm64-v8a -o ../mobile/android/app/src/main/jniLibs build --release

build-native-ios:
	cd pbank/native_core && cargo build --release --target aarch64-apple-ios

build-backend:
	cd pbank/backend && cargo build --release

test-all:
	cd pbank/native_core && cargo test --all-targets
	cd pbank/backend && cargo test --all-targets
	cd pbank/mobile && flutter analyze --fatal-infos && flutter test

release-apk:
	cd pbank/mobile && flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols
