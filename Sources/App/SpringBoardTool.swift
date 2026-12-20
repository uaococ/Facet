// SPDX-License-Identifier: GPL-3.0-only
//
//  SpringBoardTool.swift
//

import SwiftUI

struct SpringBoardTool: View {
    @EnvironmentObject private var model: SpringBoardModel
    @EnvironmentObject private var app: AppModel
    var domains: Set<PlistDomain> = [.springboard, .globalPreferences]
    var titleKey: String = "系统调整"

    var body: some View {
        List {
            ForEach(SBCatalog.availableGroups(for: domains), id: \.self) { group in
                Section(group) {
                    ForEach(SBCatalog.tweaks(in: group, domains: domains)) { tweak in
                        Toggle(isOn: binding(for: tweak.key)) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tweak.titleKey)
                                Text(tweak.detailKey)
                                    .font(.caption).foregroundStyle(.secondary)
                                if tweak.internalOnly {
                                    Text("iOS 27 将该开关限制为内部版本，正式版系统可能会忽略。")
                                        .font(.caption2).foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
            }

            Section {
                if model.hasBackup(for: domains) {
                    Button(role: .destructive) {
                        Task { await model.restoreOriginal(domains: domains) }
                    } label: {
                        Label("还原原始偏好", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(model.busy)
                }
            }
        }
        .navigationTitle(titleKey)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("应用") { Task { await model.apply(domains: domains) } }
                    .fontWeight(.semibold)
                    .disabled(model.busy || !model.isDirty(for: domains))
            }
        }
        .task { await model.load() }
        .safeAreaInset(edge: .bottom) {
            PendingApplyBar(isVisible: model.isDirty(for: domains) && !model.busy) {
                Task { await model.apply(domains: domains) }
            }
        }
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil; model.suggestRespring = false } }
        )) {
            if model.suggestRespring {
                Button("刷新 SpringBoard") { model.alertMessage = nil; model.suggestRespring = false; app.respring() }
                Button("稍后", role: .cancel) { model.alertMessage = nil; model.suggestRespring = false }
            } else {
                Button("好") { model.alertMessage = nil }
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }

    private func binding(for key: String) -> Binding<Bool> {
        Binding(
            get: { model.state[key] ?? false },
            set: { model.state[key] = $0 }
        )
    }
}

struct PendingApplyBar: View {
    let isVisible: Bool
    let action: () -> Void

    var body: some View {
        if isVisible {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.circle.fill")
                    .foregroundStyle(.tint)
                Text(L("Pending changes — tap Apply to write"))
                    .font(.subheadline)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Button(action: action) {
                    Text(L("Apply"))
                        .fontWeight(.semibold)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }
}
