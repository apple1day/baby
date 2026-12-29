import SwiftUI
import BabyCore
import Combine
import UIKit

@main
struct BabyApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(store)
                .tint(AppTheme.accent)
        }
    }
}

private enum AppTab: Hashable {
    case today, care, nutrition, settings
}

private struct AppRootView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: AppTab = .today

    var body: some View {
        Group {
            if store.storageBlocked {
                StorageRecoveryView()
            } else if store.profile == nil {
                SetupView()
            } else {
                // An inset on TabView can cover the navigation bar's add button on iOS 26.
                VStack(spacing: 0) {
                    if store.data.isDemo {
                        HStack(spacing: 8) {
                            Image(systemName: "sparkles").accessibilityHidden(true)
                            Text("演示数据 · 不代表个人记录")
                                .font(.caption.weight(.medium))
                            Spacer(minLength: 4)
                            Button("开始记录") { selection = .settings }
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .foregroundStyle(AppTheme.accent)
                        .background(AppTheme.sage)
                        .accessibilityIdentifier("demo.banner")
                    }
                    TabView(selection: $selection) {
                        TodayView()
                            .tabItem { Label("今天", systemImage: "leaf") }
                            .tag(AppTab.today)
                            .accessibilityIdentifier("tab.today")
                        CarePlanView()
                            .tabItem { Label("产检", systemImage: "calendar") }
                            .tag(AppTab.care)
                            .accessibilityIdentifier("tab.care")
                        NutritionView()
                            .tabItem { Label("饮食", systemImage: "fork.knife") }
                            .tag(AppTab.nutrition)
                            .accessibilityIdentifier("tab.nutrition")
                        SettingsView()
                            .tabItem { Label("我的", systemImage: "person.crop.circle") }
                            .tag(AppTab.settings)
                            .accessibilityIdentifier("tab.settings")
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshDate() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.refreshDate()
        }
        .alert("操作未完成", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("知道了", role: .cancel) { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}

private struct StorageRecoveryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    EmptyState(symbol: "externaldrive.badge.exclamationmark",
                               title: "先保护好原始记录",
                               message: "暂时无法读取本地数据。原文件仍然保留，应用已暂停写入。请解锁设备后重试，或在数据管理中导出原文件、恢复有效备份。")
                    Button("重新读取记录") { store.retryLoad() }
                        .buttonStyle(.bordered)
                    Button("打开数据管理") { showSettings = true }
                        .buttonStyle(.borderedProminent)
                }
                .padding(24)
            }
            .background(AppTheme.canvas)
            .navigationTitle("数据恢复")
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
        }
    }
}
