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
    @GestureState private var isPinching: Bool = false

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
                        .gesture(canvasGestures(geometry: geometry))

                    // Mode indicator overlay
                    modeIndicator
                } else {
                    // Empty state
                    emptyStateView
                }
            }
        }
        .onChange(of: appState.canvasOffset) { _, newValue in
            lastOffset = newValue
        }
        .onChange(of: appState.canvasScale) { oldValue, newValue in
            // Reset lastScale when canvas is reset externally
            if oldValue != 1.0 && newValue == 1.0 {
                lastScale = 1.0
                lastOffset = .zero
            }
        }
    }

    // MARK: - Canvas Content

    @ViewBuilder
    private func canvasContent(image: UIImage, geometry: GeometryProxy) -> some View {
        let displaySize = calculateFitSize(
            imageSize: image.size,
            containerSize: geometry.size
        )

        ZStack {
            // Source image
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: displaySize.width, height: displaySize.height)

            // Drawing overlay
            if appState.strokesVisible {
                DrawingOverlay(
                    strokes: appState.strokes,
                    currentStroke: appState.currentStroke,
                    originalImageSize: image.size,
                    displaySize: displaySize
                )
                .frame(width: displaySize.width, height: displaySize.height)
                .allowsHitTesting(false)
            }

            // Generated image overlay
            if let generatedImage = appState.generatedImage,
               appState.generationState == .completed {
                Image(uiImage: generatedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: displaySize.width, height: displaySize.height)
            }
        }
    }

    // MARK: - Mode Indicator

    private var modeIndicator: some View {
        VStack {
            HStack {
                Spacer()

                // Drawing/Pan mode toggle
                Button {
                    withAnimation(.spring(response: 0.3)) {
                        appState.isDrawingMode.toggle()
                    }
                    HapticManager.shared.selection()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: appState.isDrawingMode ? "pencil.tip" : "hand.draw")
                            .font(.system(size: 14, weight: .medium))
                        Text(appState.isDrawingMode ? "Draw" : "Pan")
                            .font(.caption)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(appState.isDrawingMode ? Color.blue : Color.orange)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                }
                .padding(.trailing, 16)
                .padding(.top, 16)
            }
            Spacer()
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

    private func canvasGestures(geometry: GeometryProxy) -> some Gesture {
        // Pinch to zoom always works
        let magnification = MagnificationGesture()
            .updating($isPinching) { _, state, _ in
                state = true
            }
            .onChanged { value in
                let delta = value / lastScale
                lastScale = value
                let newScale = appState.canvasScale * delta
                appState.canvasScale = min(max(newScale, 0.5), 5.0)
            }
            .onEnded { _ in
                lastScale = 1.0
            }

        // Drawing or panning based on mode
        let drag = DragGesture(minimumDistance: appState.isDrawingMode ? 0 : 5)
            .onChanged { value in
                if appState.isDrawingMode && !isPinching {
                    // Drawing mode - draw strokes
                    guard appState.generationState != .generating else { return }

                    let location = convertToImageCoordinates(
                        point: value.location,
                        geometry: geometry
                    )

                    if appState.currentStroke == nil {
                        appState.startStroke(at: location)
                    } else {
                        appState.continueStroke(to: location)
                    }
                } else {
                    // Pan mode - move canvas
                    appState.canvasOffset = CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    )
                }
            }
            .onEnded { _ in
                if appState.isDrawingMode && !isPinching {
                    appState.endStroke()
                } else {
                    lastOffset = appState.canvasOffset
                }
            }

        return SimultaneousGesture(magnification, drag)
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

        let displaySize = calculateFitSize(
            imageSize: image.size,
            containerSize: geometry.size
        )

        let centerX = geometry.size.width / 2
        let centerY = geometry.size.height / 2

        // Account for scale and offset to get position relative to scaled image center
        let relativeX = (point.x - centerX - appState.canvasOffset.width) / appState.canvasScale
        let relativeY = (point.y - centerY - appState.canvasOffset.height) / appState.canvasScale

        // Convert from display coordinates to original image coordinates
        let displayToImageScale = image.size.width / displaySize.width

        return CGPoint(
            x: (relativeX + displaySize.width / 2) * displayToImageScale,
            y: (relativeY + displaySize.height / 2) * displayToImageScale
        )
    }
}

// MARK: - Drawing Overlay

struct DrawingOverlay: View {
    let strokes: [DrawingStroke]
    let currentStroke: DrawingStroke?
    let originalImageSize: CGSize
    let displaySize: CGSize

    var body: some View {
        Canvas { context, size in
            // Scale factor from original image to display
            let scaleX = size.width / originalImageSize.width
            let scaleY = size.height / originalImageSize.height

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
        guard !stroke.points.isEmpty else { return }

        // For single point, draw a circle (dot)
        if stroke.points.count == 1 {
            let point = stroke.points[0]
            let scaledPoint = CGPoint(x: point.x * scaleX, y: point.y * scaleY)
            let radius = (stroke.brushSize * scaleX) / 2

            let circle = Path(ellipseIn: CGRect(
                x: scaledPoint.x - radius,
                y: scaledPoint.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
            context.fill(circle, with: .color(stroke.color.opacity(0.6)))
            return
        }

        var path = Path()
        let first = stroke.points[0]
        path.move(to: CGPoint(x: first.x * scaleX, y: first.y * scaleY))

        // Use quadratic curves for smoother lines when we have enough points
        if stroke.points.count == 2 {
            let second = stroke.points[1]
            path.addLine(to: CGPoint(x: second.x * scaleX, y: second.y * scaleY))
        } else {
            for i in 1..<stroke.points.count {
                let current = stroke.points[i]
                let previous = stroke.points[i - 1]

                let midPoint = CGPoint(
                    x: (previous.x + current.x) / 2 * scaleX,
                    y: (previous.y + current.y) / 2 * scaleY
                )

                if i == 1 {
                    path.addLine(to: midPoint)
                } else {
                    path.addQuadCurve(
                        to: midPoint,
                        control: CGPoint(x: previous.x * scaleX, y: previous.y * scaleY)
                    )
                }

                // Add final line segment to last point
                if i == stroke.points.count - 1 {
                    path.addLine(to: CGPoint(x: current.x * scaleX, y: current.y * scaleY))
                }
            }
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
