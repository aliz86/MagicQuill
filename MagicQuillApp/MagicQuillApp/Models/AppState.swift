//
//  AppState.swift
//  MagicQuillApp
//
//  Main application state management
//

import SwiftUI
import Combine

// MARK: - Brush Mode
enum BrushMode: String, CaseIterable, Identifiable {
    case add = "Add"
    case subtract = "Subtract"
    case color = "Color"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .add: return "plus.circle.fill"
        case .subtract: return "minus.circle.fill"
        case .color: return "paintbrush.fill"
        }
    }

    var description: String {
        switch self {
        case .add: return "Add elements to the image"
        case .subtract: return "Remove or inpaint areas"
        case .color: return "Recolor while preserving texture"
        }
    }

    var strokeColor: Color {
        switch self {
        case .add: return Color.green.opacity(0.6)
        case .subtract: return Color.red.opacity(0.6)
        case .color: return Color.blue.opacity(0.6)
        }
    }
}

// MARK: - Drawing Stroke
struct DrawingStroke: Identifiable {
    let id = UUID()
    var points: [CGPoint]
    var brushMode: BrushMode
    var brushSize: CGFloat
    var color: Color
    var timestamp: Date = Date()

    init(points: [CGPoint] = [], brushMode: BrushMode, brushSize: CGFloat, color: Color = .white) {
        self.points = points
        self.brushMode = brushMode
        self.brushSize = brushSize
        self.color = brushMode == .color ? color : brushMode.strokeColor
    }
}

// MARK: - Generation Parameters
struct GenerationParameters {
    var growSize: Double = 15
    var edgeStrength: Double = 0.55
    var colorStrength: Double = 0.55
    var inpaintStrength: Double = 1.0
    var seed: Int = -1
    var steps: Int = 20
    var cfg: Double = 5.0
    var fineEdge: Bool = false
    var samplerName: String = "euler_ancestral"
    var scheduler: String = "karras"
    var negativePrompt: String = ""
    var resolution: Int = 512
    var baseModel: String = "SD1.5/realisticVisionV60B1_v51VAE.safetensors"

    static let samplerOptions = [
        "euler", "euler_ancestral", "heun", "heunpp2",
        "dpm_2", "dpm_2_ancestral", "lms", "dpm_fast",
        "dpm_adaptive", "dpmpp_2s_ancestral", "dpmpp_sde",
        "dpmpp_2m", "dpmpp_2m_sde", "dpmpp_3m_sde",
        "ddpm", "lcm", "ddim", "uni_pc", "uni_pc_bh2"
    ]

    static let schedulerOptions = [
        "normal", "karras", "exponential",
        "sgm_uniform", "simple", "ddim_uniform"
    ]

    static let modelOptions = [
        "SD1.5/realisticVisionV60B1_v51VAE.safetensors",
        "SD1.5/DreamShaper.safetensors",
        "SD1.5/majicMIX_realistic.safetensors",
        "SD1.5/MeinaMix.safetensors",
        "SD1.5/ghostmix_v20Bakedvae.safetensors"
    ]
}

// MARK: - Generation State
enum GenerationState: Equatable {
    case idle
    case guessing
    case generating
    case completed
    case error(String)

    static func == (lhs: GenerationState, rhs: GenerationState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.guessing, .guessing),
             (.generating, .generating), (.completed, .completed):
            return true
        case (.error(let a), .error(let b)):
            return a == b
        default:
            return false
        }
    }
}

// MARK: - App State
@MainActor
class AppState: ObservableObject {
    // Image State
    @Published var originalImage: UIImage?
    @Published var generatedImage: UIImage?
    @Published var displayedImage: UIImage?

    // Drawing State
    @Published var currentBrushMode: BrushMode = .add
    @Published var brushSize: CGFloat = 20
    @Published var selectedColor: Color = .red
    @Published var strokes: [DrawingStroke] = []
    @Published var currentStroke: DrawingStroke?

    // Undo/Redo Stack
    @Published var undoStack: [[DrawingStroke]] = []
    @Published var redoStack: [[DrawingStroke]] = []

    // Prompt State
    @Published var prompt: String = ""
    @Published var negativePrompt: String = ""
    @Published var isAutoGuessEnabled: Bool = true
    @Published var lastGuessedPrompt: String = ""

    // Generation State
    @Published var generationState: GenerationState = .idle
    @Published var parameters = GenerationParameters()

    // Canvas State
    @Published var canvasScale: CGFloat = 1.0
    @Published var canvasOffset: CGSize = .zero
    @Published var isDrawingMode: Bool = true  // Toggle between draw and pan modes

    // UI State
    @Published var showImagePicker: Bool = false
    @Published var showSettings: Bool = false
    @Published var showExportSheet: Bool = false
    @Published var strokesVisible: Bool = true
    @Published var showError: Bool = false
    @Published var errorMessage: String = ""

    // Server URL
    @Published var serverURL: String = "http://127.0.0.1:7860"

    // Cancellables
    private var cancellables = Set<AnyCancellable>()

    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    init() {
        setupAutoGuess()
    }

    private func setupAutoGuess() {
        // Debounce stroke changes for auto-guess
        $strokes
            .debounce(for: .milliseconds(800), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.triggerAutoGuess()
                }
            }
            .store(in: &cancellables)
    }

    // MARK: - Drawing Actions

    func startStroke(at point: CGPoint) {
        saveStateForUndo()
        currentStroke = DrawingStroke(
            points: [point],
            brushMode: currentBrushMode,
            brushSize: brushSize,
            color: selectedColor
        )
    }

    func continueStroke(to point: CGPoint) {
        currentStroke?.points.append(point)
    }

    func endStroke() {
        if let stroke = currentStroke, stroke.points.count > 1 {
            strokes.append(stroke)
            redoStack.removeAll()
        }
        currentStroke = nil
    }

    func cancelStroke() {
        currentStroke = nil
    }

    // MARK: - Undo/Redo

    private func saveStateForUndo() {
        undoStack.append(strokes)
        // Limit undo stack size
        if undoStack.count > 50 {
            undoStack.removeFirst()
        }
    }

    func undo() {
        guard let previousState = undoStack.popLast() else { return }
        redoStack.append(strokes)
        strokes = previousState
        HapticManager.shared.impact(.light)
    }

    func redo() {
        guard let nextState = redoStack.popLast() else { return }
        undoStack.append(strokes)
        strokes = nextState
        HapticManager.shared.impact(.light)
    }

    func clearStrokes() {
        saveStateForUndo()
        strokes.removeAll()
        redoStack.removeAll()
        HapticManager.shared.notification(.warning)
    }

    // MARK: - Image Actions

    func setImage(_ image: UIImage) {
        originalImage = image
        displayedImage = image
        generatedImage = nil
        // Clear without saving to undo stack (new image = fresh start)
        strokes.removeAll()
        currentStroke = nil
        undoStack.removeAll()
        redoStack.removeAll()
        prompt = ""
        lastGuessedPrompt = ""
        generationState = .idle
        resetCanvas()
    }

    func acceptGenerated() {
        guard let generated = generatedImage else { return }
        originalImage = generated
        displayedImage = generated
        generatedImage = nil
        clearStrokes()
        HapticManager.shared.notification(.success)
    }

    func discardGenerated() {
        generatedImage = nil
        displayedImage = originalImage
        generationState = .idle
        HapticManager.shared.notification(.warning)
    }

    func resetCanvas() {
        canvasScale = 1.0
        canvasOffset = .zero
    }

    // MARK: - Auto Guess

    private func triggerAutoGuess() async {
        guard isAutoGuessEnabled,
              originalImage != nil,
              !strokes.isEmpty,
              generationState != .generating else { return }

        let addStrokes = strokes.filter { $0.brushMode == .add }
        guard !addStrokes.isEmpty else { return }

        generationState = .guessing

        do {
            let guessedPrompt = try await APIService.shared.guessPrompt(
                serverURL: serverURL,
                originalImage: originalImage!,
                strokes: strokes
            )

            if !guessedPrompt.isEmpty && guessedPrompt != lastGuessedPrompt {
                lastGuessedPrompt = guessedPrompt
                prompt = guessedPrompt
                HapticManager.shared.notification(.success)
            }
            generationState = .idle
        } catch {
            print("Auto-guess error: \(error)")
            generationState = .idle
        }
    }

    // MARK: - Generation

    func generate() async {
        guard let image = originalImage else {
            showErrorMessage("No image selected")
            return
        }

        guard !strokes.isEmpty else {
            showErrorMessage("Please draw on the canvas first")
            return
        }

        generationState = .generating
        HapticManager.shared.impact(.medium)

        do {
            let result = try await APIService.shared.generate(
                serverURL: serverURL,
                originalImage: image,
                strokes: strokes,
                prompt: prompt,
                negativePrompt: parameters.negativePrompt,
                parameters: parameters
            )

            generatedImage = result
            displayedImage = result
            generationState = .completed
            HapticManager.shared.notification(.success)
        } catch {
            showErrorMessage(error.localizedDescription)
            HapticManager.shared.notification(.error)
        }
    }

    private func showErrorMessage(_ message: String) {
        errorMessage = message
        generationState = .error(message)
        HapticManager.shared.notification(.error)

        // Auto-dismiss error after 4 seconds
        Task {
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            if case .error = generationState {
                generationState = .idle
            }
        }
    }

    func cancelGeneration() {
        Task {
            await APIService.shared.cancelGeneration()
        }
        generationState = .idle
        HapticManager.shared.impact(.light)
    }

    func randomizeSeed() {
        parameters.seed = Int.random(in: 0..<Int(UInt32.max))
        HapticManager.shared.impact(.light)
    }
}
