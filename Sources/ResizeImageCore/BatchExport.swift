import Foundation

public struct BatchExportItem: Equatable, Sendable {
    public var originalFilename: String
    public var mappedCrop: CropRect
    public var outputFilename: String

    public init(originalFilename: String, mappedCrop: CropRect, outputFilename: String) {
        self.originalFilename = originalFilename
        self.mappedCrop = mappedCrop
        self.outputFilename = outputFilename
    }
}

public enum BatchExport {
    public static func filenamePattern(
        cropSlug: String?,
        multiplier: Double?,
        outputSize: PixelSize,
        fileExtension: String
    ) -> String {
        var parts = ["{原名}"]
        if let cropSlug, !cropSlug.isEmpty {
            parts.append(cropSlug)
        }
        if let multiplier, abs(multiplier - 1) > 0.001 {
            parts.append(MultiplierFormat.token(multiplier))
        }
        parts.append("\(outputSize.width)x\(outputSize.height)")
        return parts.joined(separator: "_") + "." + FilenameRules.normalizedExtension(fileExtension)
    }

    public static func makeItems(
        filenames: [String],
        imageSizes: [PixelSize],
        sharedCrop: CropRect,
        cropSlug: String?,
        multiplier: Double?,
        outputSize: PixelSize,
        fileExtension: String
    ) -> [BatchExportItem] {
        let canvas = StackCropMath.canvasSize(for: imageSizes)
        return zip(filenames, imageSizes).map { filename, size in
            let mapped = StackCropMath.mapSharedCrop(sharedCrop, image: size, canvas: canvas)
            let output = FilenameRules.automaticFilename(
                ExportNamingInput(
                    originalFilename: filename,
                    cropSlug: cropSlug,
                    multiplier: multiplier,
                    outputSize: outputSize,
                    fileExtension: fileExtension
                )
            )
            return BatchExportItem(
                originalFilename: filename,
                mappedCrop: mapped,
                outputFilename: output
            )
        }
    }
}
