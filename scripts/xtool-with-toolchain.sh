#!/bin/sh
set -eu

# Swiftly's shims can cause SwiftPM to look for ManifestAPI beside the shim.
# Ask Swift for its installation path and use the actual toolchain binaries.
toolchain_usr=$(swift -print-target-info | python3 -c 'import json, os, sys; print(os.path.dirname(os.path.dirname(json.load(sys.stdin)["paths"]["runtimeResourcePath"])))')
if [ ! -x "$toolchain_usr/bin/swiftc" ]; then
    echo "Cannot locate swiftc in $toolchain_usr/bin" >&2
    exit 1
fi
export PATH="$toolchain_usr/bin:$PATH"
export SWIFT_EXEC_MANIFEST="$toolchain_usr/bin/swiftc"
export APPIMAGE_EXTRACT_AND_RUN=1
exec xtool "$@"
