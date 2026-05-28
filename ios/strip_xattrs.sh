#!/bin/sh
# macOS adds com.apple.provenance in ~/Documents — breaks iOS codesign.
export COPYFILE_DISABLE=1
APP_DIR="${FLUTTER_APPLICATION_PATH:-${SRCROOT}/..}"

# Keep build output outside Documents when possible.
BUILD_OUT="/tmp/emtrack_flutter_build"
mkdir -p "$BUILD_OUT"
if [ ! -L "${APP_DIR}/build" ]; then
  rm -rf "${APP_DIR}/build"
  ln -sf "$BUILD_OUT" "${APP_DIR}/build"
fi

for DIR in \
  "${APP_DIR}/lib" \
  "${APP_DIR}/assets" \
  "${APP_DIR}/ios" \
  "${APP_DIR}/build" \
  "${APP_DIR}/.dart_tool" \
  "${FLUTTER_ROOT}/bin/cache/artifacts/engine"
do
  [ -d "$DIR" ] || [ -f "$DIR" ] || continue
  xattr -cr "$DIR" 2>/dev/null || true
done
