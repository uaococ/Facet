// SPDX-License-Identifier: GPL-3.0-only
// Standalone Foundation regression checks. Run scripts/test-status-bar.sh on macOS.
import Foundation

@main
enum StatusBarArchiveTests {
    static func main() throws {
        try checkHiddenIcons()
        try checkCellularBadges()
        try checkTransfer()
        try checkWriteSafetyValidation()
        let names: [String?] = ["Primary", "电信🌏", String(repeating: "星", count: 70), nil]
        let bars: [Int?] = [nil, 0, 4]
        for primary in names {
            for secondary in names {
                for count in bars {
                    let data = StatusBarArchive.data(
                        primaryCarrier: primary,
                        secondaryCarrier: secondary,
                        primaryBars: count,
                        secondaryBars: count
                    )!
                    check(data, primary: primary, secondary: secondary)
                }
            }
        }

        // Mixed archives should not require unarchiving unrelated system classes.
        var config = StatusBarConfig()
        config.secondaryCarrierOn = true
        config.secondaryCarrier = "Secondary"
        config.batteryOn = true
        config.wifiOn = true
        config.timeOn = true
        config.time = "12:34"
        let mixed = StatusBarArchive.data(from: config)!
        check(mixed, primary: nil, secondary: config.secondaryCarrier)

        let plist = try PropertyListSerialization.propertyList(from: mixed, format: nil)
        let xml = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        check(xml, primary: nil, secondary: config.secondaryCarrier)
        precondition(StatusBarArchive.carrierNames(from: Data("invalid".utf8)) == nil)
        print("Status bar archive checks passed")
    }

    private static func checkTransfer() throws {
        let empty = StatusBarConfig()
        for (_, key) in StatusBarConfig.items {
            var saved = StatusBarConfig()
            saved.carrier = "Primary"
            saved.secondaryCarrier = "Secondary"
            saved.time = "12:00"
            saved[keyPath: key] = true
            var reset = saved
            reset[keyPath: key] = false
            precondition(reset.removesLastOverride(from: saved))
            precondition(!saved.removesLastOverride(from: empty))
        }

        var config = StatusBarConfig()
        config.carrier = "示例📱"
        config.carrierOn = true
        config.hideVPN = true
        let preset = StatusPreset(name: "日常", config: config)
        let settings = PortableSettings(version: 1, status: config, presets: [preset],
                                        preferences: ["known": false, "unknown": true])
        let data = try JSONEncoder().encode(settings)
        let imported = try PortableSettings.decode(data, archive: true, allowed: ["known"])
        precondition(imported.preferences == ["known": false])
        precondition(imported.status == config && imported.presets == [preset])
        let classic = try PortableSettings.decode(data, archive: false, allowed: [])
        precondition(!classic.status.hideVPN && !classic.presets[0].config.hideVPN)
        precondition(classic.status.carrier == config.carrier)
        let duplicate = try? PortableSettings.validated([preset, preset], archive: true)
        precondition(duplicate == nil)
        config.battery = 101
        precondition((try? config.validated(archive: true)) == nil)
        let oversized = Data(count: PortableSettings.byteLimit + 1)
        precondition((try? PortableSettings.decode(oversized, archive: true, allowed: [])) == nil)
        let unknown = PortableSettings(version: 2, status: empty, presets: [], preferences: [:])
        let newer = try JSONEncoder().encode(unknown)
        precondition((try? PortableSettings.decode(newer, archive: true, allowed: [])) == nil)
    }

    private static func checkHiddenIcons() throws {
        let icons: [WritableKeyPath<StatusBarConfig, Bool>] = [
            \.hideVPN, \.hideLocation, \.hideRotationLock, \.hideAlarm, \.hideRingerSilence, \.hideQuietMode, \.hideBluetooth,
        ]
        let empty = StatusBarConfig()
        precondition(!empty.removesLastOverride(from: empty))
        for icon in icons {
            var saved = StatusBarConfig()
            saved[keyPath: icon] = true
            let previous = try JSONDecoder().decode(StatusBarConfig.self, from: JSONEncoder().encode(saved))
            precondition(empty.removesLastOverride(from: previous))
            precondition(!saved.removesLastOverride(from: previous))
            for remaining in icons where remaining != icon {
                var desired = empty
                desired[keyPath: remaining] = true
                precondition(!desired.removesLastOverride(from: previous))
            }
        }

        var previous = StatusBarConfig()
        previous.hideVPN = true
        var desired = StatusBarConfig()
        desired.carrierOn = true
        precondition(!desired.removesLastOverride(from: previous))
        desired.carrier = "Primary"
        desired.gsmOn = true
        desired.gsmBars = 0
        previous = desired
        previous.hideVPN = true
        precondition(!desired.removesLastOverride(from: previous))
        let data = StatusBarArchive.data(from: desired)!
        check(data, primary: "Primary", secondary: nil)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as! [String: Any]
        let objects = plist["$objects"] as! [Any]
        let entries = objects.compactMap { $0 as? [String: Any] }
        precondition(!entries.contains { $0["vpnEntry"] != nil })
        precondition(entries.contains { $0["displayValue"] as? Int == 0 })
        precondition(entries.contains { $0["type"] as? Int == 10 })

        // Verify cellular network type encoding and clamping (0...15).
        for (raw, expected) in [(-1, 0), (0, 0), (5, 5), (10, 10), (15, 15), (99, 15)] {
            var cfg = StatusBarConfig()
            cfg.carrierOn = true
            cfg.carrier = "Facet"
            cfg.cellularType = raw
            let d = StatusBarArchive.data(from: cfg)!
            let p = try PropertyListSerialization.propertyList(from: d, format: nil) as! [String: Any]
            let objs = (p["$objects"] as! [Any]).compactMap { $0 as? [String: Any] }
            precondition(objs.contains { $0["type"] as? Int == expected && $0["displayValue"] != nil })
        }

        // Verify Bluetooth entry encodes exact STStatusBarDataBluetoothEntry subclass.
        var bt = StatusBarConfig()
        bt.hideBluetooth = true
        let btData = StatusBarArchive.data(from: bt)!
        let btPlist = try PropertyListSerialization.propertyList(from: btData, format: nil) as! [String: Any]
        let btObjs = (btPlist["$objects"] as! [Any]).compactMap { $0 as? [String: Any] }
        precondition(btObjs.contains { $0["$classname"] as? String == "STStatusBarDataBluetoothEntry" })
        precondition(btObjs.contains { $0["bluetoothEntry"] != nil })
        precondition(btObjs.contains { $0["state"] as? Int == 0 && $0["batteryEntry"] != nil && $0["enabled"] as? Bool == false })
    }

    private static func checkCellularBadges() throws {
        // Primary & secondary custom labels + 64-char truncation round-trip.
        let longBadge = String(repeating: "B", count: 70)
        var dual = StatusBarConfig()
        dual.carrierOn = true
        dual.carrier = "遠傳電信"
        dual.carrierBadgeOn = true
        dual.carrierBadge = "T"
        dual.secondaryCarrierOn = true
        dual.secondaryCarrier = "中国联通"
        dual.secondaryCarrierBadgeOn = true
        dual.secondaryCarrierBadge = longBadge
        let dualData = StatusBarArchive.data(from: dual)!
        let dualNames = StatusBarArchive.carrierNames(from: dualData)!
        let dualBadges = StatusBarArchive.cellularBadges(from: dualData)!
        precondition(dualNames.primary == "遠傳電信")
        precondition(dualNames.secondary == "中国联通")
        precondition(dualBadges.primary == "T")
        precondition(dualBadges.secondary == String(longBadge.prefix(64)))

        // Non-ASCII SIM badge round-trip.
        var cjk = StatusBarConfig()
        cjk.carrierBadgeOn = true
        cjk.carrierBadge = "主"
        let cjkData = StatusBarArchive.data(from: cjk)!
        precondition(cjk.hasAnyArchiveOverride)
        precondition(StatusBarArchive.cellularBadges(from: cjkData)?.primary == "主")
        precondition(StatusBarArchive.carrierNames(from: cjkData)?.primary == nil)

        // Empty badge with badge toggle enabled hides the label and still counts as an archive override.
        var hideBadge = StatusBarConfig()
        hideBadge.carrierBadgeOn = true
        hideBadge.carrierBadge = ""
        precondition(hideBadge.hasAnyArchiveOverride)
        let hideData = StatusBarArchive.data(from: hideBadge)!
        let hidePlist = try PropertyListSerialization.propertyList(from: hideData, format: nil) as! [String: Any]
        let hideObjs = (hidePlist["$objects"] as! [Any]).compactMap { $0 as? [String: Any] }
        precondition(hideObjs.contains { $0["cellularEntry"] != nil })
        precondition(!hideObjs.contains { $0["secondaryCellularEntry"] != nil })
        precondition(StatusBarArchive.cellularBadges(from: hideData)?.primary == nil)

        // Backwards compatibility: carrierOn without carrierBadgeOn leaves badgeString nil.
        var carrierOnly = StatusBarConfig()
        carrierOnly.carrierOn = true
        carrierOnly.carrier = "Primary"
        let carrierOnlyData = StatusBarArchive.data(from: carrierOnly)!
        let carrierOnlyPlist = try PropertyListSerialization.propertyList(from: carrierOnlyData, format: nil) as! [String: Any]
        let carrierOnlyObjs = (carrierOnlyPlist["$objects"] as! [Any]).compactMap { $0 as? [String: Any] }
        precondition(!carrierOnlyObjs.contains { $0["secondaryCellularEntry"] != nil })
        precondition(StatusBarArchive.cellularBadges(from: carrierOnlyData)?.primary == nil)

        // Codable round-trip and legacy `{}` JSON decoding.
        let encoded = try JSONEncoder().encode(dual)
        let decoded = try JSONDecoder().decode(StatusBarConfig.self, from: encoded)
        precondition(decoded == dual)
        let legacyDecoded = try JSONDecoder().decode(StatusBarConfig.self, from: Data("{}".utf8))
        precondition(legacyDecoded == StatusBarConfig())

        // Badge overrides must prevent removesLastOverride from deleting the archive.
        var prevHidden = StatusBarConfig()
        prevHidden.hideVPN = true
        precondition(!hideBadge.removesLastOverride(from: prevHidden))
        var secBadge = StatusBarConfig()
        secBadge.secondaryCarrierBadgeOn = true
        secBadge.secondaryCarrierBadge = "H"
        precondition(!secBadge.removesLastOverride(from: prevHidden))
    }

    private static func checkWriteSafetyValidation() throws {
        // 1. Valid full 14-entry archive must pass validateForSystem.
        var full = StatusBarConfig()
        full.carrierOn = true; full.carrier = "中国电信"
        full.carrierBadgeOn = true; full.carrierBadge = "主卡"
        full.gsmOn = true; full.gsmBars = 4; full.cellularType = 9
        full.secondaryCarrierOn = true; full.secondaryCarrier = "中国移动"
        full.secondaryCarrierBadgeOn = true; full.secondaryCarrierBadge = "副"
        full.secondaryGsmOn = true; full.secondaryGsmBars = 3
        full.timeOn = true; full.time = "09:41"
        full.batteryOn = true; full.battery = 100
        full.wifiOn = true; full.wifiBars = 3
        full.breadcrumbOn = true; full.breadcrumb = "Facet"
        full.hideVPN = true
        full.hideLocation = true
        full.hideRotationLock = true
        full.hideAlarm = true
        full.hideRingerSilence = true
        full.hideQuietMode = true
        full.hideBluetooth = true
        let validData = StatusBarArchive.data(from: full)!
        precondition(StatusBarArchive.validateForSystem(validData) == nil,
                     "Full valid archive must pass validateForSystem")

        // 2. XML plist (non-binary) or truncated bytes must be blocked.
        let parsed = try PropertyListSerialization.propertyList(from: validData, format: nil)
        let xmlData = try PropertyListSerialization.data(fromPropertyList: parsed, format: .xml, options: 0)
        precondition(StatusBarArchive.validateForSystem(xmlData) != nil,
                     "XML plist archive must be blocked")
        precondition(StatusBarArchive.validateForSystem(Data(validData.prefix(40))) != nil,
                     "Truncated archive must be blocked")
        precondition(StatusBarArchive.validateForSystem(Data()) != nil,
                     "Empty archive must be blocked")

        // 3. Simulated v0.1.4 bootloop bug: encoding locationEntry / quietModeEntry /
        //    ringerSilenceEntry / bluetoothEntry as base STStatusBarDataEntry MUST be blocked!
        for badKey in ["locationEntry", "quietModeEntry", "ringerSilenceEntry", "bluetoothEntry"] {
            let badArchive = BPValue.dict([
                ("$archiver", .string("NSKeyedArchiver")),
                ("$version", .int(100000)),
                ("$top", .dict([("root", .uid(1))])),
                ("$objects", .array([
                    .string("$null"),
                    .dict([
                        ("statusBarData", .uid(2)),
                        ("suppressedBackgroundActivityIdentifiers", .uid(5)),
                        ("$class", .uid(6)),
                    ]),
                    .dict([
                        (badKey, .uid(3)),
                        ("$class", .uid(4)),
                    ]),
                    .dict([
                        ("enabled", .bool(false)),
                        ("$class", .uid(7)), // WRONG: base STStatusBarDataEntry!
                    ]),
                    .dict([
                        ("$classname", .string("STStatusBarData")),
                        ("$classes", .array([.string("STStatusBarData"), .string("NSObject")])),
                    ]),
                    .dict([
                        ("NS.objects", .array([])),
                        ("$class", .uid(8)),
                    ]),
                    .dict([
                        ("$classname", .string("_SBSystemStatusStatusBarOverridesArchiveRecord")),
                        ("$classes", .array([.string("_SBSystemStatusStatusBarOverridesArchiveRecord"), .string("NSObject")])),
                    ]),
                    .dict([
                        ("$classname", .string("STStatusBarDataEntry")),
                        ("$classes", .array([.string("STStatusBarDataEntry"), .string("NSObject")])),
                    ]),
                    .dict([
                        ("$classname", .string("NSSet")),
                        ("$classes", .array([.string("NSSet"), .string("NSObject")])),
                    ]),
                ])),
            ])
            let badData = BinaryPlist.encode(badArchive)
            let reason = StatusBarArchive.validateForSystem(badData)
            precondition(reason != nil,
                         "v0.1.4 wrong-subclass archive for \(badKey) MUST be blocked before writing!")
        }

        // 4. Unknown STStatusBarData key must be blocked.
        let unknownKeyArchive = BPValue.dict([
            ("$archiver", .string("NSKeyedArchiver")),
            ("$version", .int(100000)),
            ("$top", .dict([("root", .uid(1))])),
            ("$objects", .array([
                .string("$null"),
                .dict([("statusBarData", .uid(2)), ("$class", .uid(5))]),
                .dict([("vpnEntry", .uid(3)), ("nonExistentBogusEntry", .uid(3)), ("$class", .uid(4))]),
                .dict([("enabled", .bool(false)), ("$class", .uid(6))]),
                .dict([("$classname", .string("STStatusBarData")),
                       ("$classes", .array([.string("STStatusBarData"), .string("NSObject")]))]),
                .dict([("$classname", .string("_SBSystemStatusStatusBarOverridesArchiveRecord")),
                       ("$classes", .array([.string("_SBSystemStatusStatusBarOverridesArchiveRecord"), .string("NSObject")]))]),
                .dict([("$classname", .string("STStatusBarDataEntry")),
                       ("$classes", .array([.string("STStatusBarDataEntry"), .string("NSObject")]))]),
            ])),
        ])
        precondition(StatusBarArchive.validateForSystem(BinaryPlist.encode(unknownKeyArchive)) != nil,
                     "Unknown STStatusBarData key must be blocked")
    }

    private static func check(_ data: Data, primary: String?, secondary: String?) {
        guard let actual = StatusBarArchive.carrierNames(from: data) else {
            fatalError("Could not decode a valid status bar archive")
        }
        precondition(actual.primary == primary.map { String($0.prefix(64)) })
        precondition(actual.secondary == secondary.map { String($0.prefix(64)) })
        if data.starts(with: Data("bplist00".utf8)) {
            precondition(StatusBarArchive.validateForSystem(data) == nil)
        }
    }
}
