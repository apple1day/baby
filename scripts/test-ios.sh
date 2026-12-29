#!/usr/bin/env bash
set -euo pipefail

baby_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$baby_root"

if [[ "$(uname -s)" != "Darwin" ]] || ! command -v xcodebuild >/dev/null; then
  echo "iOS 集成测试需要安装完整 Xcode 的 Mac。核心计算可在支持 Swift 的平台运行 swift test。" >&2
  exit 1
fi

python3 scripts/generate_project.py --check
swift test
exec python3 -u scripts/test_ui.py "$@"
