//
//  TopToolbar.swift
//  MagicQuillApp
//
//  Top navigation bar with undo/redo and image actions
//

import SwiftUI

struct TopToolbar: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        HStack(spacing: 16) {
            // Left side - Undo/Redo
            HStack(spacing: 8) {
                ToolbarButton(
                    icon: "arrow.uturn.backward",
                    isEnabled: appState.canUndo
                ) {
                    appState.undo()
                }

                ToolbarButton(
                    icon: "arrow.uturn.forward",
                    isEnabled: appState.canRedo
                ) {
                    appState.redo()
                }

                Divider()
                    .frame(height: 24)

                // Clear strokes
                ToolbarButton(
                    icon: "trash",
                    isEnabled: !appState.strokes.isEmpty
                ) {
                    appState.clearStrokes()
                }
            }

            Spacer()

            // Center - Title/Status
            if appState.generationState == .generating {
                HStack(spacing: 8) {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Generating...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            } else if appState.originalImage != nil {
                Text("MagicQuill")
                    .font(.headline)
                    .fontWeight(.semibold)
            }

            Spacer()

            // Right side - Image actions
            HStack(spacing: 8) {
                // Add image
                ToolbarButton(icon: "plus.circle.fill", isEnabled: true) {
                    appState.showImagePicker = true
                }

                // Reset canvas view
                ToolbarButton(
                    icon: "arrow.counterclockwise",
                    isEnabled: appState.canvasScale != 1.0 || appState.canvasOffset != .zero
                ) {
                    withAnimation(.spring(response: 0.3)) {
                        appState.resetCanvas()
                    }
                    HapticManager.shared.impact(.light)
                }

                // Export/Save
                ToolbarButton(
                    icon: "square.and.arrow.up",
                    isEnabled: appState.displayedImage != nil
                ) {
                    appState.showExportSheet = true
                }

                // Settings
                ToolbarButton(icon: "gear", isEnabled: true) {
                    appState.showSettings = true
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}

// MARK: - Toolbar Button

struct ToolbarButton: View {
    let icon: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
            HapticManager.shared.impact(.light)
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .foregroundColor(isEnabled ? .primary : .gray.opacity(0.5))
                .frame(width: 36, height: 36)
                .background(Color.gray.opacity(0.1))
                .clipShape(Circle())
        }
        .disabled(!isEnabled)
    }
}

#Preview {
    VStack {
        TopToolbar()
        Spacer()
    }
    .environmentObject(AppState())
}
