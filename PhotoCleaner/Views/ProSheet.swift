import SwiftUI

/// "PhotoCleaner Pro": what Pro adds, the price from the App Store, Buy, Restore and Close
/// (specs/pro-unlock.md AC 9–13).
struct ProSheet: View {
    @EnvironmentObject private var pro: ProStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("PhotoCleaner Pro")
                            .font(.largeTitle.bold())
                        Text("Eenmalig, geen abonnement")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    Text("De herinneringen van vandaag blijven gratis. Met Pro ruim je je hele bibliotheek in één keer op.")

                    VStack(alignment: .leading, spacing: 14) {
                        feature("externaldrive", "Grootste bestanden eerst, in je hele bibliotheek")
                        feature("calendar", "Elke dag, maand of jaar, of willekeurig")
                        feature("video", "Filmpjes opruimen")
                        feature("square.grid.2x2", "Rasterweergave om veel tegelijk te kiezen")
                        feature("square.on.square", "Dubbelen en lijkende foto's opruimen")
                    }
                    .padding(.vertical, 4)

                    statusMessage

                    VStack(spacing: 12) {
                        buyButton
                        Button("Aankopen herstellen") {
                            Task { await pro.restore() }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(24)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Sluiten") { dismiss() }
                }
            }
        }
        .task { await pro.loadProduct() }
        .onChange(of: pro.state) { _, newValue in
            if newValue.isPro {
                dismiss()
            }
        }
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(Color.accentColor)
                .frame(width: 28)
        }
    }

    @ViewBuilder
    private var statusMessage: some View {
        if pro.state == .pending {
            Label("Betaling in behandeling. Pro wordt ontgrendeld zodra de App Store hem bevestigt.",
                  systemImage: "clock")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } else if pro.availability == .unavailable {
            Label("De App Store is nu niet bereikbaar. Probeer het later opnieuw.",
                  systemImage: "wifi.exclamationmark")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var buyButton: some View {
        Button {
            Task { await pro.purchase() }
        } label: {
            Group {
                if pro.isPurchasing {
                    ProgressView()
                } else if let product = pro.product {
                    Text("Kopen voor \(product.displayPrice)")
                } else if pro.availability == .loading {
                    Text("Prijs laden…")
                } else {
                    Text("Niet beschikbaar")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .disabled(pro.product == nil || pro.isPurchasing || pro.state == .pending)
    }
}

/// Small lock shown next to a Pro control for a free user.
struct ProLock: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Pro-functie")
    }
}
