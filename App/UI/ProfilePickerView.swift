import SwiftData
import SwiftUI

struct ProfilePickerView: View {
    @Environment(AppModel.self) private var app
    @Query(sort: \Profile.createdAt) private var profiles: [Profile]
    @State private var isCreating = false

    var body: some View {
        VStack(spacing: 28) {
            Text("Wer läuft heute?").font(.largeTitle.bold())
            if app.isBeltRunning {
                HStack(spacing: 14) {
                    Label("Band läuft – bitte Profil wählen", systemImage: "figure.walk")
                    Button("Band stoppen") { Task { await app.stopBelt() } }
                }
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(.orange.opacity(0.2), in: Capsule())
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 18) { tiles.frame(width: 160) }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 170), spacing: 18)], spacing: 18) { tiles }
            }
            .frame(maxWidth: 900)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $isCreating) { ProfileForm(profile: nil) { app.select($0) } }
    }

    @ViewBuilder private var tiles: some View {
        ForEach(profiles) { p in
            tile(action: { app.select(p) }) {
                ProfileDot(profile: p, size: 64)
                Text(p.name).font(.headline).lineLimit(1)
                Text(Format.distance(p.totals.distanceM)).font(.callout).foregroundStyle(.secondary)
            }
        }
        tile(action: { isCreating = true }) {
            Image(systemName: "plus").font(.system(size: 28)).frame(width: 64, height: 64)
                .background(.quaternary, in: Circle())
            Text("Profil anlegen").font(.headline)
            Text(" ").font(.callout)
        }
    }

    private func tile(action: @escaping () -> Void, @ViewBuilder content: () -> some View) -> some View {
        Button(action: action) {
            VStack(spacing: 10, content: content)
                .frame(maxWidth: .infinity).padding(.vertical, 20)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
                .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// Anlegen und Bearbeiten eines Profils.
struct ProfileForm: View {
    static let colors = ["#2F7DD1", "#C8452F", "#2E8B57", "#8A4FBF", "#C47A00", "#C2407F", "#1F8A8A", "#5B6470"]

    let profile: Profile?
    var onSave: (Profile) -> Void = { _ in }
    @Environment(AppModel.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var colorHex = colors[0]
    @State private var height: Double?
    @State private var weight: Double?

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                TextField("Name", text: $name)
                LabeledContent("Farbe") {
                    HStack(spacing: 8) {
                        ForEach(Self.colors, id: \.self) { hex in
                            Button { colorHex = hex } label: {
                                Circle().fill(Color(hex: hex)).frame(width: 22, height: 22)
                                    .overlay { if hex == colorHex { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Farbe \(Self.colors.firstIndex(of: hex)! + 1)")
                        }
                    }
                }
                Section {
                    TextField("Größe in cm", value: $height, format: .number, prompt: Text("optional"))
                    TextField("Gewicht in kg", value: $weight, format: .number, prompt: Text("optional"))
                } footer: {
                    Text("Damit werden Schritte und Energie genauer geschätzt.").foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(profile == nil ? "Anlegen" : "Sichern", action: submit)
                    .keyboardShortcut(.defaultAction).disabled(trimmed.isEmpty)
            }
            .padding()
        }
        .frame(width: 420)
        .onAppear {
            guard let profile else { return }
            name = profile.name; colorHex = profile.colorHex
            height = profile.heightCm; weight = profile.weightKg
        }
    }

    private func submit() {
        let p = profile ?? Profile(name: trimmed, colorHex: colorHex)
        p.name = trimmed
        p.colorHex = colorHex
        p.heightCm = height.flatMap { (80...250).contains($0) ? $0 : nil }
        p.weightKg = weight.flatMap { (20...300).contains($0) ? $0 : nil }
        if profile == nil { context.insert(p) }
        app.save()
        dismiss()
        onSave(p)
    }
}
