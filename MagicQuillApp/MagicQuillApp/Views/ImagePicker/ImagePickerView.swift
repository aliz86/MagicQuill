//
//  ImagePickerView.swift
//  MagicQuillApp
//
//  Image picker and export functionality
//

import SwiftUI
import PhotosUI

// MARK: - Photo Picker View

struct PhotoPickerView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var selectedItem: PhotosPickerItem?
    @State private var isLoading: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Header illustration
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                    .padding(.top, 40)

                Text("Select an Image")
                    .font(.title2)
                    .fontWeight(.semibold)

                Text("Choose an image from your photo library to start editing")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)

                Spacer()

                // Photo picker button
                PhotosPicker(selection: $selectedItem, matching: .images) {
                    HStack {
                        Image(systemName: "photo.stack")
                        Text("Choose from Library")
                    }
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.blue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 24)

                // Loading indicator
                if isLoading {
                    ProgressView("Loading image...")
                        .padding()
                }

                Spacer()
            }
            .navigationTitle("Add Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
        .onChange(of: selectedItem) { _, newValue in
            Task {
                await loadImage(from: newValue)
            }
        }
    }

    @MainActor
    private func loadImage(from item: PhotosPickerItem?) async {
        guard let item = item else { return }

        isLoading = true
        defer { isLoading = false }

        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let uiImage = UIImage(data: data) {
                appState.setImage(uiImage)
                HapticManager.shared.notification(.success)
                dismiss()
            }
        } catch {
            print("Failed to load image: \(error)")
            HapticManager.shared.notification(.error)
        }
    }
}

// MARK: - Export Sheet

struct ExportSheet: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var isSaving: Bool = false
    @State private var showShareSheet: Bool = false
    @State private var savedSuccessfully: Bool = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                // Preview
                if let image = appState.displayedImage {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxHeight: 300)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(radius: 10)
                        .padding(.horizontal, 24)
                        .padding(.top, 20)
                }

                // Image info
                if let image = appState.displayedImage {
                    HStack(spacing: 16) {
                        InfoChip(icon: "arrow.left.and.right", text: "\(Int(image.size.width))px")
                        InfoChip(icon: "arrow.up.and.down", text: "\(Int(image.size.height))px")
                    }
                }

                Spacer()

                // Action buttons
                VStack(spacing: 12) {
                    // Save to Photos
                    Button {
                        saveToPhotos()
                    } label: {
                        HStack {
                            Image(systemName: isSaving ? "hourglass" : (savedSuccessfully ? "checkmark.circle.fill" : "square.and.arrow.down"))
                            Text(savedSuccessfully ? "Saved!" : "Save to Photos")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(savedSuccessfully ? Color.green : Color.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(isSaving || appState.displayedImage == nil)

                    // Share
                    Button {
                        showShareSheet = true
                    } label: {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share")
                        }
                        .font(.headline)
                        .foregroundColor(.blue)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(appState.displayedImage == nil)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .navigationTitle("Export Image")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let image = appState.displayedImage {
                ShareSheet(items: [image])
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func saveToPhotos() {
        guard let image = appState.displayedImage else { return }

        isSaving = true

        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)

        // Simulate save completion
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            isSaving = false
            savedSuccessfully = true
            HapticManager.shared.notification(.success)

            // Reset after delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                savedSuccessfully = false
            }
        }
    }
}

// MARK: - Info Chip

struct InfoChip: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption)
            Text(text)
                .font(.caption)
                .fontWeight(.medium)
        }
        .foregroundColor(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.gray.opacity(0.1))
        .clipShape(Capsule())
    }
}

// MARK: - Share Sheet

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

#Preview("Photo Picker") {
    PhotoPickerView()
        .environmentObject(AppState())
}

#Preview("Export Sheet") {
    ExportSheet()
        .environmentObject(AppState())
}
