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
baby_simulator_id="${1:-$(python3 scripts/select_simulator.py)}"
baby_run_stamp="$(date -u +%Y%m%dT%H%M%SZ)"
baby_result_path="build/TestResults-$baby_run_stamp.xcresult"
mkdir -p build
xcrun simctl bootstatus "$baby_simulator_id" -b

xcodebuild \
  -project Baby.xcodeproj \
  -scheme Baby \
  -configuration Debug \
  -destination "platform=iOS Simulator,id=$baby_simulator_id" \
  -derivedDataPath build/DerivedData \
  -resultBundlePath "$baby_result_path" \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO \
  test | tee build/xcodebuild-test.log

echo "测试结果：$baby_result_path"

