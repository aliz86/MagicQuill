//
//  BrushToolbar.swift
//  MagicQuillApp
//
//  Bottom toolbar for brush mode selection and settings
//

import SwiftUI

struct BrushToolbar: View {
    @EnvironmentObject var appState: AppState
    @State private var showColorPicker: Bool = false
    @State private var showBrushSizePopover: Bool = false

    private var isDisabled: Bool {
        appState.originalImage == nil || appState.generationState == .generating
    }

    var body: some View {
        VStack(spacing: 0) {
            // Main toolbar
            HStack(spacing: 16) {
                // Brush Mode Selector
                brushModeSelector

                Divider()
                    .frame(height: 40)

                // Brush Size
                brushSizeButton

                // Color Picker (only for color mode)
                if appState.currentBrushMode == .color {
                    colorPickerButton
                        .transition(.scale.combined(with: .opacity))
                }

                Spacer()

                // Eraser (remove last stroke)
                eraserButton

                // Toggle Strokes Visibility
                visibilityToggle
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial)
            .opacity(isDisabled ? 0.6 : 1.0)
        }
        .animation(.easeInOut(duration: 0.2), value: appState.currentBrushMode)
    }

    // MARK: - Eraser Button

    private var eraserButton: some View {
        Button {
            guard !appState.strokes.isEmpty else { return }
            appState.undo()
        } label: {
            Image(systemName: "eraser.fill")
                .font(.title3)
                .foregroundColor(appState.strokes.isEmpty ? .gray.opacity(0.5) : .primary)
                .frame(width: 44, height: 44)
        }
        .disabled(appState.strokes.isEmpty || isDisabled)
    }

    // MARK: - Brush Mode Selector

    private var brushModeSelector: some View {
        HStack(spacing: 4) {
            ForEach(BrushMode.allCases) { mode in
                BrushModeButton(
                    mode: mode,
                    isSelected: appState.currentBrushMode == mode,
                    isDisabled: isDisabled
                ) {
                    withAnimation(.spring(response: 0.3)) {
                        appState.currentBrushMode = mode
                    }
                    HapticManager.shared.selection()
                }
            }
        }
        .padding(4)
        .background(Color.gray.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Brush Size Button

    private var brushSizeButton: some View {
        Button {
            showBrushSizePopover = true
            HapticManager.shared.impact(.light)
        } label: {
            VStack(spacing: 2) {
                Circle()
                    .fill(appState.currentBrushMode.strokeColor)
                    .frame(width: min(appState.brushSize / 2, 24), height: min(appState.brushSize / 2, 24))

                Text("\(Int(appState.brushSize))")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
            .frame(width: 44, height: 44)
        }
        .disabled(isDisabled)
        .popover(isPresented: $showBrushSizePopover) {
            BrushSizePopover(brushSize: $appState.brushSize)
        }
    }

    // MARK: - Color Picker Button

    private var colorPickerButton: some View {
        ColorPicker("", selection: $appState.selectedColor)
            .labelsHidden()
            .frame(width: 44, height: 44)
            .onChange(of: appState.selectedColor) { _, _ in
                HapticManager.shared.selection()
            }
    }

    // MARK: - Visibility Toggle

    private var visibilityToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                appState.strokesVisible.toggle()
            }
            HapticManager.shared.impact(.light)
        } label: {
            Image(systemName: appState.strokesVisible ? "eye.fill" : "eye.slash.fill")
                .font(.title2)
                .foregroundColor(appState.strokesVisible ? .primary : .secondary)
                .frame(width: 44, height: 44)
        }
    }
}

// MARK: - Brush Mode Button

struct BrushModeButton: View {
    let mode: BrushMode
    let isSelected: Bool
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: mode.iconName)
                    .font(.system(size: 20, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(foregroundColor)

                Text(mode.rawValue)
                    .font(.caption2)
                    .foregroundColor(isSelected ? .white : .secondary)
            }
            .frame(width: 60, height: 50)
            .background(isSelected ? mode.strokeColor.opacity(0.8) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
    }

    private var foregroundColor: Color {
        if isDisabled {
            return .gray.opacity(0.5)
        }
        return isSelected ? .white : .primary
    }
}

// MARK: - Brush Size Popover

struct BrushSizePopover: View {
    @Binding var brushSize: CGFloat
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 16) {
            Text("Brush Size")
                .font(.headline)

            // Preview circle
            Circle()
                .fill(Color.primary.opacity(0.5))
                .frame(width: brushSize, height: brushSize)
                .frame(height: 80)

            // Size slider
            VStack(spacing: 8) {
                Slider(value: $brushSize, in: 5...100, step: 1)
                    .tint(.blue)

                HStack {
                    Text("5")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text("\(Int(brushSize)) px")
                        .font(.callout)
                        .fontWeight(.medium)
                    Spacer()
                    Text("100")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            // Quick size buttons
            HStack(spacing: 12) {
                ForEach([10, 20, 40, 60, 80], id: \.self) { size in
                    Button {
                        withAnimation(.spring(response: 0.3)) {
                            brushSize = CGFloat(size)
                        }
                        HapticManager.shared.selection()
                    } label: {
                        Text("\(size)")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(Int(brushSize) == size ? .white : .primary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Int(brushSize) == size ? Color.blue : Color.gray.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(20)
        .frame(width: 300)
        .presentationCompactAdaptation(.popover)
    }
}

#Preview {
    VStack {
        Spacer()
        BrushToolbar()
            .environmentObject(AppState())
    }
}
