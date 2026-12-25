#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

if [ "$(uname -s)" = "Linux" ]; then
    # Swift 6.4 SwiftBuild can fail to parse GNU binutils 2.47's linker version.
    exec swift test --build-system native "$@"
fi

exec swift test "$@"
