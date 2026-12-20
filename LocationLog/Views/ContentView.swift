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

    /// Entries with a known arrival date, grouped by calendar day (newest first).
    private var entriesByDay: [(day: Date, entries: [LocationEntry])] {
        let calendar = Calendar.current
        let validEntries = entries.filter { $0.arrivalDate != nil }
        let grouped = Dictionary(grouping: validEntries) { entry in
            calendar.startOfDay(for: entry.arrivalDate!)
        }
        return grouped
            .map { (day: $0.key, entries: $0.value) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        NavigationStack {
            List {
                authorizationBanner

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
                                NavigationLink {
                                    LocationEntryDetailView(entry: entry)
                                } label: {
                                    LocationEntryRow(entry: entry)
                                }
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
            .navigationTitle("Standortprotokoll")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAbout = true
                    } label: {
                        Image(systemName: "info.circle")
                    }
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
            modelContext.delete(group[index])
        }
    }
}

// MARK: - LocationEntryRow

struct LocationEntryRow: View {
    let entry: LocationEntry

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                Text(entry.displayTitle)
                    .font(.subheadline).fontWeight(.medium)
                    .lineLimit(2)
                Spacer(minLength: 8)
                if let note = entry.note, !note.isEmpty {
                    Image(systemName: "note.text")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Hat eine Bemerkung")
                }
                if entry.isOngoing {
                    Text("Laufend")
                        .font(.caption2).fontWeight(.semibold)
                        .foregroundStyle(.green)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.green.opacity(0.15), in: Capsule())
                }
            }
            HStack(spacing: 14) {
                if let arrival = entry.arrivalDate {
                    Label(Self.timeFormatter.string(from: arrival),
                          systemImage: "arrow.down.to.line")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let departure = entry.departureDate {
                    Label(Self.timeFormatter.string(from: departure),
                          systemImage: "arrow.up.to.line")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let dur = entry.formattedDuration {
                    Label(dur, systemImage: "clock")
                        .font(.caption).foregroundStyle(.secondary)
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
