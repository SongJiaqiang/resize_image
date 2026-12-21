import AppKit
import Foundation
import ResizeImageCore
import SwiftUI
import UniformTypeIdentifiers

struct QueuedImage: Identifiable, Equatable {
    var id: URL { url }
    var url: URL
    var displayName: String
}

struct ExportToast: Equatable {
    var title: String
    var filename: String
    var sizeLabel: String
    var fileURL: URL
}

@MainActor
final class AppModel: ObservableObject {
    @Published var queue: [QueuedImage] = []
    @Published var currentIndex: Int = 0
    @Published var bitmap: LoadedBitmap?
    @Published var previewImage: NSImage?
    @Published var mode: EditorMode = .crop
    @Published var zoomFit: Bool = true
    @Published var inspectorFilter: InspectorFilter = .social
    @Published var selectedPresetID: String? = "ig-4x5"
    @Published var landscape: Bool = false
    @Published var freeform: Bool = false
    @Published var cropRect: CropRect = CropRect(x: 0, y: 0, width: 1, height: 1)
    @Published var cropOutputSize: PixelSize = PixelSize(width: 1080, height: 1350)
    @Published var rotationTurns: Int = 0
    @Published var resizeMultiplier: Double = 0.5
    @Published var resizeTarget: PixelSize = PixelSize(width: 2016, height: 1512)
    @Published var aspectLocked: Bool = true
    @Published var algorithm: ScalingAlgorithm = .lanczos
    @Published var outputFormat: OutputFormat = .original
    @Published var jpegQuality: Double = 0.9
    @Published var saveToOriginalFolder: Bool = true
    @Published var showCustomExport: Bool = false
    @Published var customFilenameStem: String = ""
    @Published var customDestination: URL?
    @Published var useCustomDestination: Bool = false
    @Published var duplicatePolicy: DuplicatePolicy = .appendIndex
    @Published var toast: ExportToast?
    @Published var errorMessage: String?
    @Published var isDropTargeted: Bool = false
    @Published var isExporting: Bool = false

    var hasImage: Bool { bitmap != nil }

    var currentURL: URL? { bitmap?.url }

    var workingPixelSize: PixelSize {
        guard let bitmap else { return PixelSize(width: 1, height: 1) }
        return rotationTurns % 2 == 0 ? bitmap.pixelSize : bitmap.pixelSize.swapped()
    }

    var selectedPreset: CropPreset? {
        guard let selectedPresetID, let preset = PresetCatalog.preset(id: selectedPresetID) else { return nil }
        return preset.oriented(landscape: landscape)
    }

    var lockedAspect: Double? {
        if mode == .resize {
            return aspectLocked ? workingCroppedSize.aspectRatio : nil
        }
        if freeform { return nil }
        if let selectedPreset {
            return selectedPreset.aspect.ratio
        }
        return cropRect.width / max(cropRect.height, 1)
    }

    var workingCroppedSize: PixelSize {
        if cropIsActive {
            return currentPlan.outputSizeForCropStage
        }
        return workingPixelSize
    }

    var cropIsActive: Bool {
        let full = CropRect.fullImage(workingPixelSize)
        return selectedPreset != nil
            || rotationTurns != 0
            || abs(cropRect.x - full.x) > 0.5
            || abs(cropRect.y - full.y) > 0.5
            || abs(cropRect.width - full.width) > 0.5
            || abs(cropRect.height - full.height) > 0.5
    }

    var currentPlan: ExportPlan {
        ExportPlan.make(
            sourceSize: bitmap?.pixelSize ?? PixelSize(width: 1, height: 1),
            cropRect: cropRect,
            rotationQuarterTurnsClockwise: rotationTurns,
            selectedPreset: selectedPreset,
            freeform: freeform,
            cropOutputSize: cropOutputSize,
            resizeMultiplier: mode == .resize ? resizeMultiplier : 1,
            mode: mode
        )
    }

    var automaticFilename: String {
        guard let bitmap else { return "未命名.jpg" }
        let ext = outputFormat.resolvedExtension(originalExtension: bitmap.originalExtension)
        return currentPlan.automaticFilename(originalFilename: bitmap.url.lastPathComponent, fileExtension: ext)
    }

    var fileInfoBadge: String {
        guard let bitmap else { return "" }
        return "\(bitmap.url.lastPathComponent)  ·  \(bitmap.pixelSize.width) × \(bitmap.pixelSize.height)  ·  \(FileSizeFormat.label(bytes: bitmap.fileSize))"
    }

    var sourceFolderLabel: String {
        guard let url = bitmap?.url.deletingLastPathComponent() else { return "原图目录" }
        return url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }

    var inferredOriginalFormat: OutputFormat {
        switch FilenameRules.normalizedExtension(bitmap?.originalExtension ?? "jpg") {
        case "png": return .png
        case "webp": return .webp
        case "heic", "heif": return .heic
        default: return .jpeg
        }
    }

    var cropPillText: String {
        let size = mode == .crop ? cropOutputSize : cropRect.pixelSize
        let ratio = selectedPreset?.ratioLabel ?? String(format: "%.2f:1", cropRect.width / max(cropRect.height, 1))
        if let preset = selectedPreset {
            return "裁剪区域  \(cropOutputSize.width) × \(cropOutputSize.height) px  ·  \(preset.ratioLabel) (\(preset.name))"
        }
        return "裁剪区域  \(size.width) × \(size.height) px  ·  \(ratio)"
    }

    var resizePillText: String {
        guard let bitmap else { return "" }
        let source = workingPixelSize
        let estimated = FileSizeFormat.estimateBytes(
            originalBytes: bitmap.fileSize,
            source: bitmap.pixelSize,
            target: resizeTarget,
            format: outputFormat == .original ? inferredOriginalFormat : outputFormat,
            quality: jpegQuality
        )
        return "原图  \(source.width) × \(source.height) px  (\(FileSizeFormat.label(bytes: bitmap.fileSize)))   →   目标  \(resizeTarget.width) × \(resizeTarget.height) px  (\(MultiplierFormat.token(resizeMultiplier))  ·  约 \(FileSizeFormat.label(bytes: estimated)))"
    }

    func openPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.png, .jpeg, .webP, .heic, .tiff, .gif]
        panel.prompt = "打开"
        if panel.runModal() == .OK {
            load(urls: panel.urls)
        }
    }

    func load(urls: [URL]) {
        let images = urls.filter { ImageEngine.isSupported($0) }
        guard !images.isEmpty else {
            errorMessage = "请拖入 PNG、JPG、WebP 或 HEIC 图片。"
            return
        }
        queue = images.map { QueuedImage(url: $0, displayName: $0.lastPathComponent) }
        currentIndex = 0
        loadCurrent()
    }

    func selectQueue(index: Int) {
        guard queue.indices.contains(index) else { return }
        currentIndex = index
        loadCurrent()
    }

    func loadCurrent() {
        guard queue.indices.contains(currentIndex) else { return }
        do {
            let loaded = try ImageEngine.load(url: queue[currentIndex].url)
            bitmap = loaded
            previewImage = loaded.nsImage
            resetForNewImage()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func resetForNewImage() {
        rotationTurns = 0
        mode = .crop
        zoomFit = true
        inspectorFilter = .social
        applyPreset(id: "ig-4x5")
        resizeMultiplier = 0.5
        aspectLocked = true
        refreshResizeTargetFromWorkingImage()
        jpegQuality = 0.9
        outputFormat = .original
        algorithm = .lanczos
    }

    func applyPreset(id: String) {
        selectedPresetID = id
        freeform = false
        guard let base = PresetCatalog.preset(id: id) else { return }
        landscape = base.pixelSize?.isLandscape ?? (base.aspect.ratio >= 1)
        refreshCropFromSelection()
    }

    func setLandscape(_ value: Bool) {
        landscape = value
        if selectedPresetID != nil {
            refreshCropFromSelection()
        } else if !freeform {
            let longSide = max(cropRect.width, cropRect.height)
            let shortSide = min(cropRect.width, cropRect.height)
            let aspect = landscape ? longSide / shortSide : shortSide / longSide
            cropRect = CropGeometry.largestCenteredCrop(image: workingPixelSize, aspect: aspect)
        }
    }

    private func refreshCropFromSelection() {
        guard let preset = selectedPreset else { return }
        if let size = preset.pixelSize {
            cropOutputSize = size
        }
        cropRect = CropGeometry.largestCenteredCrop(image: workingPixelSize, aspect: preset.aspect.ratio)
        if preset.pixelSize == nil {
            cropOutputSize = cropRect.pixelSize
        }
        refreshResizeTargetFromWorkingImage()
    }

    func setFreeform(_ value: Bool) {
        freeform = value
        if value {
            selectedPresetID = nil
            cropOutputSize = cropRect.pixelSize
        } else if selectedPresetID == nil {
            applyPreset(id: "ig-4x5")
        }
    }

    func updateCropRect(_ rect: CropRect) {
        cropRect = CropGeometry.clamped(rect, to: workingPixelSize)
        if freeform || selectedPreset?.pixelSize == nil {
            cropOutputSize = cropRect.pixelSize
        }
        refreshResizeTargetFromWorkingImage()
    }

    func setCropOutputWidth(_ width: Int) {
        var size = cropOutputSize
        size.width = max(1, width)
        if !freeform, let aspect = lockedAspect, aspect > 0 {
            size.height = max(1, Int((Double(size.width) / aspect).rounded()))
        }
        cropOutputSize = size
        if freeform {
            cropRect = CropGeometry.applyingPixelSize(size, to: cropRect, image: workingPixelSize, lockedAspect: lockedAspect)
        }
    }

    func setCropOutputHeight(_ height: Int) {
        var size = cropOutputSize
        size.height = max(1, height)
        if !freeform, let aspect = lockedAspect, aspect > 0 {
            size.width = max(1, Int((Double(size.height) * aspect).rounded()))
        }
        cropOutputSize = size
        if freeform {
            cropRect = CropGeometry.applyingPixelSize(size, to: cropRect, image: workingPixelSize, lockedAspect: lockedAspect)
        }
    }

    func rotate(clockwise: Bool) {
        if clockwise {
            let (rect, _) = CropGeometry.rotated90Clockwise(cropRect, image: workingPixelSize)
            rotationTurns = (rotationTurns + 1) % 4
            cropRect = rect
        } else {
            let (rect, _) = CropGeometry.rotated90CounterClockwise(cropRect, image: workingPixelSize)
            rotationTurns = (rotationTurns + 3) % 4
            cropRect = rect
        }
        if selectedPresetID != nil {
            landscape = cropRect.width >= cropRect.height
            if let size = selectedPreset?.pixelSize {
                cropOutputSize = size
            }
        } else if freeform {
            cropOutputSize = cropRect.pixelSize
        }
        refreshPreview()
        refreshResizeTargetFromWorkingImage()
    }

    func resetCurrentMode() {
        if mode == .crop {
            rotationTurns = 0
            refreshPreview()
            if let id = selectedPresetID {
                applyPreset(id: id)
            } else {
                cropRect = .fullImage(workingPixelSize)
                cropOutputSize = workingPixelSize
            }
        } else {
            resizeMultiplier = 1
            aspectLocked = true
            refreshResizeTargetFromWorkingImage()
        }
    }

    func toggleAspectLock() {
        if mode == .resize {
            aspectLocked.toggle()
        } else {
            setFreeform(!freeform)
        }
    }

    func applyMultiplier(_ value: Double) {
        resizeMultiplier = ResizeMath.clampMultiplier(value)
        let source = currentPlan.didCrop ? cropStageSize : workingPixelSize
        resizeTarget = ResizeMath.scaledSize(from: source, multiplier: resizeMultiplier)
    }

    func setResizeWidth(_ width: Int) {
        let source = currentPlan.didCrop ? cropStageSize : workingPixelSize
        var target = resizeTarget
        target.width = max(1, width)
        if aspectLocked {
            target.height = ResizeMath.lockedHeight(width: target.width, source: source)
        }
        resizeTarget = target
        resizeMultiplier = ResizeMath.clampMultiplier(ResizeMath.multiplier(from: source, to: target))
    }

    func setResizeHeight(_ height: Int) {
        let source = currentPlan.didCrop ? cropStageSize : workingPixelSize
        var target = resizeTarget
        target.height = max(1, height)
        if aspectLocked {
            target.width = ResizeMath.lockedWidth(height: target.height, source: source)
        }
        resizeTarget = target
        resizeMultiplier = ResizeMath.clampMultiplier(ResizeMath.multiplier(from: source, to: target))
    }

    func restoreOriginalSize() {
        resizeMultiplier = 1
        resizeTarget = currentPlan.didCrop ? cropStageSize : workingPixelSize
    }

    var cropStageSize: PixelSize {
        if let presetSize = selectedPreset?.pixelSize, cropIsActive {
            return presetSize
        }
        if cropIsActive {
            return freeform ? cropRect.pixelSize : cropOutputSize
        }
        return workingPixelSize
    }

    func refreshResizeTargetFromWorkingImage() {
        applyMultiplier(resizeMultiplier)
    }

    func refreshPreview() {
        guard let bitmap else { return }
        let rotated = ImageEngine.rotate(bitmap.cgImage, quarterTurnsClockwise: rotationTurns)
        previewImage = NSImage(cgImage: rotated, size: NSSize(width: rotated.width, height: rotated.height))
    }

    func prepareCustomExport() {
        customFilenameStem = (automaticFilename as NSString).deletingPathExtension
        customDestination = bitmap?.url.deletingLastPathComponent()
        useCustomDestination = false
        showCustomExport = true
    }

    func chooseCustomFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "选择"
        if panel.runModal() == .OK {
            customDestination = panel.url
            useCustomDestination = true
        }
    }

    func exportToOriginalFolder() {
        export(to: bitmap?.url.deletingLastPathComponent(), filename: automaticFilename, policy: .appendIndex)
    }

    func exportCustom() {
        let ext = outputFormat.resolvedExtension(originalExtension: bitmap?.originalExtension ?? "jpg")
        let filename = customFilenameStem.hasSuffix(".\(ext)") ? customFilenameStem : "\(customFilenameStem).\(ext)"
        let folder = useCustomDestination ? customDestination : bitmap?.url.deletingLastPathComponent()
        export(to: folder, filename: filename, policy: duplicatePolicy)
        showCustomExport = false
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private func export(to folder: URL?, filename: String, policy: DuplicatePolicy) {
        guard let bitmap, let folder else { return }
        isExporting = true
        defer { isExporting = false }
        do {
            let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            let resolved = FilenameRules.resolvedFilename(proposed: filename, existing: existing, policy: policy)
            let destination = folder.appendingPathComponent(resolved)
            let processed = try ImageEngine.process(
                source: bitmap.cgImage,
                plan: currentPlan,
                algorithm: algorithm
            )
            if policy == .overwrite, FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try ImageEngine.write(
                image: processed,
                to: destination,
                format: outputFormat,
                quality: jpegQuality,
                originalExtension: bitmap.originalExtension
            )
            let size = (try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            toast = ExportToast(
                title: folder.path == bitmap.url.deletingLastPathComponent().path ? "已导出至原图目录" : "已导出图片",
                filename: resolved,
                sizeLabel: FileSizeFormat.label(bytes: size),
                fileURL: destination
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

private extension ExportPlan {
    var outputSizeForCropStage: PixelSize {
        if didCrop {
            if let multiplier, didResize, multiplier != 0 {
                return PixelSize(
                    width: max(1, Int((Double(outputSize.width) / multiplier).rounded())),
                    height: max(1, Int((Double(outputSize.height) / multiplier).rounded()))
                )
            }
            return outputSize
        }
        return sourceSize
    }
}
