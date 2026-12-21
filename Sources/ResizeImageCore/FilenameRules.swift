import Foundation

public struct ExportNamingInput: Equatable, Sendable {
    public var originalFilename: String
    public var cropSlug: String?
    public var multiplier: Double?
    public var outputSize: PixelSize
    public var fileExtension: String

    public init(
        originalFilename: String,
        cropSlug: String?,
        multiplier: Double?,
        outputSize: PixelSize,
        fileExtension: String
    ) {
        self.originalFilename = originalFilename
        self.cropSlug = cropSlug
        self.multiplier = multiplier
        self.outputSize = outputSize
        self.fileExtension = fileExtension
    }
}

public enum DuplicatePolicy: String, CaseIterable, Identifiable, Codable, Sendable {
    case appendIndex
    case overwrite

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .appendIndex: return "自动追加序号"
        case .overwrite: return "覆盖原文件"
        }
    }
}

public enum FilenameRules {
    public static func stem(from filename: String) -> String {
        let url = URL(fileURLWithPath: filename)
        let ext = url.pathExtension
        if ext.isEmpty {
            return filename
        }
        return url.deletingPathExtension().lastPathComponent
    }

    public static func normalizedExtension(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased()
        switch trimmed {
        case "jpeg", "jpg":
            return "jpg"
        case "tif", "tiff":
            return "tiff"
        case "":
            return "jpg"
        default:
            return trimmed
        }
    }

    public static func batchPattern(
        cropSlug: String?,
        multiplier: Double?,
        outputSize: PixelSize,
        fileExtension: String
    ) -> String {
        BatchExport.filenamePattern(
            cropSlug: cropSlug,
            multiplier: multiplier,
            outputSize: outputSize,
            fileExtension: fileExtension
        )
    }

    public static func automaticFilename(_ input: ExportNamingInput) -> String {
        var parts = [stem(from: input.originalFilename)]
        if let slug = input.cropSlug, !slug.isEmpty {
            parts.append(slug)
        }
        if let multiplier = input.multiplier, abs(multiplier - 1) > 0.001 {
            parts.append(MultiplierFormat.token(multiplier))
        }
        parts.append("\(input.outputSize.width)x\(input.outputSize.height)")
        let ext = normalizedExtension(input.fileExtension)
        return parts.joined(separator: "_") + "." + ext
    }

    public static func applyingChip(
        currentStem: String,
        chip: FilenameChip,
        cropSlug: String?,
        multiplier: Double?,
        outputSize: PixelSize
    ) -> String {
        var stem = currentStem
        switch chip {
        case .multiplier:
            if let multiplier {
                let token = MultiplierFormat.token(multiplier)
                if !stem.contains(token) {
                    stem += "_\(token)"
                }
            }
        case .pixelSize:
            let token = "\(outputSize.width)x\(outputSize.height)"
            if !stem.contains(token) {
                stem += "_\(token)"
            }
        case .cropPreset:
            if let cropSlug, !cropSlug.isEmpty, !stem.contains(cropSlug) {
                stem += "_\(cropSlug)"
            }
        }
        return stem
    }

    public static func uniquedFilename(_ filename: String, existing: Set<String>) -> String {
        let loweredExisting = Set(existing.map { $0.lowercased() })
        if !loweredExisting.contains(filename.lowercased()) {
            return filename
        }
        let ext = (filename as NSString).pathExtension
        let stem = (filename as NSString).deletingPathExtension
        var index = 1
        while true {
            let candidate = ext.isEmpty ? "\(stem)-\(index)" : "\(stem)-\(index).\(ext)"
            if !loweredExisting.contains(candidate.lowercased()) {
                return candidate
            }
            index += 1
        }
    }

    public static func resolvedFilename(
        proposed: String,
        existing: Set<String>,
        policy: DuplicatePolicy
    ) -> String {
        switch policy {
        case .overwrite:
            return proposed
        case .appendIndex:
            return uniquedFilename(proposed, existing: existing)
        }
    }
}

public enum FilenameChip: String, CaseIterable, Identifiable, Sendable {
    case multiplier
    case pixelSize
    case cropPreset

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .multiplier: return "+ 倍率"
        case .pixelSize: return "+ 像素尺寸"
        case .cropPreset: return "+ 裁剪模板"
        }
    }
}
