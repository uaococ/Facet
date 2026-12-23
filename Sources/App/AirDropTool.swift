// SPDX-License-Identifier: GPL-3.0-only
//
//  AirDropTool.swift
//  Removes the 10-minute "Everyone" timeout on AirDrop across all regions
//  (including CN / GreenTea devices) by setting OverrideTimeLimitEveryoneMode
//  in com.apple.sharingd.plist (_SFDeviceTimeLimitEveryoneMode in Sharing).
//

import SwiftUI

@MainActor
final class AirDropModel: ObservableObject {
    static let overrideKey = "OverrideTimeLimitEveryoneMode"
    static let discoverableKey = "DiscoverableMode"

    @Published var unlimitedEveryone = false
    @Published var currentDiscoverable = ""
    @Published var diskUnlimited = false
    @Published var busy = false
    @Published var busyTitle = ""
    @Published var log: [String] = []
    @Published var alertMessage: String?

    private var baselineUnlimited = false

    var isDirty: Bool { unlimitedEveryone != baselineUnlimited }

    func load() async {
        let store = PlistStore.shared
        let snap = await Task.detached { () -> (Bool, String) in
            store.forgetKey(.sharingd, Self.discoverableKey)
            let dict = store.dictionary(for: .sharingd)
            let unlim = (dict[Self.overrideKey] as? NSNumber)?.boolValue == true
            let mode = (dict[Self.discoverableKey] as? String) ?? ""
            return (unlim, mode)
        }.value
        diskUnlimited = snap.0
        unlimitedEveryone = snap.0
        baselineUnlimited = snap.0
        currentDiscoverable = snap.1
    }

    func apply() async {
        guard !busy else { return }
        busy = true
        busyTitle = L("Applying changes…")
        log = []
        let collector = LineCollector(tag: "airdrop")
        let wantUnlimited = unlimitedEveryone
        let store = PlistStore.shared

        let result: Result<Void, Error> = await Task.detached(priority: .userInitiated) {
            do {
                var changes: [String: Any?] = [:]
                // Only the 10-minute-limit override; the receiving mode itself
                // is the user's to switch in system settings.
                changes.updateValue(wantUnlimited ? true : nil, forKey: Self.overrideKey)
                _ = try store.write(.sharingd, changes: changes, log: { collector.add($0) })
                return .success(())
            } catch {
                collector.add("[Err] \(error.localizedDescription)")
                return .failure(error)
            }
        }.value

        busy = false
        log = collector.snapshot
        await load()
        switch result {
        case .success:
            alertMessage = L("AirDrop settings applied and active immediately — no reboot or respring is needed.")
        case .failure(let error):
            alertMessage = L("Failed: ") + error.localizedDescription
        }
    }

}

struct AirDropTool: View {
    @StateObject private var model = AirDropModel()

    private var localizedDiscoverableMode: String {
        switch model.currentDiscoverable {
        case "Everyone": return L("Everyone")
        case "Contacts Only": return L("Contacts Only")
        case "Off": return L("Receiving Off")
        case "": return L("System Default")
        default: return model.currentDiscoverable
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: model.diskUnlimited ? "checkmark.seal.fill" : "clock.badge.exclamationmark")
                        .font(.title2)
                        .foregroundStyle(model.diskUnlimited ? .green : .orange)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(model.diskUnlimited
                             ? L("Permanent “Everyone” Enabled")
                             : L("10-Minute Limit Active"))
                            .font(.headline)
                        Text(model.diskUnlimited
                             ? L("AirDrop will stay on “Everyone” without reverting after 10 minutes.")
                             : L("iOS automatically reverts “Everyone” back to “Contacts Only” after 10 minutes."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                LabeledContent(L("Current AirDrop Mode"), value: localizedDiscoverableMode)
            } header: {
                Text(L("Status"))
            }

            Section {
                Toggle(isOn: $model.unlimitedEveryone) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("Keep AirDrop on “Everyone” permanently"))
                        Text(L("Writes OverrideTimeLimitEveryoneMode = true to com.apple.sharingd.plist. Works on all devices including Mainland China (CN) models."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

            } header: {
                Text(L("AirDrop Enhancement"))
            } footer: {
                Text(L("Takes effect immediately upon tapping Apply — sharingd reads this setting live without requiring a reboot or respring."))
            }

        }
        .navigationTitle(L("AirDrop"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Apply")) {
                    Task { await model.apply() }
                }
                .fontWeight(.semibold)
                .disabled(model.busy || !model.isDirty)
            }
        }
        .task { await model.load() }
        .safeAreaInset(edge: .bottom) {
            PendingApplyBar(isVisible: model.isDirty && !model.busy) {
                Task { await model.apply() }
            }
        }
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            Button(L("OK")) { model.alertMessage = nil }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}
