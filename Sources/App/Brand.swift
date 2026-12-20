// SPDX-License-Identifier: GPL-3.0-only
//
//  Brand.swift
//  App name and the L() localization helper.
//

import Foundation

/// NSLocalizedString wrapper. Keys are the English source strings; the
/// zh-Hans translation lives in zh-Hans.lproj/Localizable.strings. A missing
/// key falls back to the English source.
func L(_ key: String) -> String { NSLocalizedString(key, comment: "") }

enum Brand {
    static let name = "Facet"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    /// Upstream compatibility string, kept in one place.
    static let osRange = "iOS 26.0 – 27.3"
}
