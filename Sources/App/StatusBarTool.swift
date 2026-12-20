// SPDX-License-Identifier: GPL-3.0-only
//
//  StatusBarTool.swift
//

import SwiftUI

struct StatusBarTool: View {
    @EnvironmentObject private var model: StatusBarModel
    @EnvironmentObject private var app: AppModel

    var body: some View {
        List {
            StatusPresets()
            Section {
                Toggle("运营商名称", isOn: $model.config.carrierOn)
                if model.config.carrierOn {
                    TextField("运营商文字", text: $model.config.carrier)
                        .textInputAutocapitalization(.never)
                }
                Toggle(L("Cellular label"), isOn: $model.config.carrierBadgeOn)
                if model.config.carrierBadgeOn {
                    TextField(L("Label text (empty to hide)"), text: $model.config.carrierBadge)
                        .textInputAutocapitalization(.never)
                }
                Toggle(L("Second SIM name"), isOn: $model.config.secondaryCarrierOn)
                if model.config.secondaryCarrierOn {
                    TextField("运营商文字", text: $model.config.secondaryCarrier)
                        .textInputAutocapitalization(.never)
                }
                Toggle(L("Second SIM label"), isOn: $model.config.secondaryCarrierBadgeOn)
                if model.config.secondaryCarrierBadgeOn {
                    TextField(L("Label text (empty to hide)"), text: $model.config.secondaryCarrierBadge)
                        .textInputAutocapitalization(.never)
                }
                if model.usesArchive {
                    Picker("网络制式", selection: $model.config.cellularType) {
                        Text("5G").tag(10)
                        Text("5GA").tag(15)
                        Text("5G+").tag(11)
                        Text("5G UW").tag(12)
                        Text("5G UC").tag(13)
                        Text("5GE").tag(7)
                        Text("4G").tag(5)
                        Text("LTE").tag(6)
                        Text("LTE-A").tag(8)
                        Text("LTE+").tag(9)
                        Text("3G").tag(4)
                        Text("EDGE").tag(3)
                        Text("GPRS").tag(2)
                        Text("1x").tag(1)
                        Text("卫星").tag(14)
                        Text("无").tag(0)
                    }
                }
            } header: {
                Text("运营商")
            } footer: {
                if model.usesArchive {
                    Text(L("Override the cellular name and SIM label shown in the status bar. Leave the label empty to hide it. On iOS 27+, enabling an override for a SIM replaces its entire cellular entry."))
                } else {
                    Text(L("Override the cellular name and SIM label shown in the status bar. Leave the label empty to hide it. The second SIM only appears on a dual-SIM device."))
                }
            }

            Section {
                Toggle("时钟文字", isOn: $model.config.timeOn)
                if model.config.timeOn {
                    TextField("时钟文字", text: $model.config.time)
                }
            }

            Section {
                Toggle("电量百分比", isOn: $model.config.batteryOn)
                if model.config.batteryOn {
                    Stepper(value: $model.config.battery, in: 0...100) {
                        LabeledContent("显示值", value: "\(model.config.battery)%")
                    }
                }
            }

            Section {
                Toggle("蜂窝信号格数", isOn: $model.config.gsmOn)
                if model.config.gsmOn {
                    Stepper(value: $model.config.gsmBars, in: 0...4) {
                        LabeledContent("格数", value: "\(model.config.gsmBars)")
                    }
                }
                Toggle("副卡信号格数", isOn: $model.config.secondaryGsmOn)
                if model.config.secondaryGsmOn {
                    Stepper(value: $model.config.secondaryGsmBars, in: 0...4) {
                        LabeledContent("格数", value: "\(model.config.secondaryGsmBars)")
                    }
                }
                Toggle("Wi-Fi 格数", isOn: $model.config.wifiOn)
                if model.config.wifiOn {
                    Stepper(value: $model.config.wifiBars, in: 0...3) {
                        LabeledContent("格数", value: "\(model.config.wifiBars)")
                    }
                }
            }

            if model.usesArchive {
                Section("隐藏图标") {
                    Toggle("隐藏 VPN 图标", isOn: $model.config.hideVPN)
                    Toggle("隐藏定位箭头", isOn: $model.config.hideLocation)
                    Toggle("隐藏方向锁定", isOn: $model.config.hideRotationLock)
                    Toggle("隐藏闹钟图标", isOn: $model.config.hideAlarm)
                    Toggle("隐藏静音铃铛", isOn: $model.config.hideRingerSilence)
                    Toggle("隐藏专注模式", isOn: $model.config.hideQuietMode)
                    Toggle("隐藏蓝牙图标", isOn: $model.config.hideBluetooth)
                }
            }

            Section {
                Button(role: .destructive) {
                    Task { await model.restoreOriginal() }
                } label: {
                    Label("还原原始状态栏", systemImage: "arrow.uturn.backward")
                }
                .disabled(model.busy)
            }
        }
        .navigationTitle("状态栏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("应用") { Task { await model.apply() } }
                    .fontWeight(.semibold)
                    .disabled(model.busy || !model.canApply)
            }
        }
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil } }
        )) {
            if model.offerRespring {
                Button("刷新 SpringBoard") { model.alertMessage = nil; model.offerRespring = false; app.respring() }
                Button("稍后", role: .cancel) { model.alertMessage = nil; model.offerRespring = false }
            } else {
                Button("好") { model.alertMessage = nil }
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
    }
}
