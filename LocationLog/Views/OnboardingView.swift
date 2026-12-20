//
//  OnboardingView.swift
//  LocationLog
//

import SwiftUI

struct OnboardingView: View {
    var onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // App icon + title
            VStack(spacing: 16) {
                Image(systemName: "mappin.and.ellipse.circle.fill")
                    .font(.system(size: 90))
                    .foregroundStyle(.blue, .blue.opacity(0.15))
                    .padding(.bottom, 4)

                Text("Willkommen bei\nLocation Log")
                    .font(.largeTitle).fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text("Dein automatisches Standortprotokoll")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)

            Spacer()

            // Feature rows
            VStack(alignment: .leading, spacing: 28) {
                OnboardingFeatureRow(
                    icon: "figure.walk.motion",
                    color: .green,
                    title: "Laeuft automatisch im Hintergrund",
                    description: "Du musst die App nie oeffnen. Aufenthalte werden still und batterieschonend erkannt."
                )
                OnboardingFeatureRow(
                    icon: "clock.arrow.2.circlepath",
                    color: .orange,
                    title: "Ankunft und Abfahrt",
                    description: "Jede Station erhaelt Ankunftszeit, Abfahrtszeit und die genaue Aufenthaltsdauer."
                )
                OnboardingFeatureRow(
                    icon: "building.2.crop.circle.fill",
                    color: .blue,
                    title: "Lesbare Adressen",
                    description: "Koordinaten werden per Reverse Geocoding automatisch in Strassenadressen umgewandelt."
                )
                OnboardingFeatureRow(
                    icon: "icloud.fill",
                    color: .purple,
                    title: "iCloud-Synchronisation",
                    description: "Alle Eintraege werden verschluesselt in deinem privaten iCloud-Bereich gespeichert."
                )
            }
            .padding(.horizontal, 32)

            Spacer()

            // CTA
            Button(action: onDismiss) {
                Text("Jetzt starten")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(.blue, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .interactiveDismissDisabled()
    }
}

private struct OnboardingFeatureRow: View {
    let icon: String
    let color: Color
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 34))
                .foregroundStyle(color)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline).fontWeight(.semibold)
                Text(description)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview {
    OnboardingView { }
}
