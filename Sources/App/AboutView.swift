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
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.white, in: Capsule())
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
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var springboard: SpringBoardModel
    @EnvironmentObject private var statusBar: StatusBarModel
    @State private var diagText = ""
    @State private var diagRunning = false
    @State private var statusMessage: String?
    @State private var toast: String?
    @State private var helperToken = Hotd0g.lastHelperToken
    @State private var isActivating = false

    /// Transferable tokens only. The MobileGestalt cache token is bound to
    /// this process, so it is neither shown nor copied (diagnostics still
    /// checks all five paths).
    private var helperTokens: [String] {
        helperToken
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasSuffix(Hotd0g.mgCachePath) }
    }

    private var copyableToken: String { helperTokens.joined(separator: "\n") }

    var body: some View {
        List {
            Section {
                if diagText.isEmpty {
                    HStack {
                        Text("诊断")
                        Spacer()
                        ProgressView()
                    }
                } else {
                    // Keep the previous result on screen while re-running so
                    // the section does not flicker on every entry.
                    Text(diagText)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                }
            } header: {
                Text("运行状态")
            }

            Section {
                HStack(spacing: 8) {
                    if isActivating && helperToken.isEmpty {
                        ProgressView()
                    } else {
                        Image(systemName: helperToken.isEmpty ? "bolt.horizontal.circle" : "checkmark.circle.fill")
                            .foregroundStyle(helperToken.isEmpty ? Color.accentColor : Color.green)
                    }
                    Text(helperToken.isEmpty
                         ? (isActivating ? "正在激活…" : "未激活")
                         : "已激活")
                    Spacer(minLength: 0)
                    Button(helperToken.isEmpty ? "激活并复制" : "复制") {
                        activateAndCopy()
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                    .background(Color.accentColor, in: Capsule())
                    .buttonStyle(.plain)
                    .disabled(isActivating)
                }
                .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }

                ForEach(helperTokens, id: \.self) { token in
                    Text(Self.displayLine(for: token))
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }
            } header: {
                Text("Token")
            } footer: {
                Text("版本：\(Brand.version)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }

        }
        .navigationTitle("Token")
        .navigationBarTitleDisplayMode(.large)
        .copyToast(message: $toast)
        .onAppear {
            runActivation(copyToClipboard: false, showAlert: false)
            Task { await runDiagnostics() }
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

    private func activateAndCopy() {
        if !helperToken.isEmpty {
            copyWithFeedback(copyableToken, toast: $toast)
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
                        copyWithFeedback(copyableToken, toast: $toast)
                    }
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

    private func runDiagnostics() async {
        guard !diagRunning else { return }
        diagRunning = true
        await model.runDiagnostics()
        await springboard.runDiagnostics()
        await statusBar.runDiagnostics()
        let wallet = model.diagnostics
        let board = springboard.diagnostics
        let bar = statusBar.diagnostics
        diagText = await Task.detached {
            Self.simplified(wallet: wallet, board: board, bar: bar)
        }.value
        diagRunning = false
    }

    /// Short, readable diagnostics: one line per check, including the five
    /// Token paths with actual read/write access results.
    private nonisolated static func simplified(wallet: String, board: String, bar: String) -> String {
        func has(_ text: String, _ needle: String) -> Bool { text.contains(needle) }
        var lines: [String] = []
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
            tokenLines.append("\(readable && writable ? "✓" : "✗") \(path)")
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
