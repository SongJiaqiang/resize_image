import Foundation

public enum EditorMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case crop
    case resize

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .crop: return "裁剪"
        case .resize: return "像素缩放"
        }
    }
}

public struct ExportPlan: Equatable, Sendable {
    public var sourceSize: PixelSize
    public var cropRect: CropRect
    public var rotationQuarterTurnsClockwise: Int
    public var croppedPixelSize: PixelSize
    public var outputSize: PixelSize
    public var cropSlug: String?
    public var didCrop: Bool
    public var didResize: Bool
    public var multiplier: Double?

    public init(
        sourceSize: PixelSize,
        cropRect: CropRect,
        rotationQuarterTurnsClockwise: Int,
        croppedPixelSize: PixelSize,
        outputSize: PixelSize,
        cropSlug: String?,
        didCrop: Bool,
        didResize: Bool,
        multiplier: Double?
    ) {
        self.sourceSize = sourceSize
        self.cropRect = cropRect
        self.rotationQuarterTurnsClockwise = ((rotationQuarterTurnsClockwise % 4) + 4) % 4
        self.croppedPixelSize = croppedPixelSize
        self.outputSize = outputSize
        self.cropSlug = cropSlug
        self.didCrop = didCrop
        self.didResize = didResize
        self.multiplier = multiplier
    }

    /// Builds an export plan.
    /// Crop-mode preset scaling (for example 4:5 → 1080×1350) is treated as part of the crop,
    /// so the filename stays `stem_slug_1080x1350.ext` unless a later resize multiplier is applied.
    public static func make(
        sourceSize: PixelSize,
        cropRect: CropRect,
        rotationQuarterTurnsClockwise: Int,
        selectedPreset: CropPreset?,
        freeform: Bool,
        cropOutputSize: PixelSize,
        resizeMultiplier: Double,
        mode: EditorMode
    ) -> ExportPlan {
        let turns = ((rotationQuarterTurnsClockwise % 4) + 4) % 4
        let rotatedSize = turns % 2 == 0 ? sourceSize : sourceSize.swapped()
        let full = CropRect.fullImage(rotatedSize)
        let cropChanged =
            abs(cropRect.x - full.x) > 0.5
            || abs(cropRect.y - full.y) > 0.5
            || abs(cropRect.width - full.width) > 0.5
            || abs(cropRect.height - full.height) > 0.5
            || selectedPreset != nil
            || turns != 0

        let croppedPixels = cropChanged ? cropRect.pixelSize : rotatedSize
        let cropExportSize: PixelSize
        if cropChanged {
            if let presetSize = selectedPreset?.pixelSize {
                cropExportSize = presetSize
            } else if freeform {
                cropExportSize = croppedPixels
            } else {
                cropExportSize = cropOutputSize
            }
        } else {
            cropExportSize = rotatedSize
        }

        let slug: String? = cropChanged ? (selectedPreset?.slug ?? "free") : nil
        let clampedMultiplier = ResizeMath.clampMultiplier(resizeMultiplier)

        if mode == .crop || abs(clampedMultiplier - 1) < 0.001 {
            return ExportPlan(
                sourceSize: sourceSize,
                cropRect: cropChanged ? cropRect : full,
                rotationQuarterTurnsClockwise: turns,
                croppedPixelSize: croppedPixels,
                outputSize: cropExportSize,
                cropSlug: slug,
                didCrop: cropChanged,
                didResize: false,
                multiplier: nil
            )
        }

        let output = ResizeMath.scaledSize(from: cropExportSize, multiplier: clampedMultiplier)
        return ExportPlan(
            sourceSize: sourceSize,
            cropRect: cropChanged ? cropRect : full,
            rotationQuarterTurnsClockwise: turns,
            croppedPixelSize: croppedPixels,
            outputSize: output,
            cropSlug: slug,
            didCrop: cropChanged,
            didResize: true,
            multiplier: clampedMultiplier
        )
    }

    public func automaticFilename(originalFilename: String, fileExtension: String) -> String {
        FilenameRules.automaticFilename(
            ExportNamingInput(
                originalFilename: originalFilename,
                cropSlug: didCrop ? cropSlug : nil,
                multiplier: didResize ? multiplier : nil,
                outputSize: outputSize,
                fileExtension: fileExtension
            )
        )
    }
}
