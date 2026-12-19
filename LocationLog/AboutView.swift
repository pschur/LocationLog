//
//  AboutView.swift
//  LocationLog
//
//  TODO: Ersetze donationURLString mit deinem persoenlichen Spenden-Link,
//        z.B. "https://ko-fi.com/DEIN_NAME" oder "https://paypal.me/DEIN_NAME"
//

import SwiftUI

private let donationURLString = "https://donation.pschur.io/location-log"

struct AboutView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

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

                // Donation
                Section {
                    Button {
                        if let url = URL(string: donationURLString) {
                            openURL(url)
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "heart.fill")
                                .font(.title2)
                                .foregroundStyle(.pink)
                                .frame(width: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("App unterstützen")
                                    .font(.subheadline).fontWeight(.medium)
                                Text("Wenn dir Location Log gefällt, freue ich mich über einen kleinen Kaffee.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("Entwickler")
                }

                // Legal
                Section {
                    NavigationLink {
                        PrivacyNoteView()
                    } label: {
                        Label("Datenschutzhinweis", systemImage: "lock.shield")
                    }
                    NavigationLink {
                        ImpressumView()
                    } label: {
                        Label("Impressum", systemImage: "doc.text")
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

// MARK: - Impressum

private struct ImpressumView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Impressum")
                    .font(.title2).fontWeight(.bold)

                Group {
                    ImpressumSection(title: "Angaben gemäß § 5 TMG") {
                        Text("Paul Schur")
                        // TODO: Adresse ergänzen
                        Text("Musterstraße 1\n12345 Musterstadt\nDeutschland")
                            .foregroundStyle(.secondary)
                    }

                    ImpressumSection(title: "Kontakt") {
                        Text("E-Mail: paul.schur@paul-plus.de")
                    }

                    ImpressumSection(title: "Verantwortlich für den Inhalt") {
                        Text("Paul Schur (Anschrift wie oben)")
                    }

                    ImpressumSection(title: "Hinweis") {
                        Text("Diese App ist eine private, nicht-kommerzielle Anwendung. Alle Standortdaten werden ausschließlich lokal auf dem Gerät des Nutzers verarbeitet und nicht an Dritte weitergegeben.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
        .navigationTitle("Impressum")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ImpressumSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline).fontWeight(.semibold)
            content
                .font(.body)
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
                Location Log speichert Standortdaten ausschliesslich lokal auf deinem Gerät und in deinem privaten iCloud-Bereich (iCloud Drive, verschlüsselt).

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
