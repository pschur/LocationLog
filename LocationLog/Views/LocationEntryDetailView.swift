//
//  LocationEntryDetailView.swift
//  LocationLog
//

import SwiftUI
import SwiftData
import MapKit
import CoreLocation

/// Which app is used when an entry's location is opened outside of the in-app map preview.
enum MapsApp: String, CaseIterable, Identifiable {
    case apple
    case google

    static let storageKey = "mapsApp"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apple: "Apple Karten"
        case .google: "Google Maps"
        }
    }
}

/// Detail page for a single entry: map, "open in Apple Maps" and a free-text note.
struct LocationEntryDetailView: View {
    @Bindable var entry: LocationEntry
    @AppStorage("allowTimeEditing") private var allowTimeEditing = false
    @AppStorage(MapsApp.storageKey) private var mapsApp: MapsApp = .apple
    @Environment(\.openURL) private var openURL
    @State private var cameraPosition: MapCameraPosition

    init(entry: LocationEntry) {
        self.entry = entry
        _cameraPosition = State(initialValue: .region(Self.region(for: entry)))
    }

    var body: some View {
        List {
            Section {
                Map(position: $cameraPosition) {
                    if entry.horizontalAccuracy > 0 {
                        MapCircle(center: entry.coordinate, radius: entry.horizontalAccuracy)
                            .foregroundStyle(.blue.opacity(0.15))
                            .stroke(.blue.opacity(0.4), lineWidth: 1)
                    }
                    Marker(entry.displayTitle, coordinate: entry.coordinate)
                }
                .frame(height: 260)
                .listRowInsets(EdgeInsets())
                // The view is reused when another entry is selected (iPad split view):
                // move the camera instead of rebuilding the map.
                .onChange(of: entry.id) {
                    withAnimation { cameraPosition = .region(Self.region(for: entry)) }
                }
            }

            Section {
                Button {
                    openInMaps()
                } label: {
                    Label("In \(mapsApp.title) öffnen", systemImage: "map")
                }
            }

            Section("Aufenthalt") {
                Text(entry.displayTitle)
                    .font(.subheadline).fontWeight(.medium)
                if allowTimeEditing {
                    editableTimes
                } else {
                    if let arrival = entry.arrivalDate {
                        LabeledContent("Ankunft", value: arrival.formatted(date: .abbreviated, time: .shortened))
                    }
                    if let departure = entry.departureDate {
                        LabeledContent("Abfahrt", value: departure.formatted(date: .abbreviated, time: .shortened))
                    } else if entry.isOngoing {
                        LabeledContent("Abfahrt", value: "Laufend")
                    }
                }
                if let duration = entry.formattedDuration {
                    LabeledContent("Dauer", value: duration)
                }
                if let deviceName = entry.deviceName {
                    LabeledContent("Gerät", value: deviceName)
                }
            }

            Section("Bemerkung") {
                TextField("Beschreibung oder Bemerkung", text: noteBinding, axis: .vertical)
                    .lineLimit(3...10)
            }
        }
        .navigationTitle("Eintrag")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Time editing

    @ViewBuilder
    private var editableTimes: some View {
        DatePicker(
            "Ankunft",
            selection: arrivalBinding,
            in: Date.distantPast...min(entry.departureDate ?? Date(), Date())
        )

        if entry.departureDate != nil {
            DatePicker(
                "Abfahrt",
                selection: departureBinding,
                in: (entry.arrivalDate ?? Date.distantPast)...max(Date(), entry.departureDate ?? Date())
            )
            Button("Abfahrt entfernen", role: .destructive) {
                entry.departureDate = nil
                entry.isOngoing = true
            }
        } else {
            Button("Abfahrt nachtragen") {
                entry.departureDate = max(Date(), entry.arrivalDate ?? Date())
                entry.isOngoing = false
            }
        }
    }

    private var arrivalBinding: Binding<Date> {
        Binding(
            get: { entry.arrivalDate ?? Date() },
            set: { entry.arrivalDate = $0 }
        )
    }

    private var departureBinding: Binding<Date> {
        Binding(
            get: { entry.departureDate ?? Date() },
            set: {
                entry.departureDate = $0
                entry.isOngoing = false
            }
        )
    }

    private static func region(for entry: LocationEntry) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: entry.coordinate,
            latitudinalMeters: 600,
            longitudinalMeters: 600
        )
    }

    /// Empty text is stored as `nil` so entries without a note stay clean.
    private var noteBinding: Binding<String> {
        Binding(
            get: { entry.note ?? "" },
            set: { entry.note = $0.isEmpty ? nil : $0 }
        )
    }

    private func openInMaps() {
        switch mapsApp {
        case .apple: openInAppleMaps()
        case .google: openInGoogleMaps()
        }
    }

    /// Universal link: opens the Google Maps app if installed, otherwise the browser.
    /// Searches by address when known (so the place name is found), else by coordinates.
    private func openInGoogleMaps() {
        let query: String
        if let address = entry.address, !address.isEmpty {
            query = address
        } else {
            query = "\(entry.latitude),\(entry.longitude)"
        }
        var components = URLComponents(string: "https://www.google.com/maps/search/")
        components?.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "query", value: query)
        ]
        if let url = components?.url { openURL(url) }
    }

    private func openInAppleMaps() {
        let location = CLLocation(latitude: entry.latitude, longitude: entry.longitude)
        let item = MKMapItem(location: location, address: nil)
        item.name = entry.address ?? "Location Log"
        item.openInMaps()
    }
}

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: LocationEntry.self, configurations: config)
    let entry = LocationEntry(
        arrivalDate: Date().addingTimeInterval(-7200),
        departureDate: Date().addingTimeInterval(-3600),
        latitude: 48.137154, longitude: 11.576124,
        horizontalAccuracy: 40,
        address: "Marienplatz, 80331 München",
        isOngoing: false
    )
    container.mainContext.insert(entry)
    return NavigationStack { LocationEntryDetailView(entry: entry) }
        .modelContainer(container)
}
