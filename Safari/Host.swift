import AppKit
import SafariServices
import SwiftUI

// A settings shortcut for the Safari Web Extension. No browsing or login UI.
@main
struct BewlyCatHost: App {
    var body: some Scene {
        Window("BewlyCat", id: "setup") {
            SetupView()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
    }
}

@MainActor
private final class ExtensionStatus: ObservableObject {
    @Published var isOn: Bool?
    @Published var showHint = false
}

struct SetupView: View {
    private let identifier = (Bundle.main.bundleIdentifier ?? "local.bewlycat.Safari") + ".Extension"
    private let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    @StateObject private var status = ExtensionStatus()
    @Environment(\.scenePhase) private var phase

    private func refresh() {
        SFSafariExtensionManager.getStateOfSafariExtension(withIdentifier: identifier) { state, _ in
            status.isOn = state?.isEnabled
            if state != nil { status.showHint = false }
        }
    }

    private func openSettings() {
        SFSafariApplication.showPreferencesForExtension(withIdentifier: identifier) { error in
            let failed = error != nil
            Task { @MainActor in status.showHint = failed }
        }
    }

    private func step(_ number: String, _ title: String, _ info: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Text(number)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .frame(width: 24, height: 24)
                .background(Color.accentColor.opacity(0.12), in: Circle())
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(info).foregroundStyle(.secondary).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }.padding(.top, 2)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 21) {
            HStack(spacing: 15) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable().interpolation(.high).scaledToFit().frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text("BewlyCat").font(.system(size: 26, weight: .bold, design: .rounded))
                    Text("Safari 网页扩展   ·   v\(version)").foregroundStyle(.secondary)
                }
                Spacer()
                HStack(spacing: 6) {
                    Circle().fill(status.isOn == true ? Color.green : Color.secondary).frame(width: 7, height: 7)
                    Text(status.isOn == true ? "已启用" : (status.isOn == false ? "未启用" : "本地测试版"))
                        .font(.callout)
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 16) {
                step("1", "显示开发者选项", "在 Safari 的「设置 → 高级」中勾选「显示网页开发者功能」。")
                step("2", "允许本地测试", "在「设置 → 开发者」中勾选「允许未签名的扩展」。这个选项会在完全退出 Safari 后重置。")
                step("3", "启用 BewlyCat", "在「设置 → 扩展」中勾选 BewlyCat，允许访问 bilibili.com 和 hdslb.com 及其子域名，然后刷新 B 站页面。")
            }
            Divider()
            if status.showHint {
                Text("请在 Safari 中按 ⌘, 打开设置，按上方步骤手动启用。")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Text("启用后即可关闭此窗口。").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button("退出") { NSApp.terminate(nil) }.keyboardShortcut(.cancelAction)
                Button("打开 Safari 扩展设置", action: openSettings)
                    .keyboardShortcut(.defaultAction).buttonStyle(.borderedProminent)
            }.controlSize(.large)
        }
        .padding(.horizontal, 30).padding(.top, 22).padding(.bottom, 26)
        .frame(width: 526)
        .onAppear(perform: refresh)
        .onChange(of: phase) { _, newValue in
            if newValue == .active { refresh() }
        }
    }
}
