#!/bin/sh
# The core for iOS, on a Mac with Xcode and rustup: the core submodule's crates/mobile-ffi as a static
# library, one per platform, where Runner links it (scripts/ios-project.rb: -force_load
# $(PROJECT_DIR)/Frameworks/$(PLATFORM_NAME)/libmobile_ffi.a):
#
#   ios/Frameworks/iphoneos/libmobile_ffi.a          the phone (aarch64-apple-ios)
#   ios/Frameworks/iphonesimulator/libmobile_ffi.a   the simulator (arm64 and x86_64 in one)
#
#   scripts/core-ios.sh                 # both, from core/ (the submodule)
#   scripts/core-ios.sh device          # the phone only (a release build, CI)
#   CORE_DIR=~/src/shenavar-core scripts/core-ios.sh
#
# Dart finds its two functions with DynamicLibrary.process(), so Runner links it whole.
set -eu

here="$(cd "$(dirname "$0")/.." && pwd)"
core="$(cd "${CORE_DIR:-$here/core}" && pwd)"
test -f "$core/crates/mobile-ffi/Cargo.toml" || { echo "$core is empty: git submodule update --init" >&2; exit 1; }

case "${1:-all}" in
  device) targets="aarch64-apple-ios" ;;
  all) targets="aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios" ;;
  *) echo "usage: $0 [all|device]" >&2; exit 2 ;;
esac
rustup target add $targets
cd "$core"
for t in $targets; do
  # The deployment target matches Runner's (IPHONEOS_DEPLOYMENT_TARGET in the Xcode project).
  IPHONEOS_DEPLOYMENT_TARGET=15.0 cargo build -p mobile-ffi --profile mobile --target "$t"
done

out="$here/ios/Frameworks"
mkdir -p "$out/iphoneos"
cp target/aarch64-apple-ios/mobile/libmobile_ffi.a "$out/iphoneos/"
if [ "${1:-all}" = all ]; then
  mkdir -p "$out/iphonesimulator"
  lipo -create \
    target/aarch64-apple-ios-sim/mobile/libmobile_ffi.a \
    target/x86_64-apple-ios/mobile/libmobile_ffi.a \
    -output "$out/iphonesimulator/libmobile_ffi.a"
fi
# The old layout (an xcframework) is no longer linked.
rm -rf "$out/ShenavarCore.xcframework"
ls -la "$out"/*/libmobile_ffi.a
