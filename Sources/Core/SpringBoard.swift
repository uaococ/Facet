// SPDX-License-Identifier: GPL-3.0-only
//
//  SpringBoard.swift
//  Catalog of SpringBoard / global-domain preference switches and the model
//  that reads, toggles and applies them.
//
//  Key names and target domains are taken from leminlimez/Nugget's tweak_loader
//  (GPL-3.0). Nugget delivers them through the Managed Preferences domain via a
//  backup restore; Facet writes the matching user-domain preference file through
//  hotd0g instead. These are private keys: a project using one does not mean it
//  is honored on every iOS version or device.
//

import Foundation
import SwiftUI

/// One boolean preference switch. "On" means the key is present and true; "off"
/// means the key is removed.
struct SBTweak: Identifiable {
    let key: String
    let domain: PlistDomain
    let group: String
    let titleKey: String
    let detailKey: String
    /// Bound with BSDefaultDomainOptionInternalOnly (0x4) in iOS 27 SpringBoardFoundation;
    /// ignored on customer builds unless internal UI is enabled.
    var internalOnly: Bool = false
    /// Optional non-boolean value to write when toggled on (nil writes `true`).
    var onValue: Any? = nil
    /// Companion boolean keys in the same domain toggled alongside `key`.
    var companionKeys: [String] = []
    /// Additional domains that receive the same `key` / `onValue` alongside `domain`.
    var companionDomains: [PlistDomain] = []
    /// Minimum iOS major version required to show this tweak.
    var minOSMajor: Int? = nil
    /// Hide on newer iPhone hardware majors that already ship this feature natively
    /// (e.g. `16` shows on iPhone16,* and older, hides on iPhone17,* / 16 series and newer).
    var maxIPhoneMajor: Int? = nil

    var id: String { key }
}

private enum DeviceFilter {
    static let osMajor: Int = ProcessInfo.processInfo.operatingSystemVersion.majorVersion

    /// Parses `iPhone18,2` -> `18`; returns `nil` on non-iPhone devices.
    static let iPhoneMajor: Int? = {
        var sys = utsname()
        uname(&sys)
        let id = withUnsafePointer(to: &sys.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        guard id.hasPrefix("iPhone") else { return nil }
        let rest = id.dropFirst("iPhone".count)
        let digits = rest.prefix { $0.isNumber }
        return Int(digits)
    }()

    static func matches(_ tweak: SBTweak) -> Bool {
        if let minOS = tweak.minOSMajor, osMajor < minOS { return false }
        if let maxHW = tweak.maxIPhoneMajor, let hw = iPhoneMajor, hw > maxHW { return false }
        return true
    }
}

enum SBCatalog {
    static let groups: [String] = [
        "灵动岛", "锁屏", "电源", "日期与时间", "状态栏",
        "通知", "主屏幕",
        "显示", "Safari 浏览器", "剪贴板", "辅助与触感",
        "相机", "进阶与 iOS 27 特性",
        "开发者",
    ]

    static let tweaks: [SBTweak] = [
        // Dynamic Island
        SBTweak(key: "SBAlwaysShowSystemApertureInSnapshots", domain: .springboard, group: "灵动岛",
                titleKey: "截图总带灵动岛",
                detailKey: "在有灵动岛的机型上，即使没有实时活动，截图也会保留灵动岛。",
                internalOnly: true),
        SBTweak(key: "SBSuppressDynamicIslandCompletely", domain: .springboard, group: "灵动岛",
                titleKey: "隐藏灵动岛界面",
                detailKey: "使用时隐藏软件的灵动岛界面，物理开孔还在。",
                internalOnly: true),
        // Lock Screen
        SBTweak(key: "SBShowAuthenticationEngineeringUI", domain: .springboard, group: "锁屏",
                titleKey: "显示认证调试线",
                detailKey: "锁屏认证时画出红／绿工程指示线。",
                internalOnly: true),
        SBTweak(key: "SBNeverBreadcrumb", domain: .springboard, group: "锁屏",
                titleKey: "隐藏返回 App 提示",
                detailKey: "跨 App 跳转后，去掉左上角「返回某 App」的入口。"),
        SBTweak(key: "SBShowSupervisionTextOnLockScreen", domain: .springboard, group: "锁屏",
                titleKey: "锁屏显示监管文字",
                detailKey: "在锁屏上显示设备监管说明。"),
        SBTweak(key: "SBDontLockAfterCrash", domain: .springboard, group: "锁屏",
                titleKey: "崩溃后不锁屏",
                detailKey: "SpringBoard 崩溃后保持解锁，不退回锁屏。"),
        // Power
        SBTweak(key: "SBHideACPower", domain: .springboard, group: "电源",
                titleKey: "隐藏充电提示",
                detailKey: "隐藏屏幕上的充电提示，不影响充电本身。"),
        SBTweak(key: "SBDontDimOrLockOnAC", domain: .springboard, group: "电源",
                titleKey: "充电时保持亮屏",
                detailKey: "接电时屏幕不自动变暗和锁定。"),
        SBTweak(key: "SBHideLowPowerAlerts", domain: .springboard, group: "电源",
                titleKey: "隐藏低电量弹窗",
                detailKey: "隐藏低电量提醒，不会自动开启低电量模式。"),
        // Date & Time
        SBTweak(key: "AppleICUTimeFormatStrings", domain: .globalPreferences, group: "日期与时间",
                titleKey: "系统时间显示秒数（HH:mm:ss）",
                detailKey: "让系统和 App 内的时间显示秒数（不含状态栏）。",
                onValue: ["1": "HH:mm:ss", "2": "HH:mm:ss"]),
        // Status Bar
        SBTweak(key: "UIStatusBarShowBuildVersion", domain: .globalPreferences, group: "状态栏",
                titleKey: "状态栏显示构建号",
                detailKey: "把状态栏时钟位置换成系统构建号。"),
        SBTweak(key: "SBDisableClockIconSecondsHand", domain: .globalPreferences, group: "状态栏",
                titleKey: "停住时钟图标秒针",
                detailKey: "让时钟 App 图标上的秒针停止走动。"),
        
        SBTweak(key: "SBStatusBarSingleTapOpensControlCenter", domain: .globalPreferences, group: "状态栏",
                titleKey: "单击状态栏直接打开控制中心",
                detailKey: "点按一下顶部状态栏即可直接呼出控制中心，无需下拉。",
                companionDomains: [.springboard]),
        SBTweak(key: "SBShowRSSI", domain: .globalPreferences, group: "状态栏",
                titleKey: "状态栏信号显示数字 RSSI（dBm）",
                detailKey: "在状态栏信号区域直接显示蜂窝网络数字信号强度（dBm）。",
                companionDomains: [.springboard]),
        
        
        SBTweak(key: "SBSuppressNoSimAlert", domain: .globalPreferences, group: "通知",
                titleKey: "永久屏蔽「未安装 SIM 卡」弹窗",
                detailKey: "无卡备用机开机或切飞行模式时不再弹出「未安装 SIM 卡」提示框。",
                companionDomains: [.springboard]),
        SBTweak(key: "SBAllowNotificationsDuringScreenSharing", domain: .globalPreferences, group: "通知",
                titleKey: "录屏 / 投屏时允许弹出通知横幅",
                detailKey: "在屏幕录制或隔空播放镜像投屏期间继续正常显示通知横幅。",
                companionDomains: [.springboard]),
        // Home Screen & Animations
        SBTweak(key: "SBForceAllAppsToSupportLimitedResizing", domain: .globalPreferences, group: "主屏幕",
                titleKey: "强制所有 App 支持小窗与自由缩放",
                detailKey: "在折叠屏 / 台前调度多任务下允许任意未适配应用自由调整窗口尺寸。",
                companionDomains: [.springboard],
                minOSMajor: 26),
        SBTweak(key: "SBDisableIconFlyInAnimation", domain: .globalPreferences, group: "主屏幕",
                titleKey: "跳过解锁桌面图标飞入动画",
                detailKey: "解锁进入桌面时直接展示图标，跳过图标飞入过渡动画。",
                companionDomains: [.springboard]),
        SBTweak(key: "SBDisableSnapshots", domain: .globalPreferences, group: "主屏幕",
                titleKey: "关闭退后台多任务卡片截屏快照",
                detailKey: "退出应用时不再截取后台多任务预览图，减少退后台卡顿与隐私暴露。",
                companionDomains: [.springboard]),
        SBTweak(key: "SBDisableParallax", domain: .globalPreferences, group: "主屏幕",
                titleKey: "关闭壁纸与图标视差动效",
                detailKey: "关闭倾斜手机时主屏幕壁纸与图标的视差位移效果。",
                companionDomains: [.springboard]),
        SBTweak(key: "SBSuppressAppShortcutTruncation", domain: .globalPreferences, group: "主屏幕",
                titleKey: "桌面长按快捷菜单不截断长标题",
                detailKey: "长按桌面应用图标弹出的快捷菜单完整显示长标题，不再省略截断。",
                companionDomains: [.springboard]),
        SBTweak(key: "EnableWakeGestureHaptic", domain: .coreMotion, group: "主屏幕",
                titleKey: "抬腕唤醒时触发震动反馈",
                detailKey: "每次抬起手机自动唤醒点亮屏幕时提供轻柔触感震动反馈。"),
        // Display (verified non-internal QuartzCore preference)
        SBTweak(key: "CAEnableExternalHighRefreshRateAndVRR", domain: .coreAnimation, group: "显示",
                titleKey: "外接显示器高刷与 VRR",
                detailKey: "为外接 USB-C 显示器解锁高刷新率与可变刷新率（VRR）。"),
        // Safari (verified non-internal MobileSafari / SafariShared preferences)
        SBTweak(key: "DebugUnlimitedTabsEnabled", domain: .safari, group: "Safari 浏览器",
                titleKey: "解除 Safari 500 个标签页上限",
                detailKey: "移除 Safari 最多打开 500 个标签页的数量限制。"),
        SBTweak(key: "WBSAutoDarkModeEnabled", domain: .safari, group: "Safari 浏览器",
                titleKey: "Safari 网页全局自动深色模式",
                detailKey: "开启 Safari 内置的原生网页自动暗黑适配（白底网页自动转深色，iOS 27+）。",
                minOSMajor: 27),
        // Clipboard (verified non-internal pasted preferences)
        SBTweak(key: "UseContinuity", domain: .pasteboard, group: "剪贴板",
                titleKey: "保留接力，单独关闭通用剪贴板",
                detailKey: "仅关闭跨设备剪贴板同步，不影响 Mac/iPad 接力（Handoff）。",
                onValue: false),
        SBTweak(key: "AnnounceAllPastes", domain: .pasteboard, group: "剪贴板",
                titleKey: "强制提示所有静默粘贴",
                detailKey: "连系统原本静默放行的剪贴板读取也强制弹出顶部横幅，抓偷读神器。"),
        SBTweak(key: "PlaySoundOnPaste", domain: .pasteboard, group: "剪贴板",
                titleKey: "粘贴与读取时播放提示音",
                detailKey: "只要有应用读取或粘贴剪贴板就播放系统提示音。"),
        // Accessibility & Haptics (verified non-internal AccessibilityUtilities preferences)
        SBTweak(key: "AXSBackTapConfirmationBannerEnabled", domain: .accessibility, group: "辅助与触感",
                titleKey: "隐藏轻点背面确认横幅",
                detailKey: "触发「轻点背面」时不再在顶部弹出提示横幅。",
                onValue: false),
        SBTweak(key: "AXSHapticMusicEnhancedPercussion", domain: .accessibility, group: "辅助与触感",
                titleKey: "音乐触感：增强鼓点与打击乐",
                detailKey: "增强音乐触感反馈中的鼓点与低频节奏震动。"),
        SBTweak(key: "AXSHapticMusicEnhancedVocals", domain: .accessibility, group: "辅助与触感",
                titleKey: "音乐触感：增强人声",
                detailKey: "增强音乐触感反馈中的人声震动层次。"),
        SBTweak(key: "AXSAssistiveTouchBubbleModeEnabled", domain: .accessibility, group: "辅助与触感",
                titleKey: "辅助触控气泡模式",
                detailKey: "为辅助触控（小白点）开启悬浮气泡交互样式。"),
        // Camera (verified retail-off preferences in com.apple.camera.plist)
        SBTweak(key: "CAMUserPreferenceEnableHistogram", domain: .camera, group: "相机",
                titleKey: "实时直方图",
                detailKey: "在原生相机取景框中显示实时亮度/色彩直方图。",
                companionKeys: ["CAMFeatureDevelopmentEnableHistogram"]),
        SBTweak(key: "CAMUserPreferenceEnableZoomPIP", domain: .camera, group: "相机",
                titleKey: "长焦画中画小窗",
                detailKey: "高倍率变焦时在角落显示全景定位小窗。"),
        SBTweak(key: "CAMUserPreferenceEnableCaptureIndicators", domain: .camera, group: "相机",
                titleKey: "取景框专业参数指示器",
                detailKey: "开启相机顶部参数指示器总开关。",
                companionKeys: ["CAMFeatureDevelopmentCaptureIndicatorsSupported"]),
        SBTweak(key: "CAMUserPreferenceAlwaysShowExposureDurationIndicator", domain: .camera, group: "相机",
                titleKey: "常驻显示快门速度",
                detailKey: "在取景框中始终显示当前曝光时长。"),
        SBTweak(key: "CAMUserPreferenceAlwaysShowWhiteBalanceIndicator", domain: .camera, group: "相机",
                titleKey: "常驻显示白平衡",
                detailKey: "在取景框中始终显示当前色温白平衡。"),
        SBTweak(key: "CAMUserPreferenceAlwaysShowLensApertureIndicator", domain: .camera, group: "相机",
                titleKey: "常驻显示物理光圈",
                detailKey: "在相机取景框顶部始终显示当前物理光圈数值。"),
        SBTweak(key: "CAMUserPreferenceAlwaysShowLensPositionIndicator", domain: .camera, group: "相机",
                titleKey: "常驻显示对焦位置",
                detailKey: "在相机取景框顶部始终显示当前对焦距离指示器。"),
        SBTweak(key: "CAMUserPreferenceAlwaysShowFrontPIPIndicator", domain: .camera, group: "相机",
                titleKey: "常驻显示双摄前置画中画指示器",
                detailKey: "在取景框中始终显示同步双拍前置小窗状态。"),
        SBTweak(key: "CAMUserPreferenceDisableBurstFromTimer", domain: .camera, group: "相机",
                titleKey: "倒计时只拍 1 张（关闭 10 连拍）",
                detailKey: "使用定时自拍时仅拍单张照片，不再强制连拍 10 张占相册。"),
        SBTweak(key: "CAMUserPreferencePreserveAllSettings", domain: .camera, group: "相机",
                titleKey: "一键保留全部相机设置",
                detailKey: "冷启动后完整保留所有相机模式、参数与控制项状态。"),
        SBTweak(key: "CAMUserPreferenceStarburstMitigation", domain: .camera, group: "相机",
                titleKey: "夜景星芒与眩光抑制",
                detailKey: "开启夜景强光源星芒与眩光抑制处理。"),
        SBTweak(key: "CAMUserPreferenceProvenanceCaptureEnabled", domain: .camera, group: "相机",
                titleKey: "C2PA 真实性数字凭证拍摄",
                detailKey: "在拍摄照片中写入防篡改 C2PA 内容来源与真实性凭证。"),
        SBTweak(key: "CAMUserPreferenceSolCamShowOrientationOverlay", domain: .camera, group: "相机",
                titleKey: "方向指示叠加层",
                detailKey: "在相机取景界面中显示方向辅助叠加层。"),
        SBTweak(key: "CAMFeatureDevelopmentDisableAudio", domain: .camera, group: "相机",
                titleKey: "录像强制静音",
                detailKey: "录像时禁用麦克风收音，录制纯画面无声视频。"),
        SBTweak(key: "CAMFeatureDevelopmentUsePhoneAltLayout", domain: .camera, group: "相机",
                titleKey: "相机备选界面布局",
                detailKey: "启用系统内置的相机备选界面布局。"),
        SBTweak(key: "CAMFeatureDevelopmentFrontRearSimultaneousVideo", domain: .camera, group: "相机",
                titleKey: "前后双摄同时录像",
                detailKey: "在原生相机中开启前后摄像头双景录像。",
                companionKeys: [
                    "CAMUserPreferenceEnableFrontRearSimultaneousVideo",
                    "CAMUserPreferencePreserveFrontRearSimultaneousVideoEnabled",
                ]),

        // Camera Features (auto-hidden on devices/OS versions that already ship or lack them)
        SBTweak(key: "CAMFeatureDevelopmentAllowSuperWideTeleNightMode", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "超广角与长焦夜景模式",
                detailKey: "在旧机型上为超广角和长焦镜头启用夜景模式。",
                maxIPhoneMajor: 12),
        SBTweak(key: "CAMFeatureDevelopmentAllowCinematicAudio", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "电影级混音音频",
                detailKey: "在旧机型上开启电影级空间混音录制能力。",
                maxIPhoneMajor: 16),
        SBTweak(key: "CAMFeatureDevelopmentAllowTrueVideo", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "TrueVideo",
                detailKey: "在旧机型上开启 TrueVideo 录制能力。",
                maxIPhoneMajor: 16),
        SBTweak(key: "CAMFeatureDevelopmentAllowSmartFraming", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "智能构图（Smart Framing）",
                detailKey: "在旧机型上解锁人物居中与智能构图能力。",
                minOSMajor: 26,
                maxIPhoneMajor: 17),
        SBTweak(key: "CAMFeatureDevelopmentAllowAutoSmartFraming", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "自动智能构图",
                detailKey: "在旧机型上开启自动智能构图调整。",
                minOSMajor: 26,
                maxIPhoneMajor: 17),
        SBTweak(key: "CAMFeatureDevelopmentPersonalPhotographerSupported", domain: .camera, group: "进阶与 iOS 27 特性",
                titleKey: "个人摄影师模式",
                detailKey: "开启 iOS 27 个人摄影师辅助拍摄模式。",
                onValue: 1,
                companionKeys: [
                    "CAMFeatureDevelopmentPersonalPhotographerInVideoModeSupported",
                    "CAMFeatureDevelopmentAlwaysShowPersonalPhotographerCaptureButton",
                ],
                minOSMajor: 27),
        // Developer
        SBTweak(key: "showInternalWidgets", domain: .chronod, group: "开发者",
                titleKey: "解锁系统隐藏内部小组件",
                detailKey: "在桌面小组件库中显示系统自带的隐藏内部诊断小组件。"),
        SBTweak(key: "MetalForceHudEnabled", domain: .globalPreferences, group: "开发者",
                titleKey: "Metal 性能 HUD",
                detailKey: "在用 Metal 渲染的 App 上强制显示性能浮层。"),
        SBTweak(key: "AccessoryDeveloperEnabled", domain: .globalPreferences, group: "开发者",
                titleKey: "配件开发者模式",
                detailKey: "开启配件开发者选项。"),
    ]

    /// On iOS 27+, `/private/var/mobile/Library/Preferences/com.apple.springboard.plist`
    /// is unwritable from a sandboxed app (though writable under TrollStore).
    static var springboardDomainWritable: Bool {
        if Hotd0g.isUnsandboxed { return true }
        return !ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0))
    }

    static var availableTweaks: [SBTweak] {
        let base = springboardDomainWritable ? tweaks : tweaks.filter { $0.domain != .springboard }
        return base.filter { DeviceFilter.matches($0) }
    }

    static var availableGroups: [String] {
        let active = Set(availableTweaks.map(\.group))
        return groups.filter { active.contains($0) }
    }

    static func availableTweaks(for domains: Set<PlistDomain>) -> [SBTweak] {
        availableTweaks.filter { domains.contains($0.domain) }
    }

    static func availableGroups(for domains: Set<PlistDomain>) -> [String] {
        let active = Set(availableTweaks(for: domains).map(\.group))
        return groups.filter { active.contains($0) }
    }

    static func tweaks(in group: String, domains: Set<PlistDomain>) -> [SBTweak] {
        availableTweaks(for: domains).filter { $0.group == group }
    }

    static func tweaks(in group: String) -> [SBTweak] {
        availableTweaks.filter { $0.group == group }
    }

    static func tweaks(for domain: PlistDomain) -> [SBTweak] {
        availableTweaks.filter { $0.domain == domain }
    }
}

@MainActor
final class SpringBoardModel: ObservableObject {
    /// Desired on/off state per key, seeded from disk.
    @Published var state: [String: Bool] = [:]
    @Published var busy = false
    @Published var busyTitle = ""
    @Published var log: [String] = []
    @Published var alertMessage: String?
    @Published var loaded = false
    @Published var diagnostics = ""
    /// Set when an apply succeeded, so the view can offer a NeoSpring respring.
    @Published var suggestRespring = false

    private var baseline: [String: Bool] = [:]

    var accessMethod: String { PlistStore.shared.accessMethod }

    func hasBackup(for domains: Set<PlistDomain>) -> Bool {
        domains.contains { PlistStore.shared.hasBackup($0) }
    }



    func isDirty(for domains: Set<PlistDomain>) -> Bool {
        SBCatalog.availableTweaks(for: domains).contains { state[$0.key] != baseline[$0.key] }
    }

    func load() async {
        guard !loaded else { return }
        let store = PlistStore.shared
        let allTweaks = SBCatalog.availableTweaks
        let sbWritable = SBCatalog.springboardDomainWritable
        let activeDomains = Array(Set(allTweaks.flatMap { [$0.domain] + $0.companionDomains.filter { sbWritable || $0 != .springboard } }))
        let snapshot: [String: Bool] = await Task.detached {
            var dicts: [PlistDomain: [String: Any]] = [:]
            for domain in activeDomains {
                dicts[domain] = store.dictionary(for: domain)
            }
            func matches(_ tweak: SBTweak, in dict: [String: Any]) -> Bool {
                if let expectedBool = tweak.onValue as? Bool {
                    return (dict[tweak.key] as? Bool) == expectedBool
                } else if tweak.onValue is Int {
                    return ((dict[tweak.key] as? Int) ?? 0) != 0
                } else if tweak.onValue != nil {
                    return dict[tweak.key] != nil
                } else {
                    return (dict[tweak.key] as? Bool) ?? false
                }
            }
            var result: [String: Bool] = [:]
            for tweak in allTweaks {
                let domainsToCheck = [tweak.domain] + tweak.companionDomains.filter { sbWritable || $0 != .springboard }
                result[tweak.key] = domainsToCheck.allSatisfy { matches(tweak, in: dicts[$0] ?? [:]) }
            }
            return result
        }.value
        state = snapshot
        baseline = snapshot
        loaded = true
        FacetLog.shared.append("[springboard] loaded \(snapshot.count) toggles from system plists")
    }

    func apply(domains: Set<PlistDomain> = Set(PlistDomain.allCases)) async {
        guard !busy else { return }
        busy = true
        busyTitle = "正在应用…"
        log = []
        let collector = LineCollector(tag: "springboard")
        let desired = state
        let base = baseline
        let store = PlistStore.shared
        let sbWritable = SBCatalog.springboardDomainWritable
        let targetDomains = PlistDomain.allCases.filter { domains.contains($0) && (sbWritable || $0 != .springboard) }

        let result: Result<Set<PlistDomain>, Error> = await Task.detached(priority: .userInitiated) {
            do {
                var writtenDomains: Set<PlistDomain> = []
                var perDomainChanges: [PlistDomain: [String: Any?]] = [:]
                for tweak in SBCatalog.availableTweaks(for: domains) where desired[tweak.key] != base[tweak.key] {
                    let writeDomains = ([tweak.domain] + tweak.companionDomains).filter { domains.contains($0) && (sbWritable || $0 != .springboard) }
                    for domain in writeDomains {
                        var changes = perDomainChanges[domain] ?? [:]
                        if desired[tweak.key] == true {
                            changes.updateValue(tweak.onValue ?? true, forKey: tweak.key)
                            for extra in tweak.companionKeys {
                                changes.updateValue(true, forKey: extra)
                            }
                        } else {
                            changes.updateValue(Optional<Any>.none, forKey: tweak.key)
                            for extra in tweak.companionKeys {
                                changes.updateValue(Optional<Any>.none, forKey: extra)
                            }
                        }
                        perDomainChanges[domain] = changes
                    }
                }
                for domain in targetDomains {
                    if let changes = perDomainChanges[domain], !changes.isEmpty {
                        _ = try store.write(domain, changes: changes, log: { collector.add($0) })
                        writtenDomains.insert(domain)
                    }
                }
                if writtenDomains.contains(.globalPreferences) {
                    store.flushPreferencesDaemon(for: .springboard)
                }
                return .success(writtenDomains)
            } catch {
                collector.add("[Err] \(error.localizedDescription)")
                return .failure(error)
            }
        }.value

        busy = false
        log = collector.snapshot
        switch result {
        case .success(let writtenDomains):
            for tweak in SBCatalog.availableTweaks(for: domains) {
                baseline[tweak.key] = desired[tweak.key]
            }
            let summary = Self.activationSummary(for: writtenDomains, restoring: false)
            suggestRespring = summary.wantsRespring
            alertMessage = summary.message
        case .failure(let error):
            suggestRespring = false
            alertMessage = "失败：" + error.localizedDescription
        }
    }

    func restoreOriginal(domains: Set<PlistDomain> = Set(PlistDomain.allCases)) async {
        guard !busy else { return }
        busy = true
        busyTitle = "正在还原…"
        log = []
        let collector = LineCollector(tag: "springboard")
        let store = PlistStore.shared
        let targetDomains = PlistDomain.allCases.filter { domains.contains($0) && store.hasBackup($0) }
        let result: Result<Set<PlistDomain>, Error> = await Task.detached(priority: .userInitiated) {
            do {
                var restoredDomains: Set<PlistDomain> = []
                for domain in targetDomains {
                    _ = try store.restore(domain, log: { collector.add($0) })
                    restoredDomains.insert(domain)
                }
                return .success(restoredDomains)
            } catch {
                collector.add("[Err] \(error.localizedDescription)")
                return .failure(error)
            }
        }.value
        busy = false
        log = collector.snapshot
        switch result {
        case .success(let restoredDomains):
            loaded = false
            await load()
            let summary = Self.activationSummary(for: restoredDomains, restoring: true)
            suggestRespring = summary.wantsRespring
            alertMessage = summary.message
        case .failure(let error):
            suggestRespring = false
            alertMessage = "失败：" + error.localizedDescription
        }
    }

    private static func activationSummary(for domains: Set<PlistDomain>, restoring: Bool) -> (wantsRespring: Bool, message: String) {
        let acts = Set(domains.map(\.activation))
        if acts.contains(.respring) {
            return (
                true,
                restoring
                    ? L("Original preferences restored. Refresh SpringBoard to apply.")
                    : L("Changes written. Refresh SpringBoard to apply them.")
            )
        }
        if acts == [.relaunchApp("Camera")] {
            return (
                false,
                restoring
                    ? L("Original Camera preferences restored. Force-quit and reopen Camera to apply.")
                    : L("Camera settings saved. Force-quit and reopen Camera to apply.")
            )
        }
        if acts == [.relaunchApp("Safari")] {
            return (
                false,
                restoring
                    ? L("Original Safari preferences restored. Force-quit and reopen Safari to apply.")
                    : L("Safari settings saved. Force-quit and reopen Safari to apply.")
            )
        }
        if acts.contains(.rebootDaemon) {
            return (
                false,
                restoring
                    ? L("Original preferences restored. Restart your device if the background service does not reload immediately.")
                    : L("Changes saved. Restart your device if the background service does not pick them up immediately.")
            )
        }
        return (
            false,
            restoring
                ? L("Original preferences restored and active immediately.")
                : L("Changes saved and active immediately.")
        )
    }

    func runDiagnostics() async {
        guard !busy else { return }
        busy = true
        busyTitle = "正在运行诊断…"
        let text = await Task.detached { PlistStore.shared.diagnostics() }.value
        diagnostics = text
        busy = false
    }
}
