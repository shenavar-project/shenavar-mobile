#!/usr/bin/env bash
# Checks that an iOS build carries the core: Dart finds shenavar_call and shenavar_free in the app's own
# executable (DynamicLibrary.process()), so both must be exported there. Without them the app stays on its
# opening screen (0.1.0's first iPhone build: the linker had dropped the whole core). The release workflow
# runs it after each iOS build; on a Mac it works on any Runner.app/Runner.
#
#   scripts/check-ios-core.sh build/ios/iphoneos/Runner.app/Runner
set -euo pipefail

bin="${1:?usage: $0 <Runner.app/Runner>}"
[ -f "$bin" ] || { echo "::error::no executable at $bin" >&2; exit 1; }

exports="$(nm -gU "$bin")"
missing=0
for sym in _shenavar_call _shenavar_free; do
  if ! grep -Eq "[[:space:]]T[[:space:]]+$sym\$" <<<"$exports"; then
    echo "::error::$bin doesn't export $sym: the core isn't in the app (OTHER_LDFLAGS in scripts/ios-project.rb)" >&2
    missing=1
  fi
done
[ "$missing" = 0 ] || exit 1
echo "core in $bin: $(wc -c < "$bin" | tr -d ' ') bytes, shenavar_call and shenavar_free exported"
