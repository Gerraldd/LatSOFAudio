#!/bin/zsh
# Build LatSOFAudio.kext on a macOS GitHub Actions runner.
# Run from this kext/ directory: zsh build.sh
set -e

NAME=LatSOFAudio
TOOL=latsof-default-input
ROOT=${0:A:h}
SRC="$ROOT/$NAME"
OUT="$ROOT/$NAME.kext"
TSRC="$ROOT/$TOOL"
TBIN="$TSRC/$TOOL"
TMP="$ROOT/.build-$NAME-$$"
SDK=$(xcrun --sdk macosx --show-sdk-path)
KH="$SDK/System/Library/Frameworks/Kernel.framework/Headers"

if [[ ! -d "$KH" ]]; then
  print -u2 "ERROR: Kernel.framework headers not found at $KH"
  exit 2
fi
if [[ ! -f "$SRC/Info.plist" ]]; then
  print -u2 "ERROR: missing $SRC/Info.plist"
  exit 2
fi
if [[ ! -f "$SRC/Firmware/sof-cml.ri" ]]; then
  print -u2 "ERROR: missing $SRC/Firmware/sof-cml.ri"
  print -u2 "The upstream repository does not redistribute this firmware."
  exit 2
fi

trap 'rm -rf "$TMP"' EXIT INT TERM
rm -rf "$OUT" "$TMP"
mkdir -p "$OUT/Contents/MacOS" "$TMP"
cp "$SRC/Info.plist" "$OUT/Contents/Info.plist"

BID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$SRC/Info.plist")
VER=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$SRC/Info.plist")
INFO="$TMP/kmod_info.c"
cat > "$INFO" <<EOC
#include <mach/mach_types.h>
extern kern_return_t _start(kmod_info_t *ki, void *data);
extern kern_return_t _stop(kmod_info_t *ki, void *data);
__attribute__((visibility("default"))) KMOD_EXPLICIT_DECL($BID, "$VER", _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = 0;
__private_extern__ kmod_stop_func_t *_antimain = 0;
__private_extern__ int _kext_apple_cc = __APPLE_CC__;
EOC

clang -arch x86_64 -mkernel -nostdinc -fno-builtin -fno-common \
  -mmacosx-version-min=14.0 -DKERNEL -I"$KH" -isystem "$KH" \
  -c "$INFO" -o "$TMP/kmod_info.o"

# zsh null-glob qualifiers keep this portable when an optional source type is absent.
set -- "$SRC"/*.cpp(N) "$SRC"/*.c(N) "$SRC"/*.s(N)
if (( $# == 0 )); then
  print -u2 "ERROR: no C/C++/assembly sources found in $SRC"
  exit 2
fi

clang++ -arch x86_64 -std=gnu++17 -O2 -Wno-deprecated-declarations \
  -mkernel -nostdlib -nostdinc -nostdinc++ -fno-builtin \
  -fno-exceptions -fno-rtti -fno-common -fapple-kext \
  -mmacosx-version-min=14.0 \
  -D__KERNEL__ -DKERNEL -DKERNEL_PRIVATE -DDRIVER_PRIVATE -DAPPLE -DNeXT \
  -I"$KH" -isystem "$KH" \
  -Xlinker -kext -Xlinker -export_dynamic \
  -lkmod -lkmodc++ -lcc_kext \
  "$@" "$TMP/kmod_info.o" -o "$OUT/Contents/MacOS/$NAME"

codesign --force --sign - --timestamp=none "$OUT/Contents/MacOS/$NAME"
codesign --force --deep --sign - --timestamp=none "$OUT"
codesign --verify --deep --strict --verbose=2 "$OUT"

print "built $OUT"

# Optional userspace companion tool. The kext build does not depend on it.
if [[ -f "$TSRC/$TOOL.c" ]]; then
  clang -O2 -Wall -Wextra -Wno-deprecated-declarations -std=c11 \
    -arch x86_64 -arch arm64 -isysroot "$SDK" -mmacosx-version-min=11.0 \
    -o "$TBIN" "$TSRC/$TOOL.c" \
    -framework CoreAudio -framework CoreFoundation
  codesign --force --sign - --timestamp=none "$TBIN"
  print "built $TBIN"
else
  print "note: $TSRC/$TOOL.c not found - skipped $TOOL"
fi
