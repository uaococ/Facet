//
//  GestaltView.swift
//  Gestalt
//
//  Created by lunginspector on 8/14/26.
//

import SwiftUI

import UniformTypeIdentifiers

struct GestaltView: View {
    @EnvironmentObject private var app: AppModel
    @StateObject private var store = GestaltStore.shared
    @AppStorage("mgOverrideGates") private var mgOverrideGates = false
    @Environment(\.dismiss) private var dismiss
    
    @State private var mgSubtype = 0
    @State private var mgOgSubtype = 0
    @State private var mgOgDeviceName = ""
    @State private var mgEnableDeviceName = false
    @AppStorage("mgDeviceName") private var mgDeviceName = ""
    @AppStorage("ogMachineName") private var ogMachineName = ""
    @AppStorage("mgCustKeyArray") var customKeys: [MGCustomKey] = []
    @State private var mgProductType = ""
    
    @State private var mgBaselineDict: NSDictionary = [:]
    @State private var hasLoadedInitialData = false
    @State private var hasOriginalBackup = false
    @State private var hasWriteAccess = false
    @State private var isShowingRegionMenu = false

    // “应用”按钮只在页面配置与磁盘缓存不一致时显示：把候选字典与加载时的基线做 diff；
    // 开关打开又关回原样时 diff 为空，按钮自动隐藏。
    private var hasPendingChanges: Bool {
        guard hasLoadedInitialData, mgBaselineDict.count > 0 else { return false }
        guard let candidate = try? buildCandidateDict() else { return true }
        return !mgComputeDiff(from: mgBaselineDict, to: candidate).isEmpty
    }

    // 自定义地区菜单内容：贴着文字走，左右留白一致；系统弹窗负责外框和位置。
    @ViewBuilder
    private var regionMenuPopup: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(MGTargetRegion.allCases) { region in
                Button {
                    store.mgTargetRegionBinding().wrappedValue = region
                    isShowingRegionMenu = false
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark")
                            .frame(width: 20)
                            .opacity(region == store.preferredTargetRegion ? 1 : 0)
                        Text(region.displayName)
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize()
        .padding(.vertical, 6)
    }

    var body: some View {
        List {
                if isWorseQueryPatchedOS() {
                    Section {
                        CompactAlert(
                            title: "当前系统版本已封堵 worse_query 漏洞",
                            symbol: "exclamationmark.octagon.fill",
                            text: "Apple 已于 iOS 27.3 beta 2+（及 26.7.3+）封堵 worse_query 沙盒漏洞，当前系统无法写入 MobileGestalt 或跨容器修改文件。最高仅支持至 iOS 27.3 beta 1，强烈建议停留在 iOS 27.2.1。",
                            color: .red
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                Section {
                    HStack {
                        Text("本机型号")
                            .font(.body)
                        Spacer()
                        Text(machineName())
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("型号名称")
                            .font(.body)
                        Spacer()
                        Text(marketingModelName())
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    HStack {
                        Text("系统版本")
                            .font(.body)
                        Spacer()
                        Text("iOS \(UIDevice.current.systemVersion)")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    HStack {
                        Text("选择更改地区")
                            .font(.body)
                        Spacer()
                        Button {
                            isShowingRegionMenu.toggle()
                        } label: {
                            HStack(spacing: 2) {
                                Text(store.preferredTargetRegion.displayName)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption)
                            }
                            .foregroundStyle(.blue)
                        }
                        // 与开关同高(31pt)，行高与其他行一致
                        .frame(height: 31)
                        .popover(isPresented: $isShowingRegionMenu, attachmentAnchor: .point(.bottomLeading), arrowEdge: .top) {
                            regionMenuPopup
                                .presentationCompactAdaptation(.popover)
                        }
                    }
                    PlainToggle("更改地区代码", isOn: store.mgRegionCodeBinding())
                    PlainToggle("更改销售地区", isOn: store.mgSalesRegionAndRegModelBinding())
                    HStack {
                        Text("地区代码展示")
                            .font(.body)
                        Spacer()
                        let segments = store.regionModifyResultSegments
                        HStack(spacing: 0) {
                            ForEach(0..<segments.count, id: \.self) { index in
                                if index > 0 {
                                    Text("·")
                                        .foregroundStyle(.secondary)
                                }
                                Text(segments[index].text)
                                    .foregroundStyle(segments[index].isChanged ? .blue : .secondary)
                            }
                        }
                        .font(.body)
                    }
                }

                Section {
                    let greenTeaReady = store.canModifyGreenTeaCache()
                    let wapiReady = store.canModifyWapiCache()

                    PlainToggle("解除国行设备eSIM限制", isOn: store.mgChinaRestrictionCacheBinding())
                        .disabled(!greenTeaReady)

                    PlainToggle("无线局域网显示为Wi-Fi", isOn: store.mgWapiWifiBinding())
                        .disabled(!wapiReady)
                }

                Section {
                    Button("一键注销设备") {
                        app.confirmRespring(title: "确认一键注销设备？")
                    }
                    .foregroundStyle(.black)
                    HStack(spacing: 8) {
                        Button("一键恢复原始配置") {
                            promptGestaltFactoryRestore()
                        }
                        .foregroundStyle(.black)
                        .disabled(!hasWriteAccess && !weOnADebugBuild)
                        Spacer()
                        if hasOriginalBackup {
                            Text("已安全备份")
                                .font(.caption2.weight(.semibold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.blue.opacity(0.18)))
                                .foregroundStyle(Color.blue)
                        }
                    }
                } footer: {
                    Text("版本：\(Brand.version)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
            }
            .listSectionSpacing(16)
            .font(.body)
            .environment(\.defaultMinListRowHeight, 40)
            .navigationTitle("MobileGestalt")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                if hasPendingChanges {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("应用", role: .adaptiveConfirm) {
                            showApplyConfirmation()
                        }
                        .disabled(!hasWriteAccess && !weOnADebugBuild)
                    }
                }
            }
            .onAppear {
                if ogMachineName.isEmpty {
                    ogMachineName = machineName()
                }
                let isWritable = fm.isWritableFile(atPath: MGURL.fsGestaltURL.path)
                if isWritable {
                    hasWriteAccess = true
                } else {
                    let res = wq.grantAccess(path: MGURL.fsGestaltURL.deletingLastPathComponent().path)
                    hasWriteAccess = res.0 || fm.isWritableFile(atPath: MGURL.fsGestaltURL.path)
                    if !hasWriteAccess {
                        if res.1 == -1 {
                            Alertinator.shared.alert(
                                title: "缺少 App Group 签名权限（result: -1）",
                                body: "当前侧载签名工具剥离了 App Group 容器权限，导致只能读取而无法写入 MobileGestalt。\n\n请更换保留 App Groups 能力的工具重新签名安装（免费个人自签推荐 SideStore / AltStore / Impactor / iLoader；证书重签请确保描述文件勾选了 App Groups 权限，切勿使用默认剥离权限的 Sideloadly 免费签）。"
                            )
                        } else {
                            Alertinator.shared.alert(title: "获取 MobileGestalt 写入权限失败！", body: "错误码：\(res.1)（\(res.2)）。修改将无法保存生效，请尝试重启本应用后再试。")
                        }
                    }
                }
                if store.needsGestaltReload {
                    store.needsGestaltReload = false
                    hasLoadedInitialData = true
                    store.mgCurrentDict = mgLoadData()
                } else if !hasLoadedInitialData {
                    hasLoadedInitialData = true
                    store.mgCurrentDict = mgLoadData()
                }
            }
    }

    
    private func mgLoadData() -> NSMutableDictionary {
        do {
            let mgData = try Data(contentsOf: MGURL.fsGestaltURL)
            let preCheck = mgValidatePlistData(mgData)
            guard preCheck.0 else {
                throw preCheck.1
            }
            guard let parsedBaseline = try PropertyListSerialization.propertyList(from: mgData, options: [], format: nil) as? NSDictionary,
                  let currentDict = try PropertyListSerialization.propertyList(from: mgData, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary else {
                throw "无法解析 MobileGestalt 字典数据"
            }
            let backupOutcome = try mgEnsureOriginalBackup(liveData: mgData)
            hasOriginalBackup = backupOutcome.hasBackup
            if let dirtyWarn = backupOutcome.dirtyWarning {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    Alertinator.shared.alert(
                        title: "首次备份异常状态提示",
                        body: "\(dirtyWarn)\n\n当前状态可能不是原厂状态。确认后才会把当前状态保存为原始备份。",
                        actionLabel: "确认保存",
                        action: {
                            do {
                                try mgWriteOriginalBackup(mgData)
                                hasOriginalBackup = true
                            } catch {
                                hasOriginalBackup = false
                            }
                        }
                    )
                }
            }

            let ogDict = NSDictionary(contentsOf: MGURL.systemVaultGestaltURL) ?? parsedBaseline
            guard let ogCacheExtra = ogDict["CacheExtra"] as? NSDictionary,
                  let ogArtwork = ogCacheExtra[MGKey.artwork] as? NSDictionary else {
                throw "无法从 MobileGestalt 读取原始硬件配置"
            }

            mgOgSubtype = ogArtwork["ArtworkDeviceSubType"] as? Int ?? 0
            mgOgDeviceName = ogArtwork["ArtworkDeviceProductDescription"] as? String ?? ""

            mgBaselineDict = parsedBaseline
            MGCacheDataCoordinator.shared.recordBaselineIfNeeded(liveDict: currentDict, savedOriginalDict: ogDict)
            switch MGCacheDataCoordinator.shared.resolveValidated(for: currentDict) {
            case .success((let layout, _)):
                let wapiDesc = layout.wapiOffset.map { String(format: "0x%X", $0) } ?? "N/A"
                print(String(format: "[*] (mg-cache) 本机动态解析成功：UUID=%@, 槽位=%d (%d字节), green-tea=0x%X, not-green-tea=0x%X, wapi=%@",
                             layout.uuid, layout.slotCount, layout.byteCount, layout.greenTeaOffset, layout.notGreenTeaOffset, wapiDesc))
            case .failure(let err):
                print("[!] (mg-cache) 本机动态解析未通过，已锁定二进制缓存修改：\(err.localizedDescription)")
            }
            
            if let cacheExtra = currentDict["CacheExtra"] as? NSDictionary,
               let artwork = cacheExtra[MGKey.artwork] as? NSDictionary {
                mgSubtype = artwork["ArtworkDeviceSubType"] as? Int ?? 0
                mgDeviceName = artwork["ArtworkDeviceProductDescription"] as? String ?? ""
                mgEnableDeviceName = (!mgDeviceName.isEmpty && mgDeviceName != mgOgDeviceName)
                mgProductType = cacheExtra[MGKey.prodType] as? String ?? currentOriginalMachineName()
                
            }
            
            return currentDict
        } catch {
            print("(mg) failed to get mobilegestalt: \(error.localizedDescription)")
            Haptic.shared.play(.heavy)
            Alertinator.shared.alert(title: "读取 MobileGestalt 失败！", body: "当前无法正常加载配置文件，请检查日志。", showCancel: false, actionLabel: "返回", action: { dismiss() })
        }
        
        return [:]
    }
    
    private func buildCandidateDict() throws -> NSMutableDictionary {
        let snapshotData = try PropertyListSerialization.data(fromPropertyList: store.mgCurrentDict, format: .binary, options: 0)
        guard let candidate = try PropertyListSerialization.propertyList(from: snapshotData, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary,
              let cacheExtra = candidate["CacheExtra"] as? NSMutableDictionary else {
            throw "无法构建待写入的 CacheExtra 字典！"
        }
        guard let artwork = cacheExtra[MGKey.artwork] as? NSMutableDictionary else {
            throw "检测到 ArtworkTraits (\(MGKey.artwork)) 字段缺失或非有效字典结构，为防止丢失屏幕特征已拦截写入！"
        }
        
        let targetSubtype = mgOverrideGates ? mgSubtype : mgOgSubtype
        if targetSubtype > 0 {
            artwork["ArtworkDeviceSubType"] = targetSubtype
        }
        let trimmedName = mgDeviceName.trimmingCharacters(in: .whitespacesAndNewlines)
        if mgEnableDeviceName {
            guard !trimmedName.isEmpty else {
                throw "开启“自定义机型名称”时名称不能为空！"
            }
            artwork["ArtworkDeviceProductDescription"] = trimmedName
            cacheExtra[MGKey.modelNameOuter1] = trimmedName
            cacheExtra[MGKey.modelNameOuter2] = trimmedName
        } else {
            if !mgOgDeviceName.isEmpty {
                artwork["ArtworkDeviceProductDescription"] = mgOgDeviceName
            }
            for outerKey in [MGKey.modelNameOuter1, MGKey.modelNameOuter2] {
                if let ogVal = store.originalCacheExtraValue(forKey: outerKey) {
                    cacheExtra[outerKey] = ogVal
                } else {
                    cacheExtra.removeObject(forKey: outerKey)
                }
            }
        }
        
        let safeProdType = (!isAppleIntellHD() || mgOverrideGates) ? mgProductType : currentOriginalMachineName()
        if !safeProdType.isEmpty {
            cacheExtra[MGKey.prodType] = safeProdType
        }
        for item in customKeys {
            if let blockedReason = mgIsDangerousCacheExtraKey(item.key) {
                if item.isOn {
                    throw "自定义键 \(item.key) 已被防白苹果护栏拦截：\(blockedReason)"
                }
                continue
            }
            if item.isOn {
                cacheExtra[item.key] = item.plistValue
            } else if let ogVal = store.originalCacheExtraValue(forKey: item.key) {
                cacheExtra[item.key] = ogVal
            } else {
                cacheExtra.removeObject(forKey: item.key)
            }
        }

        // Self-healing sanitizer: strip non-cached iOS 27 keys and binary CacheData slot keys from CacheExtra
        // in case the device was previously polluted by an older third-party tool before installing Gestalt.
        if raveSupported() {
            cacheExtra.removeObject(forKey: MGKey.regionInfo)
            cacheExtra.removeObject(forKey: "0L5PkT61qoH1b/B1USWqjQ")
        }
        for conflictKey in ["iyfxmLogGVIaH7aEgqwcIA", "4snMZS8LJkSctKypt2m+xA", "hiHut/WR+B9Lx/vd0WyeNg", "green-tea", "not-green-tea", "wapi"] + MGKey.advAppIntellKeys + MGKey.mediaHealthAllKeys + MGKey.experimentalCacheSlotKeys {
            cacheExtra.removeObject(forKey: conflictKey)
        }
        return candidate
    }
    
    // 变更预览按 Tina 定的固定顺序排：地区代码 → 销售地区 → 监管型号 → green-tea → not-green-tea → wapi；
    // 不在表里的改动排在最后（保持原顺序），序号从 1 开始重排。
    private func orderedDiffItems(_ diffs: [MGDiffItem]) -> [MGDiffItem] {
        func rank(of item: MGDiffItem) -> Int {
            switch item.keyPath {
            case MGKey.regionCode: return 0
            case MGKey.regionSysconfig: return 1
            case MGKey.regionInfo: return 2
            case MGKey.regModelNumber: return 3
            default: break
            }
            switch item.id {
            case "CacheData.green-tea": return 4
            case "CacheData.not-green-tea": return 5
            case "CacheData.wapi": return 6
            default: return 7
            }
        }
        return diffs.sorted { rank(of: $0) < rank(of: $1) }
    }

    // 弹框一行放不下 "销售地区 (RegionInfoFromSysconfig)" 和 "监管型号 (RegulatoryModelNumber)"，
    // 只在预览里把两个英文名缩短，其它地方的完整键名不动。
    private func shortPreviewLabel(_ label: String) -> String {
        label
            .replacingOccurrences(of: " (RegionInfoFromSysconfig)", with: " (RegionInfo)")
            .replacingOccurrences(of: " (RegulatoryModelNumber)", with: " (RegulatoryModel)")
    }

    // "false (0x00 · 已解除)" → "false"；"1.5 (Float)" → "1.5"
    private func plainDiffValue(_ text: String) -> String {
        if let range = text.range(of: " (") {
            return String(text[..<range.lowerBound])
        }
        return text
    }

    private func showApplyConfirmation() {
        do {
            let candidate = try buildCandidateDict()
            if case .failure(let cacheErr) = MGCacheDataCoordinator.shared.validateTransition(from: mgBaselineDict, to: candidate) {
                throw cacheErr.localizedDescription
            }
            let diffs = mgComputeDiff(from: mgBaselineDict, to: candidate)
            if diffs.isEmpty {
                Alertinator.shared.alert(title: "没有待应用的更改", body: "当前各项配置与系统缓存文件中的内容完全一致，无需重复写入。", showCancel: true)
                return
            }
            var lines = ["本次更改内容："]
            for (index, item) in orderedDiffItems(diffs).enumerated() {
                lines.append("\(index + 1). \(shortPreviewLabel(item.label))")
                lines.append("    \(plainDiffValue(item.beforeText)) → \(plainDiffValue(item.afterText))")
            }
            lines.append("")
            lines.append("如果注销后没有生效，请手动重启！")
            Alertinator.shared.alert(
                title: "确认注销设备后更改生效",
                body: lines.joined(separator: "\n"),
                actionLabel: "确认注销",
                action: { mgCommit(candidate) }
            )
        } catch {
            Alertinator.shared.alert(title: "无法应用更改", body: "\(error.localizedDescription)")
        }
    }

    private func promptGestaltFactoryRestore() {
        Alertinator.shared.alert(
            title: "确认一键恢复原始配置？",
            body: "",
            actionLabel: "确认恢复",
            action: {
                switch mgExecuteFactoryRestore() {
                case .restoredSuccessfully(let details):
                    Haptic.shared.play(.soft)
                    GestaltStore.shared.needsGestaltReload = true
                    Alertinator.shared.alert(
                        title: "已恢复并校验参数！",
                        body: details,
                        actionLabel: "立即注销",
                        action: { app.respring() }
                    )
                case .blocked(let title, let reason):
                    Alertinator.shared.alert(title: title, body: reason)
                case .failed(let reason):
                    Alertinator.shared.alert(title: "还原 MobileGestalt 失败！", body: reason)
                }
            }
        )
    }

    private func mgCommit(_ mgDictToApply: NSMutableDictionary) {
        do {
            let data = try PropertyListSerialization.data(fromPropertyList: mgDictToApply, format: .binary, options: 0)
            let res = mgWriteDetailed(data)
            
            if res.0 {
                print("[*] successfully overwrote and verified mobilegestalt!")
                Haptic.shared.play(.soft)
                store.mgCurrentDict = mgLoadData()
                app.respring()
            } else {
                throw res.1
            }
        } catch {
            print("(mg) failed to apply mobilegestalt: \(error.localizedDescription)")
            Alertinator.shared.alert(title: "应用 MobileGestalt 失败！", body: "\(error.localizedDescription)")
        }
    }
    
}

#Preview {
    GestaltView()
        .environmentObject(AppModel())
}
