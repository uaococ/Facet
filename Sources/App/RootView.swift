// SPDX-License-Identifier: GPL-3.0-only
//
//  RootView.swift
//  Facet root: WQ / hotd0g tabs.
//

import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: AppModel
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            GestaltTab()
                .tabItem { Label("MG", systemImage: "slider.horizontal.3") }
                .tag(0)
            NavigationStack { ToolsView() }
                .tabItem { Label("SP", systemImage: "square.grid.2x2") }
                .tag(1)
            NavigationStack { SandboxTokenView() }
                .tabItem { Label("Token", systemImage: "key.horizontal") }
                .tag(2)
        }
        .tint(.blue)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .task { await model.bootstrap() }
        .overlay {
            if model.isRespringing {
                RespringView()
                    .brightness(-1.0)
                    .ignoresSafeArea()
            }
        }
    }
}

/// App icon rendered as a small rounded logo for headers.
struct BrandMark: View {
    var size: CGFloat = 44
    var body: some View {
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
            .accessibilityHidden(true)
    }
}
