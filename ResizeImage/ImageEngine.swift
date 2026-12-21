import AppKit
import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO
import ResizeImageCore
import UniformTypeIdentifiers

enum ImageEngineError: LocalizedError {
    case unreadable
    case processingFailed
    case unsupportedFormat(String)
    case cannotCreateDestination
    case writeFailed
    case webPUnavailable

    var errorDescription: String? {
        switch self {
        case .unreadable:
            return "无法读取这张图片。"
        case .processingFailed:
            return "图像处理失败。"
        case .unsupportedFormat(let format):
            return "当前系统不支持导出 \(format.uppercased())。"
        case .cannotCreateDestination:
            return "无法创建导出文件。"
        case .writeFailed:
            return "写入导出文件失败。"
        case .webPUnavailable:
            return "当前系统无法编码 WebP，请改用 JPG 或 PNG。"
        }
    }
}

struct LoadedBitmap {
    var url: URL
    var cgImage: CGImage
    var pixelSize: PixelSize
    var fileSize: Int64
    var originalExtension: String

    var nsImage: NSImage {
        NSImage(cgImage: cgImage, size: NSSize(width: pixelSize.width, height: pixelSize.height))
    }

    func thumbnail(maxSide: CGFloat = 72) -> NSImage {
        let longest = CGFloat(max(pixelSize.width, pixelSize.height))
        let scale = min(1, maxSide / max(longest, 1))
        let size = PixelSize(
            width: max(1, Int((CGFloat(pixelSize.width) * scale).rounded())),
            height: max(1, Int((CGFloat(pixelSize.height) * scale).rounded()))
        )
        let resized = ImageEngine.resize(cgImage, to: size, algorithm: .bilinear) ?? cgImage
        return NSImage(cgImage: resized, size: NSSize(width: size.width, height: size.height))
    }
}

enum ImageEngine {
    static let supportedExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "heic", "heif", "tif", "tiff", "gif"]
    static let supportedContentTypes: [UTType] = {
        var types: [UTType] = [.png, .jpeg, .webP, .heic, .tiff, .gif]
        if let heif = UTType("public.heif") {
            types.append(heif)
        }
        return types
    }()

    static func normalizeFileURL(_ url: URL) -> URL {
        guard url.isFileURL else { return url }
        if let filePathURL = (url as NSURL).filePathURL {
            return filePathURL.standardizedFileURL
        }
        return url.standardizedFileURL
    }

    static func isSupported(_ url: URL) -> Bool {
        let resolved = normalizeFileURL(url)
        guard resolved.isFileURL, !resolved.path.isEmpty else { return false }
        if (try? resolved.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
            return false
        }
        if supportedExtensions.contains(resolved.pathExtension.lowercased()) {
            return true
        }
        if let contentType = try? resolved.resourceValues(forKeys: [.contentTypeKey]).contentType {
            return supportedContentTypes.contains { contentType.conforms(to: $0) }
        }
        return false
    }

    static func load(url: URL) throws -> LoadedBitmap {
        let resolved = normalizeFileURL(url)
        let accessed = resolved.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                resolved.stopAccessingSecurityScopedResource()
            }
        }
        guard let source = CGImageSourceCreateWithURL(resolved as CFURL, nil) else {
            throw ImageEngineError.unreadable
        }
        let options: [CFString: Any] = [kCGImageSourceShouldCache: true]
        guard let raw = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary) else {
            throw ImageEngineError.unreadable
        }

        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let orientationValue = properties?[kCGImagePropertyOrientation] as? UInt32 ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: orientationValue) ?? .up
        let normalized = normalize(raw, orientation: orientation)

        let values = try resolved.resourceValues(forKeys: [.fileSizeKey])
        let fileSize = Int64(values.fileSize ?? 0)

        return LoadedBitmap(
            url: resolved,
            cgImage: normalized,
            pixelSize: PixelSize(width: normalized.width, height: normalized.height),
            fileSize: fileSize,
            originalExtension: resolved.pathExtension
        )
    }

    static func normalize(_ image: CGImage, orientation: CGImagePropertyOrientation) -> CGImage {
        guard orientation != .up else { return image }
        let ciImage = CIImage(cgImage: image).oriented(orientation)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        let extent = ciImage.extent.integral
        return context.createCGImage(ciImage, from: extent) ?? image
    }

    static func rotate(_ image: CGImage, quarterTurnsClockwise: Int) -> CGImage {
        let turns = ((quarterTurnsClockwise % 4) + 4) % 4
        switch turns {
        case 1:
            return normalize(image, orientation: .right)
        case 2:
            return normalize(image, orientation: .down)
        case 3:
            return normalize(image, orientation: .left)
        default:
            return image
        }
    }

    static func crop(_ image: CGImage, rect: CropRect) -> CGImage? {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = CGRect(
            x: rect.x.rounded(.down),
            y: rect.y.rounded(.down),
            width: max(1, rect.width.rounded()),
            height: max(1, rect.height.rounded())
        ).intersection(bounds)
        guard !crop.isNull, crop.width >= 1, crop.height >= 1 else { return nil }
        return image.cropping(to: crop)
    }

    static func resize(_ image: CGImage, to size: PixelSize, algorithm: ScalingAlgorithm) -> CGImage? {
        if image.width == size.width && image.height == size.height {
            return image
        }
        switch algorithm {
        case .lanczos:
            return resizeLanczos(image, to: size) ?? resizeContext(image, to: size, quality: .high)
        case .bicubic:
            return resizeContext(image, to: size, quality: .high)
        case .bilinear:
            return resizeContext(image, to: size, quality: .medium)
        }
    }

    static func process(
        source: CGImage,
        plan: ExportPlan,
        algorithm: ScalingAlgorithm
    ) throws -> CGImage {
        var image = rotate(source, quarterTurnsClockwise: plan.rotationQuarterTurnsClockwise)
        if plan.didCrop {
            guard let cropped = crop(image, rect: plan.cropRect) else {
                throw ImageEngineError.processingFailed
            }
            image = cropped
        }
        if image.width != plan.outputSize.width || image.height != plan.outputSize.height {
            guard let resized = resize(image, to: plan.outputSize, algorithm: algorithm) else {
                throw ImageEngineError.processingFailed
            }
            image = resized
        }
        return image
    }

    static func destinationType(for fileExtension: String) -> UTType {
        switch FilenameRules.normalizedExtension(fileExtension) {
        case "png": return .png
        case "heic", "heif": return .heic
        case "webp": return .webP
        case "tif", "tiff": return .tiff
        default: return .jpeg
        }
    }

    static func canWrite(_ type: UTType) -> Bool {
        let identifiers = CGImageDestinationCopyTypeIdentifiers() as? [String] ?? []
        return identifiers.contains(type.identifier)
    }

    static func write(
        image: CGImage,
        to url: URL,
        format: OutputFormat,
        quality: Double,
        originalExtension: String
    ) throws {
        let ext = format.resolvedExtension(originalExtension: originalExtension)
        let type = destinationType(for: ext)
        if type == .webP && !canWrite(.webP) {
            throw ImageEngineError.webPUnavailable
        }
        if !canWrite(type) {
            throw ImageEngineError.unsupportedFormat(ext)
        }
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil) else {
            throw ImageEngineError.cannotCreateDestination
        }
        var properties: [CFString: Any] = [:]
        if type == .jpeg || type == .heic || type == .webP {
            properties[kCGImageDestinationLossyCompressionQuality] = min(max(quality, 0.1), 1.0)
        }
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ImageEngineError.writeFailed
        }
    }

    private static func resizeLanczos(_ image: CGImage, to size: PixelSize) -> CGImage? {
        let ciImage = CIImage(cgImage: image)
        let scaleY = CGFloat(size.height) / ciImage.extent.height
        let scaleX = CGFloat(size.width) / ciImage.extent.width
        let filter = CIFilter.lanczosScaleTransform()
        filter.inputImage = ciImage
        filter.scale = Float(scaleY)
        filter.aspectRatio = Float(scaleX / scaleY)
        guard let output = filter.outputImage else { return nil }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        let target = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        let translated = output.transformed(by: CGAffineTransform(translationX: -output.extent.origin.x, y: -output.extent.origin.y))
        guard let scaled = context.createCGImage(translated, from: translated.extent) else { return nil }
        if scaled.width == size.width && scaled.height == size.height {
            return scaled
        }
        return resizeContext(scaled, to: size, quality: .high) ?? context.createCGImage(translated, from: target)
    }

    private static func resizeContext(
        _ image: CGImage,
        to size: PixelSize,
        quality: CGInterpolationQuality
    ) -> CGImage? {
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: size.width,
            height: size.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }
        context.interpolationQuality = quality
        context.draw(image, in: CGRect(x: 0, y: 0, width: size.width, height: size.height))
        return context.makeImage()
    }
}
