//
//  AboutView.swift
//  LocationLog
//
//

import SwiftUI
import SwiftData

/// Public privacy policy (rendered Markdown from the repository).
private let privacyPolicyURL = URL(string: "https://github.com/pschur/LocationLog/blob/main/datenschutz.md")!

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("allowTimeEditing") private var allowTimeEditing = false
    @AppStorage(MapsApp.storageKey) private var mapsApp: MapsApp = .apple
    @AppStorage(DeviceIdentity.nameKey) private var deviceName = ""
    @Environment(\.modelContext) private var modelContext
    /// Number of entries removed by the last cleanup; non-nil shows the result alert.
    @State private var cleanupResult: Int?

    private var cleanupAlertBinding: Binding<Bool> {
        Binding(get: { cleanupResult != nil }, set: { if !$0 { cleanupResult = nil } })
    }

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
                    TextField("Gerätename", text: $deviceName, prompt: Text(UIDevice.current.name))
                    Toggle("Zeiten bearbeiten", isOn: $allowTimeEditing)
                    Picker("Karte öffnen in", selection: $mapsApp) {
                        ForEach(MapsApp.allCases) { app in
                            Text(app.title).tag(app)
                        }
                    }
                } header: {
                    Text("Einstellungen")
                } footer: {
                    Text("Erlaubt es, Ankunft und Abfahrt eines Eintrags nachträglich zu ändern, zum Beispiel wenn eine Abfahrt nicht erkannt wurde. Die Kartenvorschau nutzt immer Apple Karten. Der Gerätename erscheint in der Geräteauswahl und gilt für neue Einträge.")
                }

                // Maintenance
                Section {
                    Button {
                        cleanupResult = LocationEntry.removeDuplicates(in: modelContext)
                    } label: {
                        Label("Doppelte Einträge entfernen", systemImage: "square.on.square.dashed")
                    }
                } header: {
                    Text("Aufräumen")
                } footer: {
                    Text("Entfernt Einträge, die auf demselben Gerät doppelt angelegt wurden (gleiche Ankunftszeit und gleicher Ort). Einträge verschiedener Geräte bleiben erhalten.")
                }

                // Legal
                Section {
                    Link(destination: privacyPolicyURL) {
                        HStack {
                            Label("Datenschutzerklärung", systemImage: "lock.shield")
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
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
            .alert("Aufräumen abgeschlossen", isPresented: cleanupAlertBinding) {
                Button("OK", role: .cancel) {}
            } message: {
                let count = cleanupResult ?? 0
                Text(count == 0 ? "Es wurden keine doppelten Einträge gefunden." : "\(count) doppelte Einträge wurden entfernt.")
            }
        }
    }
}

#Preview {
    AboutView()
}
