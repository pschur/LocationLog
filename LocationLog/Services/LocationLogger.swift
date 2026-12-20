//
//  LocationLogger.swift
//  LocationLog
//

import Foundation
import CoreLocation
import MapKit
import SwiftData
import Observation

/// Observable service that manages Core Location visit monitoring, persists log entries,
/// and fills in reverse-geocoded addresses.
///
/// Create one instance in `LocationLogApp.init()` so it is alive for both foreground
/// launches and silent background relaunches triggered by a CLVisit event.
@Observable
final class LocationLogger: NSObject, CLLocationManagerDelegate {

    // MARK: – Public observable state

    private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined

    // MARK: – Private

    private let locationManager: CLLocationManager
    private let modelContainer: ModelContainer

    // MARK: – Init

    /// Designated initializer.  Must be called on the main thread because
    /// `CLLocationManager` is a main-thread-only object.
    init(container: ModelContainer) {
        self.modelContainer = container
        self.locationManager = CLLocationManager()
        super.init()

        locationManager.delegate = self
        locationManager.allowsBackgroundLocationUpdates = true
        locationManager.pausesLocationUpdatesAutomatically = false

        // Snapshot current status before the authorization dialog may appear.
        authorizationStatus = locationManager.authorizationStatus

        // Request "Always" access (no-op if already granted) and start visit monitoring.
        // Apple docs: after a background relaunch caused by a visit event, recreating the
        // manager and assigning the delegate is sufficient – calling startMonitoringVisits()
        // again is harmless but not strictly required.
        locationManager.requestAlwaysAuthorization()
        locationManager.startMonitoringVisits()
    }

    // MARK: – CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor [weak self] in
            self?.authorizationStatus = status
            // Restart monitoring after the user upgrades to "Always"
            if status == .authorizedAlways || status == .authorizedWhenInUse {
                manager.startMonitoringVisits()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
        Task { @MainActor [weak self] in
            await self?.handleVisit(visit)
        }
    }

    // MARK: – Visit processing

    /// Processes a CLVisit event: creates a new entry on arrival or closes the
    /// matching open entry on departure.
    private func handleVisit(_ visit: CLVisit) async {
        // Each call gets its own context so concurrent tasks don't share state.
        let context = ModelContext(modelContainer)
        let isArrival = visit.departureDate == Date.distantFuture

        if isArrival {
            // Arrival: create an open entry.
            let entry = LocationEntry(
                arrivalDate: visit.arrivalDate,
                latitude: visit.coordinate.latitude,
                longitude: visit.coordinate.longitude,
                horizontalAccuracy: visit.horizontalAccuracy,
                isOngoing: true,
                deviceID: DeviceIdentity.id,
                deviceName: DeviceIdentity.name
            )
            context.insert(entry)
            try? context.save()
            await geocode(entry: entry, context: context)

        } else {
            // Departure: find and close the matching open entry.
            let descriptor = FetchDescriptor<LocationEntry>(
                predicate: #Predicate<LocationEntry> { $0.isOngoing == true },
                sortBy: [SortDescriptor(\.arrivalDate, order: .reverse)]
            )
            let openEntries = (try? context.fetch(descriptor)) ?? []

            let visitLocation = CLLocation(
                latitude: visit.coordinate.latitude,
                longitude: visit.coordinate.longitude
            )

            // Match by coordinate proximity (< 200 m) + most-recent arrival.
            let matched = openEntries.first { entry in
                let entryLoc = CLLocation(latitude: entry.latitude, longitude: entry.longitude)
                return entryLoc.distance(from: visitLocation) < 200
            }

            if let entry = matched {
                entry.departureDate = visit.departureDate
                entry.isOngoing = false
                try? context.save()
            } else {
                // App was terminated during the visit — create a complete entry now.
                let entry = LocationEntry(
                    arrivalDate: visit.arrivalDate,
                    departureDate: visit.departureDate,
                    latitude: visit.coordinate.latitude,
                    longitude: visit.coordinate.longitude,
                    horizontalAccuracy: visit.horizontalAccuracy,
                    isOngoing: false,
                    deviceID: DeviceIdentity.id,
                    deviceName: DeviceIdentity.name
                )
                context.insert(entry)
                try? context.save()
                await geocode(entry: entry, context: context)
            }
        }
    }

    // MARK: – Reverse geocoding

    /// Resolves a human-readable address for the entry using MapKit's modern
    /// reverse-geocoding API and saves the result.
    func geocode(entry: LocationEntry, context: ModelContext) async {
        let location = CLLocation(latitude: entry.latitude, longitude: entry.longitude)
        guard let request = MKReverseGeocodingRequest(location: location) else { return }

        do {
            let items: [MKMapItem] = try await withCheckedThrowingContinuation { cont in
                request.getMapItems { items, error in
                    if let error {
                        cont.resume(throwing: error)
                    } else {
                        cont.resume(returning: items ?? [])
                    }
                }
            }
            if let item = items.first {
                // Prefer the rich formatted representation; fall back to short address or name.
                let resolved =
                    item.addressRepresentations?.fullAddress(includingRegion: true, singleLine: true)
                    ?? item.address?.shortAddress
                    ?? item.name
                entry.address = resolved
                try? context.save()
            }
        } catch {
            // Geocoding failed — entry stays without address, no retry needed.
        }
    }
}

// MARK: - Debug simulation helpers (excluded from release builds)

#if DEBUG
extension LocationLogger {
    /// Creates a fake arrival entry using the device's current GPS location.
    /// Falls back to Marienplatz, Munich if no location is available yet.
    func simulateArrival() {
        let coordinate = locationManager.location?.coordinate
        let latitude   = coordinate?.latitude  ?? 48.137154
        let longitude  = coordinate?.longitude ?? 11.576124
        let accuracy   = locationManager.location?.horizontalAccuracy ?? 65

        let context = ModelContext(modelContainer)
        let entry = LocationEntry(
            arrivalDate: Date(),
            latitude: latitude,
            longitude: longitude,
            horizontalAccuracy: accuracy,
            isOngoing: true,
            deviceID: DeviceIdentity.id,
            deviceName: DeviceIdentity.name
        )
        context.insert(entry)
        try? context.save()
        // Geocode the real coordinates so the address is filled in automatically.
        Task { await self.geocode(entry: entry, context: context) }
    }

    /// Closes the most recent open entry, simulating a departure event.
    func simulateDeparture() {
        let context = ModelContext(modelContainer)
        var descriptor = FetchDescriptor<LocationEntry>(
            predicate: #Predicate<LocationEntry> { $0.isOngoing == true },
            sortBy: [SortDescriptor(\.arrivalDate, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let entry = try? context.fetch(descriptor).first else { return }
        entry.departureDate = Date()
        entry.isOngoing = false
        try? context.save()
    }

    /// Inserts a set of realistic sample entries spread over the last days (Munich).
    /// Existing entries are kept; the newest sample entry is left ongoing.
    func importSampleData() {
        typealias Sample = (daysAgo: Int, startHour: Int, startMinute: Int, minutes: Int,
                            lat: Double, lon: Double, address: String)
        let samples: [Sample] = [
            (0, 8,  5,  25, 48.1374, 11.5755, "Marienplatz, 80331 München"),
            (0, 9,  0, 240, 48.1503, 11.5806, "Ludwig-Maximilians-Universität, Geschwister-Scholl-Platz 1, 80539 München"),
            (0, 13, 30, 55, 48.1351, 11.5820, "Viktualienmarkt, 80331 München"),
            (1, 7, 50,  20, 48.1403, 11.5601, "Hauptbahnhof, Bayerstraße 10A, 80335 München"),
            (1, 8, 30, 540, 48.1775, 11.5910, "Leopoldstraße 50, 80802 München"),
            (1, 18, 15, 90, 48.1549, 11.5418, "Olympiapark, Spiridon-Louis-Ring, 80809 München"),
            (2, 10, 0, 120, 48.1642, 11.6034, "Englischer Garten, 80538 München"),
            (2, 12, 30, 75, 48.1323, 11.5459, "Theresienwiese, 80339 München"),
            (2, 19, 0, 150, 48.1298, 11.5755, "Gärtnerplatz, 80469 München"),
            (3, 9, 15, 300, 48.1775, 11.5910, "Leopoldstraße 50, 80802 München"),
            (3, 15, 0,  45, 48.1486, 11.5679, "Pinakothek der Moderne, Barer Str. 40, 80333 München"),
            (4, 11, 0, 180, 48.1117, 11.5497, "Westpark, 81373 München"),
            (4, 17, 40, 60, 48.1374, 11.5755, "Marienplatz, 80331 München"),
        ]
        let calendar = Calendar.current
        let now = Date()
        let context = ModelContext(modelContainer)
        for (index, sample) in samples.enumerated() {
            // Every third sample entry comes from a fake second device, to preview the device picker.
            let fromOtherDevice = index % 3 == 2
            guard
                let day = calendar.date(byAdding: .day, value: -sample.daysAgo, to: now),
                let arrival = calendar.date(bySettingHour: sample.startHour,
                                            minute: sample.startMinute, second: 0, of: day)
            else { continue }
            if arrival > now { continue }
            let departure = arrival.addingTimeInterval(TimeInterval(sample.minutes * 60))
            let ongoing = departure > now
            context.insert(LocationEntry(
                arrivalDate: arrival,
                departureDate: ongoing ? nil : departure,
                latitude: sample.lat,
                longitude: sample.lon,
                horizontalAccuracy: 20,
                address: sample.address,
                isOngoing: ongoing,
                deviceID: fromOtherDevice ? "sample-ipad" : DeviceIdentity.id,
                deviceName: fromOtherDevice ? "iPad (Beispiel)" : DeviceIdentity.name
            ))
        }
        try? context.save()
    }

    /// Deletes every LocationEntry from the store — useful for resetting test data.
    func clearAllEntries() {
        let context = ModelContext(modelContainer)
        let descriptor = FetchDescriptor<LocationEntry>()
        guard let all = try? context.fetch(descriptor) else { return }
        all.forEach { context.delete($0) }
        try? context.save()
    }
}
#endif
