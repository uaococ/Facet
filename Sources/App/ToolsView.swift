// SPDX-License-Identifier: GPL-3.0-only
//
//  ToolsView.swift
//  The Tools home: three connected card groups, one row per tool.
//

import SwiftUI

struct ToolsView: View {
    @EnvironmentObject private var model: AppModel

    // Group 1: system tools.
    private var systemTools: [ToolEntry] {
        [
            ToolEntry(icon: "camera.aperture",
                      title: "相机",
                      destination: AnyView(SpringBoardTool(domains: [.camera], titleKey: "相机"))),
            ToolEntry(icon: "cellularbars",
                      title: "状态栏",
                      destination: AnyView(StatusBarTool())),
            ToolEntry(icon: "slider.horizontal.3",
                      title: "系统调整",
                      destination: AnyView(SpringBoardTool(domains: [.springboard, .globalPreferences, .coreAnimation, .pasteboard, .accessibility, .safari, .softwareUpdateServices, .mobileSoftwareUpdate, .coreMotion, .chronod], titleKey: "系统调整"))),
            ToolEntry(icon: "drop.halffull",
                      title: "Liquid Glass",
                      destination: AnyView(LiquidGlassTool())),
            ToolEntry(icon: "dot.radiowaves.left.and.right",
                      title: "AirDrop",
                      destination: AnyView(AirDropTool())),
            ToolEntry(icon: "applewatch.radiowaves.left.and.right",
                      title: "Watch 配对",
                      destination: AnyView(WatchPairingTool())),
        ]
    }

    // Group 2: appearance tools.
    private var appearanceTools: [ToolEntry] {
        [
            ToolEntry(icon: "creditcard",
                      title: "钱包卡面",
                      destination: AnyView(WalletCardTool())),
            ToolEntry(icon: "sparkles",
                      title: "AI 整理桌面",
                      destination: AnyView(HomeOrganizerTool())),
            ToolEntry(icon: "app.badge",
                      title: "应用红点角标",
                      destination: AnyView(BadgeTool())),
            ToolEntry(icon: "square.grid.2x2",
                      title: "自定义应用图标",
                      destination: AnyView(IconThemeTool())),
            ToolEntry(icon: "circle.grid.3x3.fill",
                      title: "锁屏密码主题",
                      destination: AnyView(LockScreenTool(refreshSpringBoard: { model.confirmRespring(title: "确认一键刷新SpringBoard？") }))),
            ToolEntry(icon: "car.fill",
                      title: "CarPlay 壁纸",
                      destination: AnyView(CarPlayWallpaperTool())),
        ]
    }

    // Group 3: other tools, with the respring action last.
    private var utilityTools: [ToolEntry] {
        [
            ToolEntry(icon: "waveform",
                      title: "通话录音提示音",
                      destination: AnyView(CallToneTool())),
            ToolEntry(icon: "arrow.left.arrow.right",
                      title: "设置转移",
                      destination: AnyView(SettingsTransfer())),
            ToolEntry(icon: "arrow.clockwise",
                      title: "一键刷新SpringBoard",
                      foregroundColor: .black,
                      action: { model.confirmRespring(title: "确认一键刷新SpringBoard？") }),
        ]
    }

    var body: some View {
        List {
            Section {
                ForEach(systemTools) { tool in
                    toolRow(tool)
                }
            }

            Section {
                ForEach(appearanceTools) { tool in
                    toolRow(tool)
                }
            }

            Section {
                ForEach(utilityTools) { tool in
                    toolRow(tool)
                }
            }
        }
        .listSectionSpacing(18)
        .navigationTitle("SpringBoard")
    }

    @ViewBuilder
    private func toolRow(_ tool: ToolEntry) -> some View {
        if let destination = tool.destination {
            NavigationLink {
                destination
            } label: {
                ToolRow(icon: tool.icon, title: tool.title, foregroundColor: tool.foregroundColor)
            }
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
        } else if let action = tool.action {
            Button(action: action) {
                ToolRow(icon: tool.icon, title: tool.title, foregroundColor: tool.foregroundColor)
            }
            .buttonStyle(.plain)
            .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
        }
    }
}

/// One tool row's data.
private struct ToolEntry: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    var foregroundColor: Color = .primary
    var destination: AnyView?
    var action: (() -> Void)?

    init(icon: String, title: String, foregroundColor: Color = .primary, destination: AnyView? = nil, action: (() -> Void)? = nil) {
        self.icon = icon
        self.title = title
        self.foregroundColor = foregroundColor
        self.destination = destination
        self.action = action
    }
}

struct ToolRow: View {
    let icon: String
    let title: String
    var foregroundColor: Color = .primary

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(foregroundColor)
                .frame(width: 30, height: 30)
                .facetGlassSurface(cornerRadius: 10)
            Text(title)
                .font(.body)
                .foregroundStyle(foregroundColor)
        }
        .padding(.vertical, 1)
    }
}
