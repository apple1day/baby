#!/usr/bin/env bash
set -euo pipefail

baby_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$baby_root"

if [[ "$(uname -s)" != "Darwin" ]] || ! command -v xcodebuild >/dev/null; then
  echo "请在安装完整 Xcode 的 Mac 上运行。Linux 和仅有 Command Line Tools 的环境不能构建 iOS App。" >&2
  exit 1
fi

python3 scripts/generate_project.py
baby_simulator_id="${1:-$(python3 scripts/select_simulator.py)}"
mkdir -p build
xcrun simctl bootstatus "$baby_simulator_id" -b
open -a Simulator

xcodebuild \
  -project Baby.xcodeproj \
  -scheme Baby \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$baby_simulator_id" \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build | tee build/simulator-build.log

xcrun simctl install "$baby_simulator_id" build/DerivedData/Build/Products/Debug-iphonesimulator/Baby.app
xcrun simctl launch "$baby_simulator_id" com.apple1day.baby
echo "小芽已在模拟器启动。首次进入可建立自己的档案，或选择演示模式。"

