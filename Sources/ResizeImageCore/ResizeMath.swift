import Foundation

public enum ScalingAlgorithm: String, CaseIterable, Identifiable, Codable, Sendable {
    case lanczos
    case bicubic
    case bilinear

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .lanczos: return "Lanczos (高质量)"
        case .bicubic: return "Bicubic"
        case .bilinear: return "Bilinear"
        }
    }
}

public enum OutputFormat: String, CaseIterable, Identifiable, Codable, Sendable {
    case original
    case jpeg
    case png
    case webp
    case heic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .original: return "原格式"
        case .jpeg: return "JPG"
        case .png: return "PNG"
        case .webp: return "WebP"
        case .heic: return "HEIC"
        }
    }

    public func resolvedExtension(originalExtension: String) -> String {
        switch self {
        case .original:
            return FilenameRules.normalizedExtension(originalExtension)
        case .jpeg:
            return "jpg"
        case .png:
            return "png"
        case .webp:
            return "webp"
        case .heic:
            return "heic"
        }
    }
}

public enum ResizeMath {
    public static let minimumMultiplier: Double = 0.10
    public static let maximumMultiplier: Double = 2.00

    public static func clampMultiplier(_ value: Double) -> Double {
        min(max(value, minimumMultiplier), maximumMultiplier)
    }

    public static func scaledSize(from source: PixelSize, multiplier: Double) -> PixelSize {
        let clamped = clampMultiplier(multiplier)
        return PixelSize(
            width: max(1, Int((Double(source.width) * clamped).rounded())),
            height: max(1, Int((Double(source.height) * clamped).rounded()))
        )
    }

    public static func multiplier(from source: PixelSize, to target: PixelSize) -> Double {
        guard source.width > 0 else { return 1 }
        return Double(target.width) / Double(source.width)
    }

    public static func lockedHeight(width: Int, source: PixelSize) -> Int {
        guard source.width > 0 else { return max(1, width) }
        let ratio = Double(source.height) / Double(source.width)
        return max(1, Int((Double(width) * ratio).rounded()))
    }

    public static func lockedWidth(height: Int, source: PixelSize) -> Int {
        guard source.height > 0 else { return max(1, height) }
        let ratio = Double(source.width) / Double(source.height)
        return max(1, Int((Double(height) * ratio).rounded()))
    }

    public static func percentLabel(_ multiplier: Double) -> String {
        "\(Int((clampMultiplier(multiplier) * 100).rounded()))%"
    }
}

public enum MultiplierFormat {
    public static func token(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.001 {
            return "\(Int(value.rounded()))x"
        }
        return "\(trimmed(value))x"
    }

    public static func trimmed(_ value: Double) -> String {
        if abs(value - value.rounded()) < 0.001 {
            return String(Int(value.rounded()))
        }
        let formatted = String(format: "%.2f", value)
        if formatted.hasSuffix("0") {
            return String(format: "%.1f", value)
        }
        return formatted
    }
}

public enum FileSizeFormat {
    public static func label(bytes: Int64) -> String {
        let value = Double(max(0, bytes))
        if value < 1024 {
            return "\(Int(value)) B"
        }
        if value < 1024 * 1024 {
            return String(format: "%.1f KB", value / 1024)
        }
        return String(format: "%.1f MB", value / (1024 * 1024))
    }

    public static func estimateBytes(
        originalBytes: Int64,
        source: PixelSize,
        target: PixelSize,
        format: OutputFormat,
        quality: Double
    ) -> Int64 {
        let pixelRatio = Double(target.pixelCount) / Double(max(1, source.pixelCount))
        var factor = pixelRatio
        switch format {
        case .png:
            factor *= 1.35
        case .jpeg, .original, .heic, .webp:
            let q = min(max(quality, 0.1), 1.0)
            factor *= (0.35 + 0.65 * q) / 0.935
        }
        return max(1, Int64((Double(originalBytes) * factor).rounded()))
    }

    public static func changeSummary(from original: Int64, to estimated: Int64) -> String {
        let delta = Double(estimated - original) / Double(max(1, original))
        let percent = Int((delta * 100).rounded())
        let sign = percent > 0 ? "+" : ""
        return "\(label(bytes: original)) → \(label(bytes: estimated)) (\(sign)\(percent)%)"
    }
}
