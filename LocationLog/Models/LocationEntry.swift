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

    /// Higher is better; used to decide which of several duplicates is kept.
    fileprivate var completenessScore: Int {
        (isOngoing ? 0 : 4) + (address?.isEmpty == false ? 2 : 0) + (note?.isEmpty == false ? 1 : 0)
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

// MARK: - Duplicate cleanup

extension LocationEntry {
    /// Removes accidental duplicates and returns how many entries were deleted.
    ///
    /// Two entries count as duplicates when they come from the same device, arrived
    /// within a minute of each other and lie less than 200 m apart. Entries of
    /// different devices are never merged, since each device records its own visits.
    /// The most complete entry is kept and takes over any data the others had
    /// (departure, address, note).
    @discardableResult
    static func removeDuplicates(in context: ModelContext) -> Int {
        let sort = [SortDescriptor(\LocationEntry.arrivalDate)]
        guard let all = try? context.fetch(FetchDescriptor<LocationEntry>(sortBy: sort)) else { return 0 }

        // Entries of one device, kept in arrival order so near-equal arrivals are adjacent.
        var groups: [String: [LocationEntry]] = [:]
        for entry in all { groups[entry.deviceID ?? "", default: []].append(entry) }

        var removed = 0
        for entries in groups.values {
            var clusters: [[LocationEntry]] = []
            for entry in entries {
                if let index = clusters.firstIndex(where: { $0.contains { $0.isDuplicate(of: entry) } }) {
                    clusters[index].append(entry)
                } else {
                    clusters.append([entry])
                }
            }

            for cluster in clusters where cluster.count > 1 {
                let ranked = cluster.sorted { $0.completenessScore > $1.completenessScore }
                let keeper = ranked[0]
                for duplicate in ranked.dropFirst() {
                    if keeper.departureDate == nil, let departure = duplicate.departureDate {
                        keeper.departureDate = departure
                        keeper.isOngoing = false
                    }
                    if keeper.address?.isEmpty != false { keeper.address = duplicate.address }
                    if keeper.note?.isEmpty != false { keeper.note = duplicate.note }
                    context.delete(duplicate)
                    removed += 1
                }
            }
        }
        if removed > 0 { try? context.save() }
        return removed
    }

    private func isDuplicate(of other: LocationEntry) -> Bool {
        guard id != other.id else { return false }
        guard let a = arrivalDate, let b = other.arrivalDate, abs(a.timeIntervalSince(b)) < 60 else { return false }
        let here = CLLocation(latitude: latitude, longitude: longitude)
        let there = CLLocation(latitude: other.latitude, longitude: other.longitude)
        return here.distance(from: there) < 200
    }
}
