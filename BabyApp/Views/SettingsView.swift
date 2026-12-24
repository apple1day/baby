import BabyCore
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var editProfile = false
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDocument = BabyBackupDocument(bytes: Data())
    @State private var pendingImport: AppData?
    @State private var showImportPreview = false
    @State private var confirmClear = false
    @State private var confirmDemo = false
    @State private var confirmExport = false
    @State private var dataMessage: String?
    @State private var reminderBusy = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: "leaf.fill")
                            .font(.title)
                            .foregroundStyle(AppTheme.accent)
                            .frame(width: 58, height: 58)
                            .background(AppTheme.sage, in: RoundedRectangle(cornerRadius: 20))
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 5) {
                            Text("小芽").font(.title2.weight(.bold))
                            Text("把重要的日子，好好记下来")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 10)
                    if store.data.isDemo {
                        Label("正在体验演示数据", systemImage: "sparkles")
                            .foregroundStyle(AppTheme.accent)
                        Button("清除演示，开始我的记录") { confirmClear = true }
                            .accessibilityIdentifier("settings.startPersonal")
                    }
                }

                if let profile = store.profile {
                    Section("孕期档案") {
                        LabeledContent("预产期", value: profile.dueDate.rawValue)
                        LabeledContent("日期依据", value: profile.datingSource.title)
                        LabeledContent("参考计划", value: profile.referencePlan.title)
                        Button {
                            editProfile = true
                        } label: {
                            Label("编辑档案与营养目标", systemImage: "pencil")
                        }
                        .accessibilityIdentifier("settings.editProfile")
                    }
                }

                Section {
                    Toggle(isOn: Binding(
                        get: { store.data.remindersEnabled },
                        set: { enabled in
                            reminderBusy = true
                            Task {
                                await store.setRemindersEnabled(enabled)
                                reminderBusy = false
                            }
                        }
                    )) {
                        Label("预约提醒", systemImage: "bell")
                    }
                    .disabled(reminderBusy || store.data.isDemo || store.storageBlocked)
                    .accessibilityIdentifier("settings.reminders")
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        Link("打开系统通知设置", destination: url)
                    }
                } header: {
                    Text("提醒")
                } footer: {
                    Text("已预约事项在前一天上午 9 点提醒；使用单胎参考计划且尚未预约的事项，在参考窗口开始当天提醒向医院确认安排。已过提醒时刻不会补发，通知是否送达取决于系统权限和设置。演示模式不会发送通知。")
                }

                Section {
                    Button {
                        confirmExport = true
                    } label: {
                        Label(store.storageBlocked ? "导出原始文件" : "导出完整备份", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("settings.export")
                    Button {
                        showImporter = true
                    } label: {
                        Label("从备份恢复", systemImage: "square.and.arrow.down")
                    }
                    .accessibilityIdentifier("settings.import")
                    LabeledContent("饮食记录", value: "\(store.data.intakes.count) 条")
                    LabeledContent("体重记录", value: "\(store.data.weights.count) 条")
                    LabeledContent("产检事项", value: "\(store.data.careItems.count) 项")
                    if let notice = store.storageNotice {
                        Text(notice).font(.caption).foregroundStyle(.secondary)
                    }
                    if let dataMessage {
                        Text(dataMessage)
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.accent)
                            .accessibilityIdentifier("settings.dataMessage")
                    }
                } header: {
                    Text("我的数据")
                } footer: {
                    Text("记录保存在本机，启用 iOS 文件保护并标记排除自动备份。应用没有云同步；卸载会删除本地记录。导出的 JSON 未加密，包含健康信息，请妥善保存。")
                }

                Section("了解参考依据") {
                    NavigationLink {
                        SourcesView()
                    } label: {
                        Label("指南、适用范围与版本", systemImage: "books.vertical")
                    }
                    NavigationLink {
                        AboutPrivacyView()
                    } label: {
                        Label("隐私与使用说明", systemImage: "hand.raised")
                    }
                }

                Section {
                    if !store.data.isDemo && !store.storageBlocked {
                        Button("切换到演示模式") { confirmDemo = true }
                    }
                    Button("清空记录并重新开始", role: .destructive) { confirmClear = true }
                        .accessibilityIdentifier("settings.clear")
                } footer: {
                    Text("小芽 0.2.0 · 无广告 · 无账号\n请先导出备份，再进行切换或清空操作。")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppTheme.canvas)
            .navigationTitle("我的")
            .sheet(isPresented: $editProfile) {
                if let profile = store.profile { SetupView(profile: profile) }
            }
            .sheet(isPresented: $showImportPreview, onDismiss: { pendingImport = nil }) {
                importPreview
            }
            .fileExporter(isPresented: $showExporter, document: exportDocument, contentType: .json,
                          defaultFilename: "xiaoya-\(store.storageBlocked ? "original" : "backup")-\(store.today.rawValue)") { result in
                switch result {
                case .success:
                    dataMessage = "备份已导出，请妥善保存该文件。"
                case .failure(let error):
                    if (error as NSError).code != NSUserCancelledError {
                        dataMessage = "导出未完成，请重新选择保存位置。"
                    }
                }
            }
            .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json], allowsMultipleSelection: false) { result in
                readImport(result)
            }
            .alert("导出包含健康信息的文件？", isPresented: $confirmExport) {
                Button("取消", role: .cancel) {}
                Button("继续导出") {
                    do {
                        exportDocument = BabyBackupDocument(bytes: try store.exportData())
                        showExporter = true
                    } catch {
                        dataMessage = "无法导出文件。请先解锁设备，再重试。"
                    }
                }
            } message: {
                Text("JSON 备份没有单独加密，任何获得文件的人都可能读取其中记录。请选择你信任的保存位置。")
            }
            .alert(store.data.isDemo ? "清除演示数据？" : "清空全部本地记录？", isPresented: $confirmClear) {
                Button("取消", role: .cancel) {}
                Button("清空并重新开始", role: .destructive) { store.clearAll() }
            } message: {
                Text("此操作会移除档案、饮食、体重和产检记录，并取消提醒。请先导出需要保留的数据。")
            }
            .alert("用演示数据替换当前记录？", isPresented: $confirmDemo) {
                Button("取消", role: .cancel) {}
                Button("替换为演示数据", role: .destructive) { store.loadDemo() }
            } message: {
                Text("当前记录将被替换。若要保留，请先取消并导出备份。演示数据仅用于体验界面。")
            }
        }
    }

    private var importPreview: some View {
        NavigationStack {
            Form {
                if let imported = pendingImport {
                    Section("已验证的备份") {
                        LabeledContent("数据类型", value: imported.isDemo ? "演示数据" : "个人记录")
                        LabeledContent("预产期", value: imported.profile?.dueDate.rawValue ?? "未建立档案")
                        LabeledContent("产检事项", value: "\(imported.careItems.count) 项")
                        LabeledContent("饮食记录", value: "\(imported.intakes.count) 条")
                        LabeledContent("体重记录", value: "\(imported.weights.count) 条")
                    }
                    Section {
                        Text("恢复会替换当前记录，不会合并。建议先导出当前数据；恢复后需重新开启预约提醒。")
                            .font(.subheadline)
                        Button("确认替换并恢复", role: .destructive) {
                            store.importData(imported)
                            if store.errorMessage == nil {
                                dataMessage = "备份已恢复。预约提醒需要重新开启。"
                                showImportPreview = false
                            }
                        }
                        .accessibilityIdentifier("settings.confirmImport")
                    }
                }
            }
            .navigationTitle("确认恢复")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { showImportPreview = false }
                }
            }
        }
    }

    private func readImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= BackupCodec.maximumBytes else { throw BackupError.fileTooLarge }
            let bytes = try Data(contentsOf: url, options: .mappedIfSafe)
            pendingImport = try BackupCodec.decode(bytes)
            showImportPreview = true
        } catch {
            if (error as NSError).code != NSUserCancelledError {
                dataMessage = "未导入，当前记录保持原样。\(error.localizedDescription)"
            }
        }
    }
}

private struct BabyBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var bytes: Data
    init(bytes: Data) { self.bytes = bytes }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        bytes = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: bytes)
    }
}

private struct SourcesView: View {
    var body: some View {
        List {
            Section {
                Text("这里列出首版内置规则的依据。它们用于规划参考，不能覆盖每个人的临床情况；医院实际医嘱优先。")
                    .font(.subheadline)
            }
            ForEach(CareRuleCatalog.sources) { source in
                Section {
                    Text(source.title).font(.headline)
                    Text("\(source.organization) · \(source.version)")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(source.summary).font(.subheadline)
                    if let url = URL(string: source.url) {
                        Link("查看原始资料", destination: url)
                    }
                }
            }
        }
        .navigationTitle("参考依据")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct AboutPrivacyView: View {
    var body: some View {
        List {
            Section("本地、安静、可带走") {
                Text("无需注册，不接入广告、统计 SDK 或云端 AI。应用不主动上传孕期、饮食、体重或产检记录。打开外部参考链接时会交给系统浏览器处理。")
                Text("记录使用 iOS 文件保护，并标记排除自动备份。此标记是给系统的备份指引，不保证覆盖所有设备或第三方备份方式。")
                Text("数据不会自动跨设备同步。请主动导出备份；导出文件未单独加密，交给他人前请确认其中内容。")
            }
            Section("怎样理解这些数字") {
                Text("孕周按确认的预产期计算。营养统计来自实际录入的标签和份量，空白代表未知，不等于零。")
                Text("参考目标不用于诊断缺乏，也不会转换成补充剂剂量。叶酸仅记录明确标注为 DFE 的数值，避免不同形态直接相加。")
                Text("产检项目有适用条件，时间表不代表每一项都必须进行。医生确认的安排和医院预约优先。")
            }
            Section("当前版本范围") {
                Text("支持孕期档案、产检事项与检查结果、常用食物与菜谱、体重趋势、餐次完整性提示、本地提醒（预约与参考窗口）、JSON 导出恢复。")
                Text("尚未接入 Apple 健康，不包含拍照识别、自动配餐、诊断或云同步。旧版备份（0.1.0）可以继续导入，新增的菜谱和检查结果字段按空处理。")
            }
        }
        .font(.subheadline)
        .navigationTitle("隐私与使用说明")
        .navigationBarTitleDisplayMode(.inline)
    }
}
