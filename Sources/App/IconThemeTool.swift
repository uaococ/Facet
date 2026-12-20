// SPDX-License-Identifier: GPL-3.0-only
//
//  IconThemeTool.swift
//  Custom app icons via WebClips + automatic in-place swap in IconState.plist.
//

import SwiftUI
import PhotosUI
import UIKit

struct IconThemeTool: View {
    @EnvironmentObject private var model: IconThemeModel
    @EnvironmentObject private var app: AppModel
    @State private var showBatch = false
    @State private var showEditor = false
    @State private var confirmRestoreAll = false
    @State private var restoreLayout = false

    var body: some View {
        List {
            Section {
                Button {
                    showEditor = true
                } label: {
                    Label("新增自定义图标", systemImage: "plus.app")
                }
                .disabled(model.busy)
                Button {
                    showBatch = true
                } label: {
                    Label(L("Import icon theme"), systemImage: "square.grid.2x2")
                }
                .disabled(model.busy)
            }

            if !model.records.isEmpty {
                Section("已自定义图标") {
                    ForEach(model.records) { rec in
                        HStack(spacing: 12) {
                            IconThumb(data: IconThemeStore.shared.thumbnailData(for: rec))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rec.title)
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                                Text(rec.bundleID)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 8)
                            Button("还原", role: .destructive) {
                                Task { await model.restore(rec) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(model.busy)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }

            if model.hasLayoutBackup || !model.records.isEmpty {
                Section {
                    if !model.records.isEmpty {
                        Button(L("Remove custom icons and keep current layout")) {
                            restoreLayout = false
                            confirmRestoreAll = true
                        }
                        .disabled(model.busy)
                    }
                    if model.hasLayoutBackup {
                        Button(role: .destructive) {
                            restoreLayout = true
                            confirmRestoreAll = true
                        } label: {
                            Label(L("Restore All & Original Layout"), systemImage: "arrow.uturn.backward")
                        }
                        .disabled(model.busy)
                    }
                }
            }
        }
        .navigationTitle("自定义应用图标")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.refreshApps() }
        .sheet(isPresented: $showEditor) {
            IconThemeEditorSheet(homeApps: model.homeApps) { bundleID, title, png, hideOriginal in
                Task { await model.apply(bundleID: bundleID, title: title, iconPNG: png, hideOriginal: hideOriginal) }
            }
        }
        .background(
            Color.clear.sheet(isPresented: $showBatch) {
                IconBatchView()
            }
        )
        .overlay { if model.busy { BusyOverlay(title: model.busyTitle, log: model.log) } }
        .animation(.easeInOut(duration: 0.18), value: model.busy)
        .alert(Brand.name, isPresented: Binding(
            get: { model.alertMessage != nil },
            set: { if !$0 { model.alertMessage = nil; model.offerRespring = false } }
        )) {
            if model.offerRespring {
                Button("刷新 SpringBoard") {
                    model.alertMessage = nil
                    model.offerRespring = false
                    app.respring()
                }
                Button("稍后", role: .cancel) {
                    model.alertMessage = nil
                    model.offerRespring = false
                }
            } else {
                Button("好") { model.alertMessage = nil }
            }
        } message: {
            Text(model.alertMessage ?? "")
        }
        .background(
            Color.clear.alert(L("Restore all custom icons?"), isPresented: $confirmRestoreAll) {
                Button(L("Restore"), role: .destructive) {
                    Task { await model.restoreAll(originalLayout: restoreLayout) }
                }
                Button("取消", role: .cancel) {}
            } message: {
                if restoreLayout {
                    Text(L("Restore the first layout backup? Later Home Screen changes will be lost."))
                } else {
                    Text(L("Remove only custom icons and keep your current Home Screen layout?"))
                }
            }
        )
    }
}

struct IconThumb: View {
    let data: Data?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color(uiColor: .secondarySystemFill))
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: "app").foregroundStyle(.secondary)
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }
}

// MARK: - Editor & Interactive Square Crop

private struct IconThemeEditorSheet: View {
    let homeApps: [HomeScreenApp]
    let onApply: (String, String, Data, Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var bundleID = ""
    @State private var title = ""
    @State private var hideOriginal = true
    @State private var showAppPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var normalized: UIImage?
    @State private var zoom: CGFloat = 1.0
    @State private var lastZoom: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var viewportSize: CGSize = .zero
    @State private var isInteracting = false
    @State private var rendering = false

    private let minZoom: CGFloat = 1.0
    private let maxZoom: CGFloat = 5.0

    private var canApply: Bool {
        !bundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        normalized != nil && !rendering
    }

    var body: some View {
        NavigationStack {
            List {
                Section("目标应用") {
                    if !homeApps.isEmpty {
                        Button {
                            showAppPicker = true
                        } label: {
                            Label("从桌面应用中选择", systemImage: "square.grid.2x2")
                        }
                    }
                    TextField("Bundle ID（如 com.tencent.xin）", text: $bundleID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.subheadline.monospaced())
                    TextField("图标显示名称", text: $title)
                }

                Section {
                    if let img = normalized {
                        HStack {
                            Spacer()
                            GeometryReader { geo in
                                let vp = geo.size
                                ZStack {
                                    Color(uiColor: .secondarySystemBackground)
                                    let base = max(vp.width / img.size.width, vp.height / img.size.height)
                                    let w = img.size.width * base * zoom
                                    let h = img.size.height * base * zoom
                                    Image(uiImage: img)
                                        .resizable()
                                        .frame(width: w, height: h)
                                        .offset(offset)
                                }
                                .frame(width: vp.width, height: vp.height)
                                .clipped()
                                .clipShape(RoundedRectangle(cornerRadius: vp.width * 0.225, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: vp.width * 0.225, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(isInteracting ? 0.35 : 0.12), lineWidth: 1)
                                )
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { value in
                                            isInteracting = true
                                            let candidate = CGSize(
                                                width: lastOffset.width + value.translation.width,
                                                height: lastOffset.height + value.translation.height
                                            )
                                            offset = clampedOffset(candidate, zoom: zoom, viewport: vp)
                                        }
                                        .onEnded { _ in
                                            lastOffset = offset
                                            isInteracting = false
                                        }
                                )
                                .simultaneousGesture(
                                    MagnificationGesture()
                                        .onChanged { value in
                                            isInteracting = true
                                            let nextZoom = min(maxZoom, max(minZoom, lastZoom * value))
                                            zoom = nextZoom
                                            offset = clampedOffset(offset, zoom: nextZoom, viewport: vp)
                                        }
                                        .onEnded { _ in
                                            lastZoom = zoom
                                            lastOffset = offset
                                            isInteracting = false
                                        }
                                )
                                .onAppear { viewportSize = vp }
                                .onChange(of: vp) { newSize in
                                    viewportSize = newSize
                                    offset = clampedOffset(offset, zoom: zoom, viewport: newSize)
                                    lastOffset = offset
                                }
                            }
                            .frame(width: 180, height: 180)
                            Spacer()
                        }
                        .padding(.vertical, 8)

                        HStack {
                            Text("缩放")
                            Slider(value: Binding(
                                get: { zoom },
                                set: { next in
                                    zoom = next
                                    lastZoom = next
                                    offset = clampedOffset(offset, zoom: next, viewport: viewportSize)
                                    lastOffset = offset
                                }
                            ), in: minZoom...maxZoom)
                            Text(String(format: "%.1f×", zoom))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                                .frame(width: 36, alignment: .trailing)
                        }

                        if zoom > 1.001 || offset != .zero {
                            Button("重置裁剪") {
                                withAnimation(.easeOut(duration: 0.2)) {
                                    zoom = 1.0; lastZoom = 1.0
                                    offset = .zero; lastOffset = .zero
                                }
                            }
                        }
                    }

                    Button {
                        showPhotoPicker = true
                    } label: {
                        Label(normalized == nil ? "选择图标图片" : "更换图标图片",
                              systemImage: "photo.on.rectangle")
                    }
                } header: {
                    Text("图标图片")
                } footer: {
                    if normalized != nil {
                        Text("拖动图片调整位置，双指缩放调整范围。")
                    }
                }

                Section {
                    Toggle("自动隐藏原图标并原地替换", isOn: $hideOriginal)
                } footer: {
                    Text("刷新 SpringBoard 后，原应用图标将自动移入 App 资源库，新图标直接出现在原位置。")
                }
            }
            .navigationTitle("新建自定义图标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("应用") {
                        guard let img = normalized, !rendering else { return }
                        rendering = true
                        let z = zoom, off = offset, vp = viewportSize
                        let bid = bundleID, name = title, hide = hideOriginal
                        Task {
                            let png = await Task.detached(priority: .userInitiated) {
                                Skins.cropAndRender(img, zoom: z, offset: off,
                                                    viewportSize: vp,
                                                    outputSize: CGSize(width: 256, height: 256))
                            }.value
                            rendering = false
                            if let png {
                                onApply(bid, name, png, hide)
                                dismiss()
                            }
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!canApply)
                }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItem, matching: .images)
            .onChange(of: pickerItem) { item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        let prep = await Task.detached(priority: .userInitiated) {
                            Skins.normalize(image, maxDimension: 1024)
                        }.value
                        normalized = prep
                        zoom = 1.0; lastZoom = 1.0
                        offset = .zero; lastOffset = .zero
                    }
                    pickerItem = nil
                }
            }
            .background(
                Color.clear.sheet(isPresented: $showAppPicker) {
                    HomeScreenAppPickerSheet(apps: homeApps) { selected in
                        bundleID = selected.bundleID
                        if title.isEmpty {
                            // Use the concise part after "·" if present, otherwise displayName
                            let parts = selected.displayName.components(separatedBy: " · ")
                            title = parts.last ?? selected.displayName
                        }
                    }
                }
            )
        }
    }

    private func clampedOffset(_ proposed: CGSize, zoom: CGFloat, viewport: CGSize) -> CGSize {
        guard let img = normalized,
              img.size.width > 0, img.size.height > 0,
              viewport.width > 0, viewport.height > 0 else { return .zero }
        let base = max(viewport.width / img.size.width, viewport.height / img.size.height)
        let displayedW = img.size.width * base * zoom
        let displayedH = img.size.height * base * zoom
        let maxX = max(0, (displayedW - viewport.width) / 2)
        let maxY = max(0, (displayedH - viewport.height) / 2)
        return CGSize(
            width: min(maxX, max(-maxX, proposed.width)),
            height: min(maxY, max(-maxY, proposed.height))
        )
    }
}

private struct HomeScreenAppPickerSheet: View {
    let apps: [HomeScreenApp]
    let onSelect: (HomeScreenApp) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var filtered: [HomeScreenApp] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return apps }
        return apps.filter {
            $0.displayName.localizedCaseInsensitiveContains(q) ||
            $0.bundleID.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        NavigationStack {
            List(filtered) { app in
                Button {
                    onSelect(app)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.displayName).foregroundStyle(.primary)
                        Text(app.bundleID).font(.caption.monospaced()).foregroundStyle(.secondary)
                    }
                }
            }
            .searchable(text: $query, prompt: "搜索应用名或 Bundle ID")
            .navigationTitle("桌面应用")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
