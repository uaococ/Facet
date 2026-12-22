// SPDX-License-Identifier: GPL-3.0-only
//
//  CallToneTool.swift
//

import SwiftUI

struct CallToneTool: View {
    @EnvironmentObject private var model: ToneModel

    private var isSilenced: Bool? { model.silenced }

    var body: some View {
        List {
            // Prominent current state.
            Section {
                HStack(spacing: 14) {
                    Image(systemName: statusIcon)
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(statusTint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusTitle).font(.headline)
                        Text(statusDetail).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.hasBackup {
                        Text("已备份")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.blue.opacity(0.18)))
                            .foregroundStyle(Color.blue)
                    }
                }
                .padding(.vertical, 4)
            }

            // Single control that reflects and flips the state.
            Section {
                Toggle(isOn: silenceBinding) {
                    Text("静音录音提示音")
                }
                .disabled(model.busy || model.locked == true || isSilenced == nil)
            } footer: {
                Text("把三段通话录音提示音替换为静音，首次修改前会备份原始文件。")
            }

            // Experimental lock.
            Section {
                Toggle(isOn: Binding(
                    get: { model.locked ?? false },
                    set: { value in Task { await model.setLocked(value) } }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("锁定提示音文件")
                        Text("把文件标记为不可变，让系统保留当前提示音。锁定期间无法静音或还原。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .disabled(model.busy)
            } header: {
                Text("实验性")
            }
        }
        .navigationTitle("通话录音提示音")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.refresh() }
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .animation(.easeInOut(duration: 0.18), value: model.silenced)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button("好") { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }

    /// Toggle on = silenced. Flipping it silences or restores; a no-op change is ignored.
    private var silenceBinding: Binding<Bool> {
        Binding(
            get: { isSilenced ?? false },
            set: { value in
                guard value != isSilenced else { return }
                Task { value ? await model.silence() : await model.restore() }
            }
        )
    }

    private var statusIcon: String {
        switch isSilenced {
        case .some(true): return "speaker.slash.fill"
        case .some(false): return "speaker.wave.2.fill"
        case .none: return "questionmark"
        }
    }

    private var statusTint: Color {
        switch isSilenced {
        case .some(true): return .green
        case .some(false): return .secondary
        case .none: return .orange
        }
    }

    private var statusTitle: String {
        switch isSilenced {
        case .some(true): return "已静音"
        case .some(false): return "原始提示音"
        case .none: return "检查中…"
        }
    }

    private var statusDetail: String {
        switch isSilenced {
        case .some(true): return "录音提示音已关闭"
        case .some(false): return "会播放默认的提示音"
        case .none: return "正在读取当前状态…"
        }
    }
}
