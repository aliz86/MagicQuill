//
//  PromptInputView.swift
//  MagicQuillApp
//
//  Prompt input with AI auto-guess feature
//

import SwiftUI

struct PromptInputView: View {
    @EnvironmentObject var appState: AppState
    @FocusState private var isPromptFocused: Bool
    @State private var showNegativePrompt: Bool = false

    var body: some View {
        VStack(spacing: 12) {
            // Main prompt row
            HStack(spacing: 12) {
                // Magic wand toggle
                magicWandButton

                // Prompt input field
                promptTextField

                // Generate button
                generateButton
            }

            // Negative prompt (expandable)
            if showNegativePrompt {
                negativePromptField
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }

    // MARK: - Magic Wand Button

    private var magicWandButton: some View {
        Button {
            withAnimation(.spring(response: 0.3)) {
                appState.isAutoGuessEnabled.toggle()
            }
            HapticManager.shared.impact(.medium)
        } label: {
            ZStack {
                Circle()
                    .fill(appState.isAutoGuessEnabled ? Color.purple.opacity(0.2) : Color.gray.opacity(0.1))
                    .frame(width: 44, height: 44)

                Image(systemName: "wand.and.stars")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(appState.isAutoGuessEnabled ? .purple : .gray)
                    .symbolEffect(.pulse, isActive: appState.generationState == .guessing)
            }
        }
        .overlay {
            if appState.generationState == .guessing {
                Circle()
                    .stroke(Color.purple, lineWidth: 2)
                    .frame(width: 44, height: 44)
                    .scaleEffect(1.2)
                    .opacity(0.5)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: appState.generationState)
            }
        }
    }

    // MARK: - Prompt TextField

    private var promptTextField: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                TextField("Describe what to generate...", text: $appState.prompt, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...3)
                    .focused($isPromptFocused)
                    .font(.body)

                // Clear button
                if !appState.prompt.isEmpty {
                    Button {
                        appState.prompt = ""
                        HapticManager.shared.impact(.light)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }

                // Negative prompt toggle
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        showNegativePrompt.toggle()
                    }
                    HapticManager.shared.selection()
                } label: {
                    Image(systemName: showNegativePrompt ? "minus.circle.fill" : "minus.circle")
                        .foregroundColor(showNegativePrompt ? .orange : .secondary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.gray.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 12))

            // Auto-guess indicator
            if appState.isAutoGuessEnabled && !appState.lastGuessedPrompt.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "sparkles")
                        .font(.caption2)
                    Text("AI suggested")
                        .font(.caption2)
                }
                .foregroundColor(.purple)
            }
        }
    }

    // MARK: - Generate Button

    private var generateButton: some View {
        Button {
            // Dismiss keyboard first
            isPromptFocused = false
            Task {
                await appState.generate()
            }
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(generateButtonColor)
                    .frame(width: 80, height: 44)

                if appState.generationState == .generating {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                            .font(.caption)
                        Text("Run")
                            .fontWeight(.semibold)
                    }
                    .foregroundColor(.white)
                }
            }
        }
        .disabled(appState.generationState == .generating)
    }

    private var generateButtonColor: Color {
        if appState.generationState == .generating {
            return .orange
        } else if appState.originalImage == nil {
            return .gray.opacity(0.6)
        } else if appState.strokes.isEmpty {
            return .gray
        } else {
            return .blue
        }
    }

    // MARK: - Negative Prompt Field

    private var negativePromptField: some View {
        HStack {
            Image(systemName: "xmark.octagon")
                .foregroundColor(.orange)
                .frame(width: 24)

            TextField("Negative prompt (what to avoid)...", text: $appState.parameters.negativePrompt, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(1...2)
                .font(.subheadline)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Generation Status Banner

struct GenerationStatusBanner: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        Group {
            switch appState.generationState {
            case .guessing:
                statusBanner(
                    icon: "wand.and.stars",
                    text: "AI is analyzing your drawing...",
                    color: .purple
                )

            case .generating:
                HStack(spacing: 12) {
                    statusBanner(
                        icon: "paintbrush.pointed.fill",
                        text: "Generating image...",
                        color: .blue
                    )

                    Button {
                        appState.cancelGeneration()
                    } label: {
                        Text("Cancel")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.red)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Color.red.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

            case .completed:
                completedBanner

            case .error(let message):
                errorBanner(message: message)

            case .idle:
                EmptyView()
            }
        }
        .padding(.horizontal, 16)
        .animation(.spring(response: 0.3), value: appState.generationState)
    }

    private func statusBanner(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .foregroundColor(color)

            Text(text)
                .font(.subheadline)
                .foregroundColor(.primary)

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func errorBanner(message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.red)

            Text(message)
                .font(.subheadline)
                .foregroundColor(.primary)
                .lineLimit(2)

            Spacer()

            // Dismiss button
            Button {
                withAnimation(.spring(response: 0.3)) {
                    appState.generationState = .idle
                }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private var completedBanner: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)

            Text("Generation complete!")
                .font(.subheadline)

            Spacer()

            // Accept button
            Button {
                appState.acceptGenerated()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark")
                    Text("Accept")
                }
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.green)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            // Discard button
            Button {
                appState.discardGenerated()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "xmark")
                    Text("Discard")
                }
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.red)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.red.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.green.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    VStack {
        Spacer()
        GenerationStatusBanner()
        PromptInputView()
    }
    .environmentObject(AppState())
}
