//
//  SettingsSheet.swift
//  MagicQuillApp
//
//  Advanced parameter settings for image generation
//

import SwiftUI

struct SettingsSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                // Server Configuration
                serverSection

                // Generation Parameters
                generationParametersSection

                // Model Parameters
                modelParametersSection

                // Advanced Parameters
                advancedParametersSection
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Server Section

    private var serverSection: some View {
        Section {
            HStack {
                Image(systemName: "server.rack")
                    .foregroundColor(.blue)
                TextField("Server URL", text: $appState.serverURL)
                    .textContentType(.URL)
                    .autocapitalization(.none)
                    .keyboardType(.URL)
            }
        } header: {
            Text("Server")
        } footer: {
            Text("Enter the URL of your MagicQuill server")
        }
    }

    // MARK: - Generation Parameters Section

    private var generationParametersSection: some View {
        Section {
            // Grow Size
            ParameterSlider(
                title: "Grow Size",
                value: $appState.parameters.growSize,
                range: 0...100,
                step: 1,
                icon: "arrow.up.left.and.arrow.down.right",
                description: "Expands mask beyond brush strokes"
            )

            // Edge Strength
            ParameterSlider(
                title: "Edge Strength",
                value: $appState.parameters.edgeStrength,
                range: 0...5,
                step: 0.05,
                icon: "pencil.tip",
                description: "How strictly AI follows brush shape"
            )

            // Color Strength
            ParameterSlider(
                title: "Color Strength",
                value: $appState.parameters.colorStrength,
                range: 0...5,
                step: 0.05,
                icon: "paintpalette.fill",
                description: "Intensity of color application"
            )

            // Inpaint Strength
            ParameterSlider(
                title: "Inpaint Strength",
                value: $appState.parameters.inpaintStrength,
                range: 0...5,
                step: 0.05,
                icon: "paintbrush.pointed.fill",
                description: "How much to modify the masked area"
            )
        } header: {
            Text("Generation Parameters")
        }
    }

    // MARK: - Model Parameters Section

    private var modelParametersSection: some View {
        Section {
            // Base Model
            Picker("Base Model", selection: $appState.parameters.baseModel) {
                ForEach(GenerationParameters.modelOptions, id: \.self) { model in
                    Text(modelDisplayName(model))
                        .tag(model)
                }
            }
            .pickerStyle(.menu)

            // Fine Edge Toggle
            Toggle(isOn: $appState.parameters.fineEdge) {
                Label("Fine Edge", systemImage: "waveform.path.ecg")
            }

            // Resolution
            ParameterSlider(
                title: "Resolution",
                value: Binding(
                    get: { Double(appState.parameters.resolution) },
                    set: { appState.parameters.resolution = Int($0) }
                ),
                range: 256...2048,
                step: 64,
                icon: "square.resize",
                description: "Output image resolution"
            )
        } header: {
            Text("Model")
        }
    }

    // MARK: - Advanced Parameters Section

    private var advancedParametersSection: some View {
        Section {
            // Seed
            HStack {
                Label("Seed", systemImage: "dice.fill")
                Spacer()
                TextField("Seed", value: $appState.parameters.seed, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .frame(width: 100)

                Button {
                    appState.randomizeSeed()
                } label: {
                    Image(systemName: "shuffle")
                        .foregroundColor(.blue)
                }
            }

            // Steps
            ParameterSlider(
                title: "Steps",
                value: Binding(
                    get: { Double(appState.parameters.steps) },
                    set: { appState.parameters.steps = Int($0) }
                ),
                range: 1...50,
                step: 1,
                icon: "arrow.triangle.branch",
                description: "Number of diffusion steps"
            )

            // CFG
            ParameterSlider(
                title: "CFG Scale",
                value: $appState.parameters.cfg,
                range: 0...20,
                step: 0.1,
                icon: "slider.horizontal.3",
                description: "Classifier-free guidance scale"
            )

            // Sampler
            Picker("Sampler", selection: $appState.parameters.samplerName) {
                ForEach(GenerationParameters.samplerOptions, id: \.self) { sampler in
                    Text(sampler)
                        .tag(sampler)
                }
            }
            .pickerStyle(.menu)

            // Scheduler
            Picker("Scheduler", selection: $appState.parameters.scheduler) {
                ForEach(GenerationParameters.schedulerOptions, id: \.self) { scheduler in
                    Text(scheduler.capitalized)
                        .tag(scheduler)
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("Advanced")
        } footer: {
            Text("Use seed -1 for random generation each time")
        }
    }

    // MARK: - Helpers

    private func modelDisplayName(_ model: String) -> String {
        model.components(separatedBy: "/").last?
            .replacingOccurrences(of: ".safetensors", with: "")
            .replacingOccurrences(of: "_", with: " ") ?? model
    }
}

// MARK: - Parameter Slider

struct ParameterSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let icon: String
    let description: String

    @State private var isEditing: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(title, systemImage: icon)
                Spacer()
                Text(formattedValue)
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }

            Slider(value: $value, in: range, step: step) {
                Text(title)
            } onEditingChanged: { editing in
                isEditing = editing
                if !editing {
                    HapticManager.shared.selection()
                }
            }
            .tint(.blue)

            Text(description)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var formattedValue: String {
        if step >= 1 {
            return String(format: "%.0f", value)
        } else if step >= 0.1 {
            return String(format: "%.1f", value)
        } else {
            return String(format: "%.2f", value)
        }
    }
}

// MARK: - Quick Settings Bar

struct QuickSettingsBar: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                // Grow Size Quick Adjust
                QuickSettingChip(
                    icon: "arrow.up.left.and.arrow.down.right",
                    label: "Grow",
                    value: "\(Int(appState.parameters.growSize))"
                )

                // Edge Strength Quick Adjust
                QuickSettingChip(
                    icon: "pencil.tip",
                    label: "Edge",
                    value: String(format: "%.2f", appState.parameters.edgeStrength)
                )

                // Color Strength Quick Adjust
                QuickSettingChip(
                    icon: "paintpalette.fill",
                    label: "Color",
                    value: String(format: "%.2f", appState.parameters.colorStrength)
                )

                // Seed Quick Adjust
                QuickSettingChip(
                    icon: "dice.fill",
                    label: "Seed",
                    value: appState.parameters.seed == -1 ? "Random" : "\(appState.parameters.seed)"
                )
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 36)
    }
}

struct QuickSettingChip: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
                .foregroundColor(.blue)

            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)

            Text(value)
                .font(.caption)
                .fontWeight(.medium)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.gray.opacity(0.1))
        .clipShape(Capsule())
    }
}

#Preview {
    SettingsSheet()
        .environmentObject(AppState())
}
