// SPDX-License-Identifier: GPL-3.0-only
//
//  AboutView.swift
//

import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    BrandMark(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Brand.name).font(.headline)
                        Text("iPhone 多功能工具").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                LabeledContent("支持的系统", value: Brand.osRange)
                LabeledContent("当前系统版本", value: UIDevice.current.systemVersion)
            }

            Section {
                NavigationLink {
                    SandboxTokenView()
                } label: {
                    Label("沙盒 Token", systemImage: "key.horizontal")
                }
                NavigationLink {
                    LogView()
                } label: {
                    Label("会话日志", systemImage: "terminal")
                }
                NavigationLink {
                    DiagnosticsView()
                } label: {
                    Label("诊断", systemImage: "stethoscope")
                }
                NavigationLink {
                    CreditsView()
                } label: {
                    Label("致谢与许可证", systemImage: "text.book.closed")
                }
            } footer: {
                footer
            }
        }
        .navigationTitle("关于")
    }

    private var footer: some View {
        Text("版本：\(Brand.version) (\(Brand.build))")
            .font(.caption)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
    }
}

// MARK: - Credits (separate page, like GestaltX)

struct CreditsView: View {
    private struct Credit: Identifiable {
        let id = UUID()
        let name: String
        let author: String
        let license: String
        let url: String
    }

    private let credits: [Credit] = [
        .init(name: "hotd0g", author: "Simon Münch (lostfnm)", license: "GPL-3.0",
              url: "https://github.com/lostfnm/hotd0g"),
        .init(name: "blobswap", author: "YangJiiii · rooootdev", license: "GPL-3.0",
              url: "https://github.com/YangJiiii/blobswap"),
        .init(name: "Device Toolbox (AI Home Organizer)", author: "Baby (ios151)", license: "Open Source",
              url: "https://github.com/ios151/Scripting"),
        .init(name: "WCLab", author: "huami1314", license: "GPL-3.0",
              url: "https://github.com/huami1314/WCLab"),
        .init(name: "NeoSpring", author: "rooootdev · neonmodder123 · skadz108", license: "GPL-3.0",
              url: "https://github.com/rooootdev/neospring"),
        .init(name: "Ketamine", author: "Nouvborne", license: "GPL-3.0",
              url: "https://github.com/Nouvborne/Ketamine"),
        .init(name: "AirCard-iOS", author: "Johnny Franks", license: "MIT",
              url: "https://github.com/Mak5er/AirCard-iOS"),
        .init(name: "AirBeep", author: "LinkPass888", license: "GPL-3.0",
              url: "https://github.com/LinkPass888/AirBeep"),
        .init(name: "Nugget", author: "leminlimez", license: "GPL-3.0",
              url: "https://github.com/leminlimez/Nugget"),
        .init(name: "CarCanvas", author: "leminlimez", license: "GPL-3.0",
              url: "https://github.com/leminlimez/CarCanvas"),
        .init(name: "GoldenNugget", author: "GoldensHQ", license: "AGPL-3.0",
              url: "https://github.com/GoldensHQ/GoldenNugget"),
        .init(name: "AirliftSilence", author: "YiHoooong", license: "MIT",
              url: "https://github.com/YiHoooong/AirliftSilence"),
    ]

    var body: some View {
        List {
            Section(L("License")) {
                Text("GNU GPL v3")
                Text(L("Facet is released under the GNU GPL v3. Source is available in the repository above."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section(L("Credits")) {
                ForEach(credits) { credit in
                    Link(destination: URL(string: credit.url)!) {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(credit.name).foregroundStyle(.primary)
                                Text(credit.author).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(credit.license).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }

            Section {
                Text(L("NeoSpring respring is a WebKit-based technique. It is not a jailbreak and does not modify system binaries."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(L("Credits & Licenses"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Sandbox Token (blobswap)

struct SandboxTokenView: View {
    @State private var paths: [String] = Hotd0g.activeTokenPaths
    @State private var statusMessage: String?
    @State private var helperToken = Hotd0g.lastHelperToken
    @State private var isActivating = false

    var body: some View {
        List {
            Section {
                Button {
                    activateAndCopy()
                } label: {
                    HStack(spacing: 8) {
                        if isActivating {
                            ProgressView()
                        } else {
                            Image(systemName: helperToken.isEmpty ? "bolt.horizontal.circle" : "checkmark.circle.fill")
                                .foregroundStyle(helperToken.isEmpty ? Color.accentColor : Color.green)
                        }
                        Text(isActivating ? "正在激活…" : "激活并复制 Token")
                        Spacer(minLength: 0)
                    }
                }
                .disabled(isActivating)

                if !helperToken.isEmpty {
                    HStack {
                        Text(helperToken)
                            .font(.system(.footnote, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Spacer(minLength: 8)
                        Button {
                            UIPasteboard.general.string = helperToken
                            statusMessage = "Token 已复制到剪贴板。"
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("复制 Token")
                    }
                    Button(role: .destructive) {
                        Hotd0g.lastHelperToken = ""
                        helperToken = ""
                        statusMessage = "已清除激活 Token。"
                    } label: {
                        Label("清除激活 Token", systemImage: "trash")
                    }
                }
            } header: {
                Label("激活助手", systemImage: "key.horizontal")
            } footer: {
                Text("使用 Facet 的 hotd0g 权限激活并复制沙盒扩展 Token，其他 Bundle ID（另一份 Facet 或其他 hotd0g 工具）粘贴后即可使用，无需占用证书绑定的精确 App ID。需要当前签名能正常使用 hotd0g（通常描述文件需包含 com.apple.developer.siri 权限）。")
            }

            Section {
                Button {
                    pasteFromClipboard()
                } label: {
                    Label("从剪贴板粘贴 Token", systemImage: "doc.on.clipboard")
                }
                if !paths.isEmpty {
                    Button(role: .destructive) {
                        Hotd0g.clearImportedTokens()
                        paths = []
                        statusMessage = "已清除导入的 Token。"
                    } label: {
                        Label("清除已导入 Token", systemImage: "trash")
                    }
                }
            } header: {
                Text("导入 Token 到当前 Bundle ID")
            } footer: {
                Text("粘贴从 YangJiiii/blobswap（hotd0g 激活助手）或另一份 Facet 复制的沙盒 Token，即可让 Facet 使用任意 Bundle ID 共存安装，无需占用证书绑定的精确 App ID。")
            }

            if !paths.isEmpty {
                Section("已生效路径") {
                    ForEach(paths, id: \.self) { p in
                        Text(p)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                }
            }

        }
        .navigationTitle("沙盒 Token")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            paths = Hotd0g.activeTokenPaths
            autoActivateIfNeeded()
        }
        .alert(Brand.name, isPresented: Binding(
            get: { statusMessage != nil },
            set: { if !$0 { statusMessage = nil } }
        )) {
            Button("好") { statusMessage = nil }
        } message: {
            Text(statusMessage ?? "")
        }
    }

    private func autoActivateIfNeeded() {
        guard !isActivating else { return }
        guard !Hotd0g.isHelperActivatedThisSession || helperToken.isEmpty else { return }
        guard Hotd0g.isUnsandboxed || !Hotd0g.bundleMismatch() else { return }
        runActivation(copyToClipboard: false, showAlert: false)
    }

    private func activateAndCopy() {
        runActivation(copyToClipboard: true, showAlert: true)
    }

    private func runActivation(copyToClipboard: Bool, showAlert: Bool) {
        guard !isActivating else { return }
        isActivating = true
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Hotd0g.activateHelper()
            DispatchQueue.main.async {
                isActivating = false
                if result.succeeded {
                    helperToken = result.combinedToken
                    if copyToClipboard {
                        UIPasteboard.general.string = result.combinedToken
                    }
                    paths = Hotd0g.activeTokenPaths
                    if showAlert {
                        if result.errors.isEmpty {
                            statusMessage = "激活成功，Token 已复制到剪贴板。"
                        } else {
                            statusMessage = "Token 已复制到剪贴板，但部分路径激活失败：" +
                                "\n" + result.errors.joined(separator: "\n")
                        }
                    }
                } else {
                    helperToken = Hotd0g.lastHelperToken
                    if showAlert {
                        let detail = result.errors.isEmpty ? "" : "\n" + result.errors.joined(separator: "\n")
                        statusMessage = "激活失败。" + detail
                    }
                }
            }
        }
    }

    private func pasteFromClipboard() {
        guard let raw = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty else {
            statusMessage = "剪贴板为空。"
            return
        }
        let result = Hotd0g.importTokens(raw)
        paths = Hotd0g.activeTokenPaths
        if result.consumed > 0 {
            statusMessage = "Token 已导入并激活。"
        } else {
            statusMessage = "无效或已失效的沙盒 Token。"
        }
    }
}

// MARK: - Diagnostics

struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var springboard: SpringBoardModel
    @EnvironmentObject private var statusBar: StatusBarModel
    @State private var text = ""
    @State private var running = false
    @State private var copied = false

    var body: some View {
        List {
            if running {
                Section {
                    HStack {
                        Text("诊断")
                        Spacer()
                        ProgressView()
                    }
                }
            }
            if !text.isEmpty {
                Section {
                    Text(text)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                    Button {
                        UIPasteboard.general.string = text
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        Label(copied ? "已复制" : "复制", systemImage: copied ? "checkmark" : "doc.on.doc")
                    }
                }
            }
        }
        .navigationTitle("诊断")
        .navigationBarTitleDisplayMode(.inline)
        .task { await run() }
    }

    private func run() async {
        guard !running else { return }
        running = true
        await model.runDiagnostics()
        await springboard.runDiagnostics()
        await statusBar.runDiagnostics()
        let tone = await Task.detached { ToneStore.shared.diagnostics() }.value
        text = [
            "# Wallet", model.diagnostics,
            "\n# SpringBoard", springboard.diagnostics,
            "\n# Status Bar", statusBar.diagnostics,
            "\n# Call Tones", tone,
        ].joined(separator: "\n")
        running = false
    }
}
