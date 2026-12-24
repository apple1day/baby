# 小芽 · 孕期手记

一个为自己使用设计的 iPhone 孕期记录 App：没有广告和账号，核心功能离线运行。记录孕周、产检、饮食和体重，并把指南参考与个人实际安排清楚区分。

**当前版本：0.2.0 · iOS 17 及以上 · SwiftUI · 本地保存。**

[查看构建与测试](https://github.com/apple1day/baby/actions/workflows/ios.yml) · [测试清单](docs/TESTING.md) · [计算与资料来源](docs/MEDICAL_SOURCES.md) · [数据与隐私](docs/PRIVACY.md)

## 可以做什么

- **今天**：按已确认的预产期显示孕周、预产期和近期事项；记录体重并查看变化；提示今天还有哪些餐次没有记录。
- **产检**：选择中国大陆单胎参考模板或完全自定义计划；保留检查窗口、个人预约、完成状态、跳过原因和备注，并为每次检查录入报告上的实际结果（超声数值、化验等）。
- **饮食**：按食品标签建立自己的常用食物，按配料和总份数建立菜谱，输入实际份量或吃掉的份数后统计能量和营养；补充剂独立标注；未知营养值保持未知。
- **我的**：修改孕期档案与参考目标、查看资料来源、管理通知、导出和恢复 JSON 备份。
- **演示模式**：首次启动可先看示例。示例食品、菜谱和数据始终标识，不能当作真实品牌营养数据。

营养统计是已记录摄入量的估计；菜谱按配料总量平均分摊到每一份，烹调损失需要自己核对。产检模板是可调整的参考安排，个人医院的安排优先。本应用不进行疾病诊断、补充剂剂量推荐，也未接入 HealthKit、CloudKit、账号同步或在线食物 API。

## 在 iPhone 上测试

### 1. 准备

- 一台安装完整 **Xcode 16 或更新版本**的 Mac；真机测试时，Xcode 还需要支持手机当前的 iOS 版本。
- iPhone 系统为 **iOS 17 或更新版本**。
- 在 Xcode 的 Settings → Accounts 中登录自己的 Apple ID。模拟器不需要签名团队；真机运行需要选择可用的开发团队。

```bash
git clone https://github.com/apple1day/baby.git
cd baby
open Baby.xcodeproj
```

项目已提交，可以直接打开，不要求安装 CocoaPods、Homebrew 或 XcodeGen，也没有第三方 Swift 包依赖。

Xcode 工程通过原生 `BabyCore` 静态库目标直接编译核心源码；App 链接这个目标，无需解析 Swift Package 或嵌入动态框架。根目录的 `Package.swift` 独立保留，用于运行同一套核心源码的单元测试。

### 2. 选择签名与设备

1. 在 Xcode 选择 `Baby` 工程 → `Baby` target → **Signing & Capabilities**。
2. 保持 **Automatically manage signing**，将 **Team** 设成自己的团队。
3. 如果 `com.apple1day.baby` 不能注册，改成自己可用的唯一 Bundle Identifier，例如 `com.yourname.baby`。
4. 用数据线连接 iPhone，解锁并信任这台 Mac。如系统提示，按提示开启开发者模式。
5. 顶部 scheme 选择 **Baby**，运行目标选择自己的 iPhone，按 **⌘R**。

本仓库不包含任何证书、私钥或描述文件。真机签名和后续续签由本机 Xcode 使用你的团队完成；CI 生成的模拟器构建不能直接作为真机安装包。

### 3. 首次进入

想先看功能，选择 **演示模式**。准备记自己的数据时，清空演示数据后建立真实档案，填入医生确认的预产期；尚未确认时可按末次月经作初步估算，并保留来源标记。

中国大陆普通单胎参考模式会提供默认检查事项。双胎、特殊医嘱或在其他地区就诊，可选择自定义计划，并录入医院实际安排。

## 一条命令启动模拟器

先在 Xcode 安装一个 iOS Simulator runtime，然后在仓库根目录运行：

```bash
bash scripts/run-ios.sh
```

脚本会选择本机最新可用 iOS runtime 中的 iPhone 模拟器，优先普通 iPhone 17 / Pro，排除 Air，然后构建、安装并打开 App。可通过环境变量限定 runtime，也可以直接指定已有模拟器的 UDID：

```bash
BABY_SIMULATOR_OS=26.2 bash scripts/run-ios.sh
bash scripts/run-ios.sh YOUR_SIMULATOR_UDID
```

如提示 Xcode 工具路径不正确，可在 Xcode → Settings → Locations → Command Line Tools 中选择已安装的完整 Xcode。项目需要 iOS SDK，只有 Command Line Tools 不够。

## 本地验证与 CI

在安装 Swift 的环境验证核心计算与备份规则：

```bash
swift test
```

在安装完整 Xcode 的 Mac 验证 iPhone 界面流程：

```bash
bash scripts/test-ios.sh
```

GitHub Actions 在 `macos-26-intel` 上运行两类检查，分成两个工作流：**iOS build and tests**（核心单元测试、iPhone 设备架构的无签名编译、模拟器 `build-for-testing`）和 **iOS UI tests**（模拟器启动后执行 `test-without-building`）。CI 将 `BABY_SIMULATOR_OS` 固定为 `26.2`，优先普通 iPhone 17 / Pro，避免自动选择 Air。UI 测试工作流的模拟器启动前会先关闭并擦除模拟器，每次尝试最长等待 240 秒；失败或输出中出现 `Data Migration Failed` 时自动擦除并重试一次，两次都失败才判定失败，保留日志且不把它视为成功启动。每项 UI 测试最多运行 90 秒，超时会使检查失败。当运行日志出现 `test runner hung` / `failed to bless service hub` 等 XCUITest 服务连接错误时，视为运行环境不可用：立即终止该次测试、发出告警并跳过 UI 测试（不判失败），日志仍随 artifact 保留。

UI 测试使用独立测试存储，不清除真实 App 记录。运行日志、`.xcresult` 和可选导出的截图附件会作为 Actions artifact 保留 7 天；附件导出失败会明确记录，但不会改变实际测试的通过或失败结果。

当前状态以仓库 Actions 的实际结果为准（[构建与测试](https://github.com/apple1day/baby/actions/workflows/ios.yml)、[UI 测试](https://github.com/apple1day/baby/actions/workflows/ios-ui-tests.yml)）。真机通知、签名、文件分享与不同系统设置的体验仍建议按[测试清单](docs/TESTING.md)验证。

## 工程结构

| 目录 | 内容 |
| --- | --- |
| `BabyApp/` | SwiftUI 界面、本地存储、通知和备份交互 |
| `Sources/BabyCore/` | 日历计算、指南规则、营养统计、数据模型与备份验证；由 Xcode 静态库和独立 Swift Package 共用 |
| `Package.swift` | 独立核心模块与 26 个单元测试的 Swift Package 配置 |
| `Baby.xcodeproj/` | `Baby` App、`BabyCore` 静态库和 `BabyUITests` 三个原生目标 |
| `Tests/BabyCoreTests/` | 日期边界、营养缺失值、备份校验等核心测试 |
| `BabyUITests/` | 首次启动、演示、产检保存与重启等界面测试 |
| `docs/` | 来源、隐私说明和测试步骤 |
| `scripts/` | 模拟器启动、测试和 Xcode 工程生成脚本 |

新增或删除 Swift 文件后，用以下命令更新提交在仓库中的 Xcode 工程引用：

```bash
python3 scripts/generate_project.py
```

生成器仅依赖 Python 标准库。CI 使用 `--check` 检查工程和源码是否一致；日常运行不需要重新生成。

## 数据备份

App 数据保存在设备应用目录。本地文件启用系统文件保护，并标记不参与自动备份；不接入 CloudKit。系统备份标记不能替代由你保管的备份。

卸载 App 前请先导出。导出文件是**未加密 JSON**，其中可能含有健康记录，保存和分享前请确认接收位置。导入会先验证并预览，需要确认后才替换当前记录；损坏、不支持版本或不合法的文件会拒绝导入。

不要把个人备份、产检报告、签名文件或其他真实健康数据提交到这个公开仓库。

