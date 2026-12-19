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
                isOngoing: true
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
                    isOngoing: false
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
            isOngoing: true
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
