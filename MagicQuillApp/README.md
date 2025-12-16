# MagicQuill iOS App

An intelligent interactive image editing iOS app based on [MagicQuill](https://magicquill.art/) (CVPR 2025).

## Features

### 1. Canvas (The Viewport)
- **Image Display**: Displays the source image with high quality rendering
- **Layered Painting**: Paint semi-transparent masks on top of the image
- **Zoom & Pan**: Pinch-to-zoom and two-finger drag for precise editing

### 2. Brush Toolbar
Switch between three powerful editing modes:

- **Add Brush** (Green): Draw areas where you want to generate new content
- **Subtract Brush** (Red): Draw areas to remove/inpaint with background
- **Color Brush** (Blue): Draw areas to recolor while preserving texture

Additional brush settings:
- **Size Slider**: Adjust stroke width (5-100px)
- **Color Picker**: Choose target color (Color Brush mode only)
- **Visibility Toggle**: Show/hide brush strokes

### 3. Draw & Guess Intelligence Center
- **Magic Wand Toggle**: Enable/disable AI auto-guessing
- **Prompt Input Field**:
  - Auto-fills with AI suggestions as you draw
  - Manually edit to override AI guesses
- **Negative Prompt**: Tell the AI what NOT to generate

### 4. Action Controls
- **Undo/Redo**: Correct brush strokes with unlimited history
- **Clear Strokes**: Remove all drawings at once
- **Run/Generate**: Send to backend for AI processing
- **Cancel**: Stop ongoing generation
- **Accept/Discard**: Keep or reject generated results

### 5. Parameter Settings
Fine-tune your generation with these controls:

| Parameter | Range | Description |
|-----------|-------|-------------|
| Grow Size | 0-100 | Expand mask beyond brush strokes |
| Edge Strength | 0-5 | How strictly AI follows brush shape |
| Color Strength | 0-5 | Intensity of color application |
| Inpaint Strength | 0-5 | How much to modify masked area |
| Seed | -1 or positive | -1 for random, or specific seed |
| Steps | 1-50 | Number of diffusion steps |
| CFG Scale | 0-20 | Classifier-free guidance scale |
| Sampler | Various | Diffusion sampling method |
| Scheduler | Various | Noise scheduling method |
| Base Model | 5 options | Choose the generation model |
| Resolution | 256-2048 | Output image resolution |

## Requirements

- iOS 17.0+
- iPhone or iPad
- MagicQuill backend server running

## Installation

### Option 1: Xcode Project
1. Open `MagicQuillApp.xcodeproj` in Xcode 15+
2. Select your development team in Signing & Capabilities
3. Build and run on your device or simulator

### Option 2: Swift Package Manager
The project also includes a `Package.swift` for SPM integration.

## Server Configuration

Before using the app, ensure your MagicQuill server is running:

1. Follow the [MagicQuill setup guide](../README.md)
2. Start the server: `python gradio_run.py`
3. In the iOS app, go to Settings and enter your server URL (default: `http://127.0.0.1:7860`)

**Note**: For testing on a physical device, use your computer's local IP address instead of `127.0.0.1`.

## Usage

1. **Select an Image**: Tap the + button to choose from your photo library
2. **Choose a Brush Mode**: Select Add, Subtract, or Color brush
3. **Draw on the Canvas**: Paint the areas you want to edit
4. **Enter/Edit Prompt**: The AI will suggest a prompt, or enter your own
5. **Adjust Parameters** (optional): Fine-tune settings in the Settings sheet
6. **Generate**: Tap the Run button to process
7. **Accept or Discard**: Keep the result or try again

## Architecture

```
MagicQuillApp/
├── MagicQuillApp.swift       # App entry point
├── ContentView.swift         # Main layout composition
├── Models/
│   └── AppState.swift        # Global state management
├── Views/
│   ├── Canvas/
│   │   └── CanvasView.swift  # Zoomable drawing canvas
│   ├── Toolbar/
│   │   ├── BrushToolbar.swift # Brush mode & settings
│   │   └── TopToolbar.swift   # Undo/redo & actions
│   ├── Prompt/
│   │   └── PromptInputView.swift # AI prompt input
│   ├── Settings/
│   │   └── SettingsSheet.swift   # Parameter controls
│   └── ImagePicker/
│       └── ImagePickerView.swift # Photo selection & export
├── Services/
│   └── APIService.swift      # Backend communication
└── Utilities/
    └── HapticManager.swift   # Haptic feedback
```

## Haptic Feedback

The app provides tactile feedback for:
- Brush mode selection
- AI prompt updates
- Generation completion/errors
- Undo/redo actions
- Button interactions

## Privacy

The app requires the following permissions:
- **Photo Library**: To select images for editing
- **Photo Library (Write)**: To save edited images

## License

This iOS app is part of the MagicQuill project, licensed under CC BY-NC 4.0.

## Acknowledgements

- [MagicQuill](https://github.com/magic-quill/MagicQuill) - The core AI editing system
- [SwiftUI](https://developer.apple.com/xcode/swiftui/) - Apple's declarative UI framework
