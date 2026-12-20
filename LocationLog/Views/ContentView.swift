//
//  ContentView.swift
//  LocationLog
//

import SwiftUI
import SwiftData
import CoreLocation
import UIKit

struct ContentView: View {
    @Environment(LocationLogger.self) private var logger
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LocationEntry.arrivalDate, order: .reverse) private var entries: [LocationEntry]

    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var showingAbout = false
    @State private var selectedEntryID: UUID?
    /// Which column is shown in the compact (iPhone) layout.
    @State private var preferredColumn: NavigationSplitViewColumn = .sidebar
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Selected device filter; nil shows entries from all devices.
    @State private var selectedDeviceID: String?

    private static let unassignedDeviceID = "unassigned"

    /// Devices that have recorded entries (entries without device info are grouped separately).
    private var devices: [(id: String, name: String)] {
        let grouped = Dictionary(grouping: entries) { $0.deviceID ?? Self.unassignedDeviceID }
        return grouped.map { id, items in
            let newest = items.max { ($0.arrivalDate ?? .distantPast) < ($1.arrivalDate ?? .distantPast) }
            var name = id == Self.unassignedDeviceID ? "Ohne Gerät" : (newest?.deviceName ?? "Unbekanntes Gerät")
            if id == DeviceIdentity.id { name += " (dieses Gerät)" }
            return (id: id, name: name)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// The active filter, ignoring a device that no longer has entries.
    private var activeDeviceID: String? {
        guard let selectedDeviceID, devices.contains(where: { $0.id == selectedDeviceID }) else { return nil }
        return selectedDeviceID
    }

    private var filteredEntries: [LocationEntry] {
        guard let activeDeviceID else { return entries }
        return entries.filter { ($0.deviceID ?? Self.unassignedDeviceID) == activeDeviceID }
    }

    /// Entries with a known arrival date, grouped by calendar day (newest first).
    private var entriesByDay: [(day: Date, entries: [LocationEntry])] {
        let calendar = Calendar.current
        let validEntries = filteredEntries.filter { $0.arrivalDate != nil }
        let grouped = Dictionary(grouping: validEntries) { entry in
            calendar.startOfDay(for: entry.arrivalDate!)
        }
        return grouped
            .map { (day: $0.key, entries: $0.value) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $preferredColumn) {
            List {
                authorizationBanner

                if devices.count > 1 {
                    Section {
                        Picker("Gerät", selection: $selectedDeviceID) {
                            Text("Alle Geräte").tag(String?.none)
                            ForEach(devices, id: \.id) { device in
                                Text(device.name).tag(String?.some(device.id))
                            }
                        }
                    }
                }

                if entries.isEmpty {
                    ContentUnavailableView(
                        "Keine Eintraege",
                        systemImage: "mappin.slash",
                        description: Text("Aufenthalte werden automatisch erkannt und hier aufgelistet.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(entriesByDay, id: \.day) { group in
                        Section {
                            ForEach(group.entries) { entry in
                                // Selection is drawn by us (not by List) so the row background and
                                // its contents change together in one step, without a color flicker.
                                let isSelected = horizontalSizeClass == .regular && entry.id == selectedEntryID
                                LocationEntryRow(entry: entry, isSelected: isSelected)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        selectedEntryID = entry.id
                                        preferredColumn = .detail
                                    }
                                    .accessibilityAddTraits(.isButton)
                                    .listRowBackground(
                                        isSelected ? Color.accentColor : Color(uiColor: .secondarySystemGroupedBackground)
                                    )
                            }
                            .onDelete { offsets in
                                deleteEntries(offsets, from: group.entries)
                            }
                        } header: {
                            Text(group.day, style: .date)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Standortprotokoll")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                // In the split layout (regular width) the info button lives in the detail column.
                if horizontalSizeClass != .regular {
                    ToolbarItem(placement: .topBarTrailing) { aboutButton }
                }
                #if DEBUG
                ToolbarItem(placement: .topBarLeading) {
                    debugMenu
                }
                #endif
            }
            .sheet(isPresented: $showingAbout) {
                AboutView()
            }
            .fullScreenCover(isPresented: Binding(
                get: { !hasCompletedOnboarding },
                set: { _ in }
            )) {
                OnboardingView {
                    hasCompletedOnboarding = true
                }
            }
        } detail: {
            Group {
                if let entry = entries.first(where: { $0.id == selectedEntryID }) {
                    LocationEntryDetailView(entry: entry)
                } else {
                    ContentUnavailableView(
                        "Kein Eintrag ausgewählt",
                        systemImage: "mappin.and.ellipse",
                        description: Text("Wähle links einen Eintrag, um Karte und Details zu sehen.")
                    )
                }
            }
            .toolbar {
                if horizontalSizeClass == .regular {
                    ToolbarItem(placement: .topBarTrailing) { aboutButton }
                }
            }
        }
    }

    private var aboutButton: some View {
        Button {
            showingAbout = true
        } label: {
            Image(systemName: "info.circle")
        }
    }

    // MARK: - Authorization banner

    @ViewBuilder
    private var authorizationBanner: some View {
        switch logger.authorizationStatus {
        case .authorizedAlways, .notDetermined:
            EmptyView()

        case .authorizedWhenInUse:
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "location.circle")
                        .font(.title2)
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Nur \"Während der Nutzung\" aktiv")
                            .font(.subheadline).fontWeight(.semibold)
                        Text("Fuer ein lückenloses Hintergrund-Protokoll in den Einstellungen auf \"Immer\" wechseln.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

        default:
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "location.slash")
                        .font(.title2)
                        .foregroundStyle(.red)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Kein Standortzugriff")
                            .font(.subheadline).fontWeight(.semibold)
                        Text("In den Einstellungen Standortzugriff auf \"Immer\" setzen.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
                Button("Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            }
        }
    }

    // MARK: - Debug menu (DEBUG builds only)

    #if DEBUG
    private var debugMenu: some View {
        Menu {
            Section("Besuche simulieren") {
                Button {
                    logger.simulateArrival()
                } label: {
                    Label("Ankunft simulieren", systemImage: "arrow.down.to.line")
                }
                Button {
                    logger.simulateDeparture()
                } label: {
                    Label("Abfahrt simulieren", systemImage: "arrow.up.to.line")
                }
            }
            Section("Testdaten") {
                Button {
                    logger.importSampleData()
                } label: {
                    Label("Beispiel-Log importieren", systemImage: "square.and.arrow.down")
                }
            }
            Section {
                Button(role: .destructive) {
                    logger.clearAllEntries()
                } label: {
                    Label("Alle Eintraege loeschen", systemImage: "trash")
                }
            }
        } label: {
            Image(systemName: "ant.fill")
                .foregroundStyle(.orange)
        }
    }
    #endif

    // MARK: - Helpers

    private func deleteEntries(_ offsets: IndexSet, from group: [LocationEntry]) {
        for index in offsets {
            if group[index].id == selectedEntryID { selectedEntryID = nil }
            modelContext.delete(group[index])
        }
    }
}

// MARK: - LocationEntryRow

struct LocationEntryRow: View {
    let entry: LocationEntry
    /// True while the row is drawn on the (accent-colored) selection background.
    var isSelected = false

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    private var secondaryColor: Color {
        isSelected ? Color.white.opacity(0.85) : Color.secondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(entry.displayTitle)
                    .font(.subheadline).fontWeight(.medium)
                    .lineLimit(2)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                Spacer(minLength: 8)
                if let note = entry.note, !note.isEmpty {
                    Image(systemName: "note.text")
                        .font(.caption)
                        .foregroundStyle(secondaryColor)
                        .accessibilityLabel("Hat eine Bemerkung")
                }
                if entry.isOngoing {
                    Text("Laufend")
                        .font(.caption2).fontWeight(.semibold)
                        .foregroundStyle(isSelected ? Color.white : Color.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            isSelected ? Color.white.opacity(0.25) : Color.green.opacity(0.15),
                            in: Capsule()
                        )
                }
            }
            HStack(spacing: 14) {
                if let arrival = entry.arrivalDate {
                    Label(Self.timeFormatter.string(from: arrival),
                          systemImage: "arrow.down.to.line")
                        .font(.caption).foregroundStyle(secondaryColor)
                }
                if let departure = entry.departureDate {
                    Label(Self.timeFormatter.string(from: departure),
                          systemImage: "arrow.up.to.line")
                        .font(.caption).foregroundStyle(secondaryColor)
                }
                if let dur = entry.formattedDuration {
                    Label(dur, systemImage: "clock")
                        .font(.caption).foregroundStyle(secondaryColor)
                }
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Preview

#Preview {
    let config = ModelConfiguration(isStoredInMemoryOnly: true)
    let container = try! ModelContainer(for: LocationEntry.self, configurations: config)
    let ctx = container.mainContext
    let now = Date()
    let e1 = LocationEntry(
        arrivalDate: now.addingTimeInterval(-7200),
        departureDate: now.addingTimeInterval(-3600),
        latitude: 48.137154, longitude: 11.576124,
        address: "Marienplatz, 80331 München",
        isOngoing: false
    )
    let e2 = LocationEntry(
        arrivalDate: now.addingTimeInterval(-1800),
        latitude: 48.140177, longitude: 11.560094,
        address: "Hauptbahnhof, München",
        isOngoing: true
    )
    ctx.insert(e1)
    ctx.insert(e2)

    return ContentView()
        .environment(LocationLogger(container: container))
        .modelContainer(container)
}
