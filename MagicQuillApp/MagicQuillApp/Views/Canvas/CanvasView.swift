//
//  CanvasView.swift
//  MagicQuillApp
//
//  Zoomable, pannable canvas for image editing with brush strokes
//

import SwiftUI

struct CanvasView: View {
    @EnvironmentObject var appState: AppState

    @State private var lastScale: CGFloat = 1.0
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Background
                Color.black.opacity(0.9)
                    .ignoresSafeArea()

                if let image = appState.displayedImage {
                    // Main canvas content
                    canvasContent(image: image, geometry: geometry)
                        .scaleEffect(appState.canvasScale)
                        .offset(appState.canvasOffset)
                        .gesture(combinedGestures(geometry: geometry))
                } else {
                    // Empty state
                    emptyStateView
                }
            }
        }
    }

    // MARK: - Canvas Content

    @ViewBuilder
    private func canvasContent(image: UIImage, geometry: GeometryProxy) -> some View {
        let imageSize = calculateFitSize(
            imageSize: image.size,
            containerSize: geometry.size
        )

        ZStack {
            // Source image
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: imageSize.width, height: imageSize.height)

            // Drawing overlay
            if appState.strokesVisible {
                DrawingOverlay(
                    strokes: appState.strokes,
                    currentStroke: appState.currentStroke,
                    imageSize: imageSize
                )
                .frame(width: imageSize.width, height: imageSize.height)
            }

            // Generated image overlay (semi-transparent for comparison)
            if appState.generatedImage != nil && appState.generationState == .completed {
                Image(uiImage: appState.generatedImage!)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: imageSize.width, height: imageSize.height)
            }
        }
    }

    // MARK: - Empty State

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "photo.badge.plus")
                .font(.system(size: 60))
                .foregroundColor(.gray)

            Text("Tap + to select an image")
                .font(.headline)
                .foregroundColor(.gray)

            Text("Then use the brushes to edit")
                .font(.subheadline)
                .foregroundColor(.gray.opacity(0.7))
        }
    }

    // MARK: - Gestures

    private func combinedGestures(geometry: GeometryProxy) -> some Gesture {
        SimultaneousGesture(
            drawingGesture(geometry: geometry),
            SimultaneousGesture(
                magnificationGesture,
                dragGesture
            )
        )
    }

    private func drawingGesture(geometry: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                // Only draw with single touch (scale should be ~1.0)
                guard abs(appState.canvasScale - lastScale) < 0.01 else { return }

                let location = convertToImageCoordinates(
                    point: value.location,
                    geometry: geometry
                )

                if appState.currentStroke == nil {
                    appState.startStroke(at: location)
                } else {
                    appState.continueStroke(to: location)
                }
            }
            .onEnded { _ in
                appState.endStroke()
            }
    }

    private var magnificationGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                let delta = value / lastScale
                lastScale = value
                appState.canvasScale = min(max(appState.canvasScale * delta, 0.5), 5.0)
            }
            .onEnded { _ in
                lastScale = 1.0
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                // Only pan with two fingers (when magnification is active)
                appState.canvasOffset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                lastOffset = appState.canvasOffset
            }
    }

    // MARK: - Helpers

    private func calculateFitSize(imageSize: CGSize, containerSize: CGSize) -> CGSize {
        let widthRatio = containerSize.width / imageSize.width
        let heightRatio = containerSize.height / imageSize.height
        let scale = min(widthRatio, heightRatio)

        return CGSize(
            width: imageSize.width * scale,
            height: imageSize.height * scale
        )
    }

    private func convertToImageCoordinates(point: CGPoint, geometry: GeometryProxy) -> CGPoint {
        guard let image = appState.displayedImage else { return point }

        let imageSize = calculateFitSize(
            imageSize: image.size,
            containerSize: geometry.size
        )

        let centerX = geometry.size.width / 2
        let centerY = geometry.size.height / 2

        // Account for scale and offset
        let adjustedX = (point.x - centerX - appState.canvasOffset.width) / appState.canvasScale + imageSize.width / 2
        let adjustedY = (point.y - centerY - appState.canvasOffset.height) / appState.canvasScale + imageSize.height / 2

        // Convert to original image coordinates
        let scaleX = image.size.width / imageSize.width
        let scaleY = image.size.height / imageSize.height

        return CGPoint(
            x: adjustedX * scaleX,
            y: adjustedY * scaleY
        )
    }
}

// MARK: - Drawing Overlay

struct DrawingOverlay: View {
    let strokes: [DrawingStroke]
    let currentStroke: DrawingStroke?
    let imageSize: CGSize

    var body: some View {
        Canvas { context, size in
            let scaleX = size.width / imageSize.width
            let scaleY = size.height / imageSize.height

            // Draw completed strokes
            for stroke in strokes {
                drawStroke(stroke, context: context, scaleX: scaleX, scaleY: scaleY)
            }

            // Draw current stroke
            if let current = currentStroke {
                drawStroke(current, context: context, scaleX: scaleX, scaleY: scaleY)
            }
        }
    }

    private func drawStroke(_ stroke: DrawingStroke, context: GraphicsContext, scaleX: CGFloat, scaleY: CGFloat) {
        guard stroke.points.count > 1 else { return }

        var path = Path()
        let first = stroke.points[0]
        path.move(to: CGPoint(x: first.x * scaleX, y: first.y * scaleY))

        for point in stroke.points.dropFirst() {
            path.addLine(to: CGPoint(x: point.x * scaleX, y: point.y * scaleY))
        }

        context.stroke(
            path,
            with: .color(stroke.color.opacity(0.6)),
            style: StrokeStyle(
                lineWidth: stroke.brushSize * scaleX,
                lineCap: .round,
                lineJoin: .round
            )
        )
    }
}

#Preview {
    CanvasView()
        .environmentObject(AppState())
}
