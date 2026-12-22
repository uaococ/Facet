// SPDX-License-Identifier: GPL-3.0-only
//
//  AboutView.swift
//  Sandbox Token and Diagnostics tools (moved from the former About tab).
//

import SwiftUI
import UIKit

/// Small floating bubble shown after copying, paired with haptic feedback.
struct CopyToast: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.black.opacity(0.78), in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }
}

extension View {
    /// Shows a transient copy bubble at the bottom of the screen.
    func copyToast(message: Binding<String?>) -> some View {
        overlay(alignment: .bottom) {
            if let text = message.wrappedValue {
                CopyToast(message: text)
                    .padding(.bottom, 28)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.22), value: message.wrappedValue)
    }
}

/// Copies text, fires haptic feedback, and shows the bubble via `toast`.
func copyWithFeedback(_ text: String, toast: Binding<String?>, message: String = "已复制") {
    UIPasteboard.general.string = text
    UINotificationFeedbackGenerator().notificationOccurred(.success)
    toast.wrappedValue = message
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
        if toast.wrappedValue == message { toast.wrappedValue = nil }
    }
}

// MARK: - Sandbox Token (blobswap)

struct SandboxTokenView: View {
    @State private var paths: [String] = Hotd0g.activeTokenPaths
    @State private var statusMessage: String?
    @State private var toast: String?
    @State private var helperToken = Hotd0g.lastHelperToken
    @State private var isActivating = false

    private var helperTokens: [String] {
        helperToken
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var hasImportedToken: Bool { !Hotd0g.savedTokenStrings.isEmpty }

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
                        Text(isActivating ? "正在激活…"
                             : helperToken.isEmpty ? "激活并复制 Token"
                             : "已激活，点击复制 Token")
                        Spacer(minLength: 0)
                    }
                }
                .disabled(isActivating)

                ForEach(helperTokens, id: \.self) { token in
                    Text(Self.displayLine(for: token))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            } header: {
                Label("激活助手", systemImage: "key.horizontal")
            }

            Section {
                Button {
                    pasteFromClipboard()
                } label: {
                    Label("从剪贴板粘贴 Token", systemImage: "doc.on.clipboard")
                }
                .disabled(hasImportedToken)
                if hasImportedToken {
                    Button(role: .destructive) {
                        Hotd0g.clearImportedTokens()
                        paths = Hotd0g.activeTokenPaths
                        statusMessage = "已清除导入的 Token。"
                    } label: {
                        Label("清除已导入 Token", systemImage: "trash")
                            .foregroundStyle(.red)
                    }
                }
            } header: {
                Text("导入 Token 到当前 Bundle ID")
            }

            if !paths.isEmpty {
                Section("已生效路径") {
                    ForEach(paths, id: \.self) { p in
                        Text(p)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
            }
        }
        .navigationTitle("Token")
        .navigationBarTitleDisplayMode(.large)
        .copyToast(message: $toast)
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

    /// "first8…/path" display for one token.
    private static func displayLine(for token: String) -> String {
        let head = String(token.prefix(8))
        if let last = token.split(separator: ";").last {
            let path = String(last).trimmingCharacters(in: .whitespacesAndNewlines)
            if path.hasPrefix("/") {
                return head + "…" + path
            }
        }
        return head + "…"
    }

    private func autoActivateIfNeeded() {
        guard !isActivating else { return }
        guard !Hotd0g.isHelperActivatedThisSession || helperToken.isEmpty else { return }
        guard Hotd0g.isUnsandboxed || !Hotd0g.bundleMismatch() else { return }
        runActivation(copyToClipboard: false, showAlert: false)
    }

    private func activateAndCopy() {
        if !helperToken.isEmpty {
            copyWithFeedback(helperToken, toast: $toast)
            return
        }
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
                        copyWithFeedback(result.combinedToken, toast: $toast)
                    }
                    paths = Hotd0g.activeTokenPaths
                    if showAlert && !result.errors.isEmpty {
                        statusMessage = "Token 已复制到剪贴板，但部分路径激活失败："
                            + "\n" + result.errors.joined(separator: "\n")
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
    @State private var toast: String?

    var body: some View {
        List {
            Section {
                Button {
                    copyWithFeedback(text, toast: $toast)
                } label: {
                    Label("复制诊断", systemImage: "doc.on.doc")
                }
                .disabled(text.isEmpty)
            }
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
                }
            }
        }
        .navigationTitle("诊断")
        .navigationBarTitleDisplayMode(.inline)
        .copyToast(message: $toast)
        .task { await run() }
    }

    private func run() async {
        guard !running else { return }
        running = true
        await model.runDiagnostics()
        await springboard.runDiagnostics()
        await statusBar.runDiagnostics()
        let wallet = model.diagnostics
        let board = springboard.diagnostics
        let bar = statusBar.diagnostics
        text = await Task.detached {
            Self.simplified(wallet: wallet, board: board, bar: bar)
        }.value
        running = false
    }

    /// Short, readable diagnostics: one line per check, including the five
    /// Token paths with actual read/write access results.
    private nonisolated static func simplified(wallet: String, board: String, bar: String) -> String {
        func has(_ text: String, _ needle: String) -> Bool { text.contains(needle) }
        var lines: [String] = []
        lines.append("版本 \(Brand.version)（\(Brand.build)）· iOS \(UIDevice.current.systemVersion)")
        lines.append("\(has(wallet, "connect: ok") ? "✓" : "✗") 签名连接（\(has(wallet, "connect: ok") ? "正常" : "失败")）")

        // Token paths: activate first so the check reflects real access.
        _ = Hotd0g.activateHelper()
        let paths = Hotd0g.helperRoots + [Hotd0g.mgCachePath]
        let fm = FileManager.default
        var okCount = 0
        var tokenLines: [String] = []
        for path in paths {
            let readable = fm.isReadableFile(atPath: path)
                && ((try? fm.contentsOfDirectory(atPath: path)) != nil)
            let writable = fm.isWritableFile(atPath: path)
            if readable && writable { okCount += 1 }
            tokenLines.append("\(readable && writable ? "✓" : "✗") \(path)（读\(readable ? "✓" : "✗") 写\(writable ? "✓" : "✗")）")
        }
        lines.append("")
        lines.append("Token 路径 \(okCount)/\(paths.count) 可读写")
        lines.append(contentsOf: tokenLines)

        lines.append("")
        let walletOK = !(has(wallet, "grant(") && !has(wallet, "= ok"))
        lines.append("\(walletOK ? "✓" : "✗") 钱包目录（\(walletOK ? "可访问" : "不可访问")）")
        let writtenTotal = board.split(separator: "\n")
            .compactMap { line -> Int? in
                guard let range = line.range(of: "written=") else { return nil }
                return Int(line[range.upperBound...].trimmingCharacters(in: .whitespaces))
            }
            .reduce(0, +)
        lines.append("✓ 系统调整（可访问，当前已更改 \(writtenTotal) 项设置）")
        if has(bar, "read failed") {
            lines.append("✗ 状态栏（不可访问，读取失败）")
        } else if has(bar, "carrier=") {
            let carrier = bar.split(separator: "\n").first { $0.contains("carrier=") } ?? ""
            lines.append("✓ 状态栏（可访问，有覆盖 \(carrier)）")
        } else {
            lines.append("✓ 状态栏（可访问，无覆盖）")
        }
        let tone = ToneStore.shared
        lines.append("✓ 通话提示音（可访问，\(tone.isSilenced() ? "已静音" : "未静音")，\(tone.isLocked() ? "已锁定" : "未锁定")，\(tone.hasBackup ? "有备份" : "无备份")）")
        return lines.joined(separator: "\n")
    }
}
