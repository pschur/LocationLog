//
//  LocationLogTests.swift
//  LocationLogTests
//

import Testing
import Foundation
import CoreLocation
@testable import LocationLog

@MainActor
struct LocationEntryTests {

    @Test func durationIsNilWithoutDeparture() {
        let entry = LocationEntry(arrivalDate: Date())
        #expect(entry.duration == nil)
        #expect(entry.formattedDuration == nil)
    }

    @Test func durationIsDifferenceBetweenDepartureAndArrival() {
        let arrival = Date()
        let entry = LocationEntry(
            arrivalDate: arrival,
            departureDate: arrival.addingTimeInterval(3600),
            isOngoing: false
        )
        #expect(entry.duration == 3600)
        #expect(entry.formattedDuration != nil)
    }

    @Test func displayTitlePrefersAddress() {
        let entry = LocationEntry(latitude: 48.1, longitude: 11.5, address: "Marienplatz, München")
        #expect(entry.displayTitle == "Marienplatz, München")
    }

    @Test(arguments: [nil, ""])
    func displayTitleFallsBackToCoordinates(address: String?) {
        let entry = LocationEntry(latitude: 48.1, longitude: 11.5, address: address)
        #expect(entry.displayTitle.contains("°"))
        #expect(!entry.displayTitle.isEmpty)
    }

    @Test func coordinateMatchesLatitudeAndLongitude() {
        let entry = LocationEntry(latitude: 48.137154, longitude: 11.576124)
        #expect(entry.coordinate.latitude == 48.137154)
        #expect(entry.coordinate.longitude == 11.576124)
    }

    @Test func newEntryDefaults() {
        let entry = LocationEntry()
        #expect(entry.isOngoing)
        #expect(entry.note == nil)
        #expect(entry.address == nil)
    }
}
