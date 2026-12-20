//
//  DeviceIdentity.swift
//  LocationLog
//

import Foundation
import UIKit

/// Identifies the device an entry was recorded on, so entries synced via iCloud
/// can be told apart when the same Apple ID is used on several devices.
enum DeviceIdentity {
    private static let idKey = "deviceIdentifier"
    /// Optional user-chosen device name (set in the info screen).
    static let nameKey = "deviceName"

    /// Stable random identifier, generated once per installation.
    static var id: String {
        if let stored = UserDefaults.standard.string(forKey: idKey) { return stored }
        let new = UUID().uuidString
        UserDefaults.standard.set(new, forKey: idKey)
        return new
    }

    /// Custom name if set, otherwise the system device name (e.g. "iPhone").
    static var name: String {
        let custom = UserDefaults.standard.string(forKey: nameKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return custom.isEmpty ? UIDevice.current.name : custom
    }
}
