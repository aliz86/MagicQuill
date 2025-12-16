//
//  APIService.swift
//  MagicQuillApp
//
//  Network service for MagicQuill backend communication
//

import Foundation
import UIKit

// MARK: - API Errors
enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case serverError(String)
    case encodingError
    case decodingError
    case networkError(Error)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid server URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .serverError(let message):
            return "Server error: \(message)"
        case .encodingError:
            return "Failed to encode request data"
        case .decodingError:
            return "Failed to decode response"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .cancelled:
            return "Request was cancelled"
        }
    }
}

// MARK: - API Service
actor APIService {
    static let shared = APIService()

    private var currentTask: Task<UIImage, Error>?

    private init() {}

    // MARK: - Guess Prompt

    func guessPrompt(
        serverURL: String,
        originalImage: UIImage,
        strokes: [DrawingStroke]
    ) async throws -> String {
        guard let url = URL(string: "\(serverURL)/magic_quill/guess_prompt") else {
            throw APIError.invalidURL
        }

        let imageData = prepareImageData(originalImage)
        let addEdgeData = renderStrokeMask(strokes.filter { $0.brushMode == .add }, size: originalImage.size)
        let colorData = renderColorMask(strokes.filter { $0.brushMode == .color }, originalImage: originalImage)

        let requestBody: [String: Any] = [
            "original_image": imageData,
            "add_color_image": colorData ?? imageData,
            "add_edge_image": addEdgeData ?? ""
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse,
              (200...299).contains(httpResponse.statusCode) else {
            throw APIError.invalidResponse
        }

        // Response is a plain string
        if let result = String(data: data, encoding: .utf8) {
            // Remove quotes if present
            return result.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
        }

        throw APIError.decodingError
    }

    // MARK: - Generate Image

    func generate(
        serverURL: String,
        originalImage: UIImage,
        strokes: [DrawingStroke],
        prompt: String,
        negativePrompt: String,
        parameters: GenerationParameters
    ) async throws -> UIImage {
        // Cancel any existing task
        currentTask?.cancel()

        let task = Task<UIImage, Error> {
            guard let url = URL(string: "\(serverURL)/api/generate") else {
                throw APIError.invalidURL
            }

            // Prepare mask and image data
            let imageData = prepareImageData(originalImage)
            let totalMask = renderTotalMask(strokes, size: originalImage.size)
            let addEdgeData = renderStrokeMask(strokes.filter { $0.brushMode == .add }, size: originalImage.size)
            let removeEdgeData = renderStrokeMask(strokes.filter { $0.brushMode == .subtract }, size: originalImage.size)
            let colorData = renderColorMask(strokes.filter { $0.brushMode == .color }, originalImage: originalImage)

            // Build request payload matching the gradio interface
            let fromFrontend: [String: Any] = [
                "total_mask": totalMask ?? "",
                "original_image": imageData,
                "add_color_image": colorData ?? "",
                "add_edge_image": addEdgeData ?? "",
                "remove_edge_image": removeEdgeData ?? ""
            ]

            let fromBackend: [String: Any] = [
                "prompt": prompt
            ]

            let requestBody: [String: Any] = [
                "from_frontend": fromFrontend,
                "from_backend": fromBackend,
                "ckpt_name": parameters.baseModel,
                "negative_prompt": negativePrompt,
                "fine_edge": parameters.fineEdge ? "enable" : "disable",
                "grow_size": parameters.growSize,
                "edge_strength": parameters.edgeStrength,
                "color_strength": parameters.colorStrength,
                "inpaint_strength": parameters.inpaintStrength,
                "seed": parameters.seed,
                "steps": parameters.steps,
                "cfg": parameters.cfg,
                "sampler_name": parameters.samplerName,
                "scheduler": parameters.scheduler
            ]

            try Task.checkCancellation()

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = 300 // 5 minutes for generation
            request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

            let (data, response) = try await URLSession.shared.data(for: request)

            try Task.checkCancellation()

            guard let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode) else {
                throw APIError.invalidResponse
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let fromBackendResult = json["from_backend"] as? [String: Any],
                  let generatedBase64 = fromBackendResult["generated_image"] as? String else {
                throw APIError.decodingError
            }

            guard let image = decodeBase64Image(generatedBase64) else {
                throw APIError.decodingError
            }

            return image
        }

        currentTask = task
        return try await task.value
    }

    func cancelGeneration() {
        currentTask?.cancel()
        currentTask = nil
    }

    // MARK: - Image Helpers

    private func prepareImageData(_ image: UIImage) -> String {
        guard let pngData = image.pngData() else { return "" }
        let base64 = pngData.base64EncodedString()
        return "data:image/png;base64,\(base64)"
    }

    private func decodeBase64Image(_ base64String: String) -> UIImage? {
        var cleanBase64 = base64String
        if base64String.hasPrefix("data:image") {
            if let range = base64String.range(of: ",") {
                cleanBase64 = String(base64String[range.upperBound...])
            }
        }

        guard let data = Data(base64Encoded: cleanBase64) else { return nil }
        return UIImage(data: data)
    }

    private func renderTotalMask(_ strokes: [DrawingStroke], size: CGSize) -> String? {
        guard !strokes.isEmpty else { return nil }

        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            // Start with transparent background
            UIColor.clear.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            // Draw all strokes as white on transparent
            for stroke in strokes {
                let path = UIBezierPath()
                guard let first = stroke.points.first else { continue }

                path.move(to: first)
                for point in stroke.points.dropFirst() {
                    path.addLine(to: point)
                }

                path.lineWidth = stroke.brushSize
                path.lineCapStyle = .round
                path.lineJoinStyle = .round

                UIColor.white.setStroke()
                path.stroke()
            }
        }

        // Convert to PNG with alpha
        guard let pngData = image.pngData() else { return nil }
        let base64 = pngData.base64EncodedString()
        return "data:image/png;base64,\(base64)"
    }

    private func renderStrokeMask(_ strokes: [DrawingStroke], size: CGSize) -> String? {
        guard !strokes.isEmpty else { return nil }

        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            UIColor.clear.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            for stroke in strokes {
                let path = UIBezierPath()
                guard let first = stroke.points.first else { continue }

                path.move(to: first)
                for point in stroke.points.dropFirst() {
                    path.addLine(to: point)
                }

                path.lineWidth = stroke.brushSize
                path.lineCapStyle = .round
                path.lineJoinStyle = .round

                UIColor.white.setStroke()
                path.stroke()
            }
        }

        guard let pngData = image.pngData() else { return nil }
        let base64 = pngData.base64EncodedString()
        return "data:image/png;base64,\(base64)"
    }

    private func renderColorMask(_ strokes: [DrawingStroke], originalImage: UIImage) -> String? {
        guard !strokes.isEmpty else { return nil }

        let renderer = UIGraphicsImageRenderer(size: originalImage.size)
        let image = renderer.image { context in
            // Draw original image first
            originalImage.draw(at: .zero)

            // Draw colored strokes on top
            for stroke in strokes {
                let path = UIBezierPath()
                guard let first = stroke.points.first else { continue }

                path.move(to: first)
                for point in stroke.points.dropFirst() {
                    path.addLine(to: point)
                }

                path.lineWidth = stroke.brushSize
                path.lineCapStyle = .round
                path.lineJoinStyle = .round

                UIColor(stroke.color).setStroke()
                path.stroke()
            }
        }

        guard let pngData = image.pngData() else { return nil }
        let base64 = pngData.base64EncodedString()
        return "data:image/png;base64,\(base64)"
    }
}
