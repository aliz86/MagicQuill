//
//  ContentView.swift
//  MagicQuillApp
//
//  Main content view composing all UI components
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                Color.black
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top Toolbar
                    TopToolbar()

                    // Main Canvas
                    CanvasView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Status Banner (when applicable)
                    if appState.generationState != .idle {
                        GenerationStatusBanner()
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // Quick Settings (optional - shows current parameters)
                    if appState.originalImage != nil {
                        QuickSettingsBar()
                            .padding(.vertical, 8)
                    }

                    // Prompt Input
                    PromptInputView()

                    // Brush Toolbar
                    BrushToolbar()
                }
            }
            .animation(.spring(response: 0.3), value: appState.generationState)
        }
        .sheet(isPresented: $appState.showImagePicker) {
            PhotoPickerView()
        }
        .sheet(isPresented: $appState.showSettings) {
            SettingsSheet()
        }
        .sheet(isPresented: $appState.showExportSheet) {
            ExportSheet()
        }
        .onAppear {
            setupAppearance()
        }
    }

    private func setupAppearance() {
        // Customize navigation bar appearance if needed
    }
}

// MARK: - Previews

#Preview("Empty State") {
    ContentView()
        .environmentObject(AppState())
}

#Preview("With Image") {
    let state = AppState()
    // Set up a test image
    if let testImage = UIImage(systemName: "photo.fill") {
        state.originalImage = testImage
        state.displayedImage = testImage
    }
    return ContentView()
        .environmentObject(state)
}

#Preview("Generating") {
    let state = AppState()
    state.generationState = .generating
    return ContentView()
        .environmentObject(state)
}
