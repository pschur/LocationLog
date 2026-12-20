//
//  LocationLogApp.swift
//  LocationLog
//

import SwiftUI
import SwiftData

@main
struct LocationLogApp: App {

    let sharedModelContainer: ModelContainer
    let logger: LocationLogger

    init() {
        let schema = Schema([LocationEntry.self])
        // Use the private CloudKit database so entries sync across the user's own devices.
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            cloudKitDatabase: .private("iCloud.io.pschur.LocationLog")
        )
        do {
            sharedModelContainer = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
        // Eagerly create the logger so CLVisit monitoring starts immediately —
        // this covers both regular launches and silent background relaunches.
        logger = LocationLogger(container: sharedModelContainer)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(logger)
        }
        .modelContainer(sharedModelContainer)
    }
}
