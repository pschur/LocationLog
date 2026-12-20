//
//  LocationEntry.swift
//  LocationLog
//

import Foundation
import SwiftData
import CoreLocation

/// A single logged stay at a location.
/// All stored properties are optional or have default values for CloudKit compatibility.
@Model
final class LocationEntry {
    var id: UUID = UUID()
    var arrivalDate: Date?
    var departureDate: Date?
    var latitude: Double = 0.0
    var longitude: Double = 0.0
    var horizontalAccuracy: Double = 0.0
    /// Human-readable address filled in asynchronously via reverse geocoding.
    var address: String?
    /// True while the visit has not ended yet (departure not yet recorded).
    var isOngoing: Bool = true
    /// Optional free-text note added by the user.
    var note: String?
    /// Identifier of the device that recorded this entry (nil for entries from before 1.1).
    var deviceID: String?
    /// Name of that device at the time of recording.
    var deviceName: String?

    init(
        arrivalDate: Date? = nil,
        departureDate: Date? = nil,
        latitude: Double = 0.0,
        longitude: Double = 0.0,
        horizontalAccuracy: Double = 0.0,
        address: String? = nil,
        isOngoing: Bool = true,
        note: String? = nil,
        deviceID: String? = nil,
        deviceName: String? = nil
    ) {
        self.id = UUID()
        self.arrivalDate = arrivalDate
        self.departureDate = departureDate
        self.latitude = latitude
        self.longitude = longitude
        self.horizontalAccuracy = horizontalAccuracy
        self.address = address
        self.isOngoing = isOngoing
        self.note = note
        self.deviceID = deviceID
        self.deviceName = deviceName
    }

    // MARK: – Derived helpers (computed, not persisted)

    var duration: TimeInterval? {
        guard let arrival = arrivalDate, let departure = departureDate else { return nil }
        return departure.timeIntervalSince(arrival)
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Best available display title: resolved address or coordinate fallback.
    var displayTitle: String {
        if let address, !address.isEmpty { return address }
        return String(format: "%.5f°, %.5f°", latitude, longitude)
    }

    /// Human-friendly duration string, e.g. "2 Std. 15 Min.".
    var formattedDuration: String? {
        guard let d = duration else { return nil }
        let fmt = DateComponentsFormatter()
        fmt.allowedUnits = [.hour, .minute]
        fmt.unitsStyle = .abbreviated
        fmt.zeroFormattingBehavior = .dropLeading
        return fmt.string(from: d)
    }
}
