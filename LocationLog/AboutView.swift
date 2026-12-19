//
//  AboutView.swift
//  LocationLog
//
//

import SwiftUI

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("allowTimeEditing") private var allowTimeEditing = false
    @AppStorage(MapsApp.storageKey) private var mapsApp: MapsApp = .apple

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                // App icon + version header
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 10) {
                            Image(systemName: "mappin.and.ellipse.circle.fill")
                                .font(.system(size: 64))
                                .foregroundStyle(.blue, .blue.opacity(0.15))
                            Text("Location Log")
                                .font(.title3).fontWeight(.semibold)
                            Text("Version \(appVersion)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 16)
                    .listRowBackground(Color.clear)
                }

                // Settings
                Section {
                    Toggle("Zeiten bearbeiten", isOn: $allowTimeEditing)
                    Picker("Karte öffnen in", selection: $mapsApp) {
                        ForEach(MapsApp.allCases) { app in
                            Text(app.title).tag(app)
                        }
                    }
                } header: {
                    Text("Einstellungen")
                } footer: {
                    Text("Erlaubt es, Ankunft und Abfahrt eines Eintrags nachträglich zu ändern, zum Beispiel wenn eine Abfahrt nicht erkannt wurde. Die Kartenvorschau nutzt immer Apple Karten.")
                }

                // Legal
                Section {
                    NavigationLink {
                        PrivacyNoteView()
                    } label: {
                        Label("Datenschutzhinweis", systemImage: "lock.shield")
                    }
                } header: {
                    Text("Rechtliches")
                }
            }
            .navigationTitle("Über die App")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Privacy Note

private struct PrivacyNoteView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Datenschutzhinweis")
                    .font(.title2).fontWeight(.bold)

                Text("""
                Location Log speichert Standortdaten ausschliesslich lokal auf deinem Gerät und in deinem privaten iCloud-Bereich (CloudKit, nur für dich zugänglich).

                Die Daten werden niemals an externe Server oder Dritte weitergegeben.

                Die App verwendet Apples Core Location (CLVisit-Monitoring), um Aufenthalte zu erkennen. Dabei werden keine Rohdaten an Apple oder den Entwickler uebertragen – die Verarbeitung findet vollstaendig auf deinem Geraet statt.

                Du kannst den Standortzugriff jederzeit in den iOS-Einstellungen entziehen oder alle gespeicherten Eintraege in der App löschen.
                """)
                .font(.body)
                .foregroundStyle(.primary)
            }
            .padding()
        }
        .navigationTitle("Datenschutz")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    AboutView()
}
