#!/bin/bash
# builds release + launches. release matters, debug audio is way slower
set -e
cd "$(dirname "$0")"
swift build -c release
./.build/release/Lidcordion
