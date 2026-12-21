import AppKit
import Foundation
import ResizeImageCore
import SwiftUI
import UniformTypeIdentifiers

struct AssetItem: Identifiable, Equatable {
    var id: String { url.standardizedFileURL.path }
    var url: URL
    var displayName: String
    var pixelSize: PixelSize
    var fileSize: Int64
    var originalExtension: String
    var thumbnail: NSImage
    var bitmap: LoadedBitmap

    static func == (lhs: AssetItem, rhs: AssetItem) -> Bool {
        lhs.id == rhs.id
    }
}

struct StackedPreview: Identifiable {
    var id: String
    var image: NSImage
    var size: PixelSize
}

struct ExportToast: Equatable {
    var title: String
    var filename: String
    var sizeLabel: String
    var fileURL: URL
}

@MainActor
final class AppModel: ObservableObject {
    @Published var assets: [AssetItem] = []
    @Published var selection = AssetSelection()
    @Published var focusedID: String?
    @Published var bitmap: LoadedBitmap?
    @Published var previewImage: NSImage?
    static let minZoomScale: Double = 0.1
    static let maxZoomScale: Double = 8.0

    @Published var stackedPreviews: [StackedPreview] = []
    @Published var mode: EditorMode = .crop
    @Published var zoomFit: Bool = true
    @Published var zoomScale: Double = 1.0
    @Published var fitScale: Double = 1.0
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
    @Published var exportProgressText: String?
    @Published var sidebarExpanded: Bool = true
    @Published var sidebarWidth: CGFloat = Theme.sidebarDefaultWidth

    var hasImage: Bool { !assets.isEmpty && (bitmap != nil || isBatch) }

    var effectiveZoomScale: Double {
        zoomFit ? fitScale : zoomScale
    }

    var zoomPercentLabel: String {
        "\(Int((effectiveZoomScale * 100).rounded()))%"
    }

    var canZoomIn: Bool {
        effectiveZoomScale < Self.maxZoomScale - 0.001
    }

    var canZoomOut: Bool {
        effectiveZoomScale > Self.minZoomScale + 0.001
    }

    var isBatch: Bool { selection.isBatch }

    var selectedCount: Int { selection.selectedCount }

    var selectedAssets: [AssetItem] {
        selection.selectedInOrder.compactMap { id in assets.first { $0.id == id } }
    }

    var focusedAsset: AssetItem? {
        if let focusedID, let asset = assets.first(where: { $0.id == focusedID }) {
            return asset
        }
        return selectedAssets.first ?? assets.first
    }

    var currentURL: URL? { focusedAsset?.url }

    var workingPixelSize: PixelSize {
        guard let asset = focusedAsset else { return PixelSize(width: 1, height: 1) }
        return rotatedSize(for: asset)
    }

    var cropCanvasSize: PixelSize {
        if isBatch {
            return StackCropMath.canvasSize(for: selectedAssets.map { rotatedSize(for: $0) })
        }
        return workingPixelSize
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
        return cropCanvasSize
    }

    var cropIsActive: Bool {
        let full = CropRect.fullImage(cropCanvasSize)
        return selectedPreset != nil
            || rotationTurns != 0
            || abs(cropRect.x - full.x) > 0.5
            || abs(cropRect.y - full.y) > 0.5
            || abs(cropRect.width - full.width) > 0.5
            || abs(cropRect.height - full.height) > 0.5
    }

    var currentPlan: ExportPlan {
        plan(for: focusedAsset)
    }

    var automaticFilename: String {
        if isBatch {
            let ext = outputFormat.resolvedExtension(originalExtension: focusedAsset?.originalExtension ?? "jpg")
            return FilenameRules.batchPattern(
                cropSlug: currentPlan.didCrop ? currentPlan.cropSlug : nil,
                multiplier: currentPlan.didResize ? currentPlan.multiplier : nil,
                outputSize: currentPlan.outputSize,
                fileExtension: ext
            )
        }
        guard let asset = focusedAsset else { return "未命名.jpg" }
        let ext = outputFormat.resolvedExtension(originalExtension: asset.originalExtension)
        return plan(for: asset).automaticFilename(originalFilename: asset.displayName, fileExtension: ext)
    }

    var fileInfoBadge: String {
        if assets.isEmpty { return "" }
        if isBatch {
            return "已选 \(selectedCount) / \(assets.count) 张  ·  叠放 60%"
        }
        guard let asset = focusedAsset else { return "已导入 \(assets.count) 张" }
        return "\(asset.displayName)  ·  \(asset.pixelSize.width) × \(asset.pixelSize.height)  ·  \(FileSizeFormat.label(bytes: asset.fileSize))"
    }

    var sourceFolderLabel: String {
        if isBatch {
            return "共 \(selectedCount) 张待导出"
        }
        guard let url = focusedAsset?.url.deletingLastPathComponent() else { return "原图目录" }
        return url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~")
    }

    var exportButtonTitle: String {
        if isBatch {
            return "一键导出 \(selectedCount) 张到原图位置  ⌘E"
        }
        return "一键导出到原图位置  ⌘E"
    }

    var inferredOriginalFormat: OutputFormat {
        switch FilenameRules.normalizedExtension(focusedAsset?.originalExtension ?? "jpg") {
        case "png": return .png
        case "webp": return .webp
        case "heic", "heif": return .heic
        default: return .jpeg
        }
    }

    var cropPillText: String {
        let size = mode == .crop ? cropOutputSize : cropRect.pixelSize
        let ratio = selectedPreset?.ratioLabel ?? String(format: "%.2f:1", cropRect.width / max(cropRect.height, 1))
        let base: String
        if let preset = selectedPreset {
            base = "裁剪区域  \(cropOutputSize.width) × \(cropOutputSize.height) px  ·  \(preset.ratioLabel) (\(preset.name))"
        } else {
            base = "裁剪区域  \(size.width) × \(size.height) px  ·  \(ratio)"
        }
        if isBatch {
            return "\(base)    叠放 \(selectedCount) 张 · 60%"
        }
        return base
    }

    var resizePillText: String {
        guard let asset = focusedAsset else { return "" }
        let source = cropCanvasSize
        let estimated = FileSizeFormat.estimateBytes(
            originalBytes: asset.fileSize,
            source: asset.pixelSize,
            target: resizeTarget,
            format: outputFormat == .original ? inferredOriginalFormat : outputFormat,
            quality: jpegQuality
        )
        let base = "原图  \(source.width) × \(source.height) px  (\(FileSizeFormat.label(bytes: asset.fileSize)))   →   目标  \(resizeTarget.width) × \(resizeTarget.height) px  (\(MultiplierFormat.token(resizeMultiplier))  ·  约 \(FileSizeFormat.label(bytes: estimated)))"
        if isBatch {
            return "\(base)    叠放 \(selectedCount) 张 · 60%"
        }
        return base
    }

    func toggleSidebar() {
        withAnimation(.easeInOut(duration: 0.2)) {
            sidebarExpanded.toggle()
        }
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
        var seen = Set<URL>()
        let images = urls
            .map(ImageEngine.normalizeFileURL)
            .filter { ImageEngine.isSupported($0) }
            .filter { seen.insert($0).inserted }
        guard !images.isEmpty else {
            errorMessage = "请拖入 PNG、JPG、WebP 或 HEIC 图片。"
            return
        }

        let wasEmpty = assets.isEmpty
        var addedIDs: [String] = []
        for url in images {
            let standardized = url.standardizedFileURL
            if assets.contains(where: { $0.url.standardizedFileURL == standardized }) {
                continue
            }
            do {
                let loaded = try ImageEngine.load(url: standardized)
                let item = AssetItem(
                    url: standardized,
                    displayName: standardized.lastPathComponent,
                    pixelSize: loaded.pixelSize,
                    fileSize: loaded.fileSize,
                    originalExtension: loaded.originalExtension,
                    thumbnail: loaded.thumbnail(),
                    bitmap: loaded
                )
                assets.append(item)
                addedIDs.append(item.id)
            } catch {
                errorMessage = error.localizedDescription
            }
        }

        guard !addedIDs.isEmpty else { return }
        selection.replaceLibrary(assets.map(\.id), selectingAll: false)
        selection.append(addedIDs, selectNew: true)
        if wasEmpty {
            resetForNewImage()
        }
        focusedID = addedIDs.first
        refreshFocusedBitmap()
        syncCropSpace(resetCrop: true)
        errorMessage = nil
    }

    func focusAsset(_ id: String) {
        focusedID = id
        refreshFocusedBitmap()
        if !isBatch {
            syncCropSpace(resetCrop: false)
        }
    }

    func toggleSelection(_ id: String) {
        selection.toggle(id)
        if selection.selectedIDs.isEmpty {
            selection.toggle(id)
        }
        if !selection.selectedIDs.contains(focusedID ?? "") {
            focusedID = selection.selectedInOrder.first
        }
        refreshFocusedBitmap()
        syncCropSpace(resetCrop: true)
    }

    func selectAllAssets() {
        selection.selectAll()
        refreshFocusedBitmap()
        syncCropSpace(resetCrop: true)
    }

    func invertSelection() {
        selection.invert()
        if selection.selectedIDs.isEmpty, let first = assets.first {
            selection.toggle(first.id)
        }
        focusedID = selection.selectedInOrder.first ?? focusedID
        refreshFocusedBitmap()
        syncCropSpace(resetCrop: true)
    }

    func clearLibrary() {
        assets.removeAll()
        selection.clear()
        focusedID = nil
        bitmap = nil
        previewImage = nil
        stackedPreviews = []
    }

    func removeAsset(_ id: String) {
        assets.removeAll { $0.id == id }
        selection.remove(id)
        selection.replaceLibrary(assets.map(\.id), selectingAll: false)
        if focusedID == id {
            focusedID = selection.selectedInOrder.first ?? assets.first?.id
        }
        if assets.isEmpty {
            clearLibrary()
            return
        }
        if selection.selectedIDs.isEmpty, let first = assets.first {
            selection.toggle(first.id)
            focusedID = first.id
        }
        refreshFocusedBitmap()
        syncCropSpace(resetCrop: true)
    }

    func resetForNewImage() {
        rotationTurns = 0
        mode = .crop
        zoomFit = true
        zoomScale = 1.0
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
            cropRect = CropGeometry.largestCenteredCrop(image: cropCanvasSize, aspect: aspect)
        }
    }

    private func refreshCropFromSelection() {
        guard let preset = selectedPreset else { return }
        if let size = preset.pixelSize {
            cropOutputSize = size
        }
        cropRect = CropGeometry.largestCenteredCrop(image: cropCanvasSize, aspect: preset.aspect.ratio)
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
        cropRect = CropGeometry.clamped(rect, to: cropCanvasSize)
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
            cropRect = CropGeometry.applyingPixelSize(size, to: cropRect, image: cropCanvasSize, lockedAspect: lockedAspect)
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
            cropRect = CropGeometry.applyingPixelSize(size, to: cropRect, image: cropCanvasSize, lockedAspect: lockedAspect)
        }
    }

    func rotate(clockwise: Bool) {
        if clockwise {
            let (rect, _) = CropGeometry.rotated90Clockwise(cropRect, image: cropCanvasSize)
            rotationTurns = (rotationTurns + 1) % 4
            cropRect = rect
        } else {
            let (rect, _) = CropGeometry.rotated90CounterClockwise(cropRect, image: cropCanvasSize)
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
                cropRect = .fullImage(cropCanvasSize)
                cropOutputSize = cropCanvasSize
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

    func setZoomFit() {
        zoomFit = true
    }

    func setZoomActualSize() {
        setZoomScale(1.0)
    }

    func setZoomScale(_ scale: Double) {
        zoomFit = false
        zoomScale = min(max(scale, Self.minZoomScale), Self.maxZoomScale)
    }

    func zoomBy(factor: Double) {
        guard factor.isFinite, factor > 0 else { return }
        setZoomScale(effectiveZoomScale * factor)
    }

    func zoomIn() {
        zoomBy(factor: 1.25)
    }

    func zoomOut() {
        zoomBy(factor: 0.8)
    }

    func updateFitScale(_ scale: Double) {
        guard scale.isFinite, scale > 0 else { return }
        if abs(fitScale - scale) > 0.0005 {
            fitScale = scale
        }
    }

    func applyMultiplier(_ value: Double) {
        resizeMultiplier = ResizeMath.clampMultiplier(value)
        let source = currentPlan.didCrop ? cropStageSize : cropCanvasSize
        resizeTarget = ResizeMath.scaledSize(from: source, multiplier: resizeMultiplier)
    }

    func setResizeWidth(_ width: Int) {
        let source = currentPlan.didCrop ? cropStageSize : cropCanvasSize
        var target = resizeTarget
        target.width = max(1, width)
        if aspectLocked {
            target.height = ResizeMath.lockedHeight(width: target.width, source: source)
        }
        resizeTarget = target
        resizeMultiplier = ResizeMath.clampMultiplier(ResizeMath.multiplier(from: source, to: target))
    }

    func setResizeHeight(_ height: Int) {
        let source = currentPlan.didCrop ? cropStageSize : cropCanvasSize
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
        resizeTarget = currentPlan.didCrop ? cropStageSize : cropCanvasSize
    }

    var cropStageSize: PixelSize {
        if let presetSize = selectedPreset?.pixelSize, cropIsActive {
            return presetSize
        }
        if cropIsActive {
            return freeform ? cropRect.pixelSize : cropOutputSize
        }
        return cropCanvasSize
    }

    func refreshResizeTargetFromWorkingImage() {
        applyMultiplier(resizeMultiplier)
    }

    func refreshPreview() {
        refreshFocusedBitmap()
        refreshPreviewImagesOnly()
    }

    func prepareCustomExport() {
        customFilenameStem = isBatch
            ? FilenameRules.stem(from: focusedAsset?.displayName ?? "export")
            : (automaticFilename as NSString).deletingPathExtension
        customDestination = focusedAsset?.url.deletingLastPathComponent()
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
        if isBatch {
            exportBatch(toCustomFolder: nil, policy: .appendIndex, customStem: nil)
        } else {
            exportSingle(
                asset: focusedAsset,
                folder: focusedAsset?.url.deletingLastPathComponent(),
                filename: automaticFilename,
                policy: .appendIndex
            )
        }
    }

    func exportCustom() {
        if isBatch {
            exportBatch(
                toCustomFolder: useCustomDestination ? customDestination : nil,
                policy: duplicatePolicy,
                customStem: customFilenameStem
            )
        } else {
            let ext = outputFormat.resolvedExtension(originalExtension: focusedAsset?.originalExtension ?? "jpg")
            let filename = customFilenameStem.hasSuffix(".\(ext)") ? customFilenameStem : "\(customFilenameStem).\(ext)"
            let folder = useCustomDestination ? customDestination : focusedAsset?.url.deletingLastPathComponent()
            exportSingle(asset: focusedAsset, folder: folder, filename: filename, policy: duplicatePolicy)
        }
        showCustomExport = false
    }

    func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    func plan(for asset: AssetItem?) -> ExportPlan {
        guard let asset else {
            return ExportPlan.make(
                sourceSize: PixelSize(width: 1, height: 1),
                cropRect: cropRect,
                rotationQuarterTurnsClockwise: rotationTurns,
                selectedPreset: selectedPreset,
                freeform: freeform,
                cropOutputSize: cropOutputSize,
                resizeMultiplier: mode == .resize ? resizeMultiplier : 1,
                mode: mode
            )
        }
        let working = rotatedSize(for: asset)
        let mappedCrop: CropRect
        if isBatch {
            mappedCrop = StackCropMath.mapSharedCrop(cropRect, image: working, canvas: cropCanvasSize)
        } else {
            mappedCrop = cropRect
        }
        return ExportPlan.make(
            sourceSize: asset.pixelSize,
            cropRect: mappedCrop,
            rotationQuarterTurnsClockwise: rotationTurns,
            selectedPreset: selectedPreset,
            freeform: freeform,
            cropOutputSize: cropOutputSize,
            resizeMultiplier: mode == .resize ? resizeMultiplier : 1,
            mode: mode
        )
    }

    private func rotatedSize(for asset: AssetItem) -> PixelSize {
        rotationTurns % 2 == 0 ? asset.pixelSize : asset.pixelSize.swapped()
    }

    private func refreshFocusedBitmap() {
        bitmap = focusedAsset?.bitmap
        refreshPreviewImagesOnly()
    }

    private func refreshPreviewImagesOnly() {
        stackedPreviews = selectedAssets.map { asset in
            let rotated = ImageEngine.rotate(asset.bitmap.cgImage, quarterTurnsClockwise: rotationTurns)
            let image = NSImage(cgImage: rotated, size: NSSize(width: rotated.width, height: rotated.height))
            return StackedPreview(
                id: asset.id,
                image: image,
                size: PixelSize(width: rotated.width, height: rotated.height)
            )
        }
        if let focused = focusedAsset {
            let rotated = ImageEngine.rotate(focused.bitmap.cgImage, quarterTurnsClockwise: rotationTurns)
            previewImage = NSImage(cgImage: rotated, size: NSSize(width: rotated.width, height: rotated.height))
        } else {
            previewImage = nil
        }
    }

    private func syncCropSpace(resetCrop: Bool) {
        refreshPreviewImagesOnly()
        if resetCrop {
            if let id = selectedPresetID {
                applyPreset(id: id)
            } else {
                cropRect = CropGeometry.largestCenteredCrop(
                    image: cropCanvasSize,
                    aspect: cropRect.width / max(cropRect.height, 1)
                )
            }
        } else {
            cropRect = CropGeometry.clamped(cropRect, to: cropCanvasSize)
        }
        refreshResizeTargetFromWorkingImage()
    }

    private func exportBatch(toCustomFolder: URL?, policy: DuplicatePolicy, customStem: String?) {
        let targets = selectedAssets
        guard !targets.isEmpty else { return }
        isExporting = true
        var exported: [URL] = []
        var totalBytes: Int64 = 0
        defer {
            isExporting = false
            exportProgressText = nil
        }

        do {
            for (index, asset) in targets.enumerated() {
                exportProgressText = "正在导出 \(index + 1) / \(targets.count)"
                let folder = toCustomFolder ?? asset.url.deletingLastPathComponent()
                let plan = plan(for: asset)
                let ext = outputFormat.resolvedExtension(originalExtension: asset.originalExtension)
                let proposed: String
                if let customStem, !customStem.isEmpty {
                    let stem = targets.count == 1 ? customStem : "\(customStem)_\(FilenameRules.stem(from: asset.displayName))"
                    proposed = stem.hasSuffix(".\(ext)") ? stem : "\(stem).\(ext)"
                } else {
                    proposed = plan.automaticFilename(originalFilename: asset.displayName, fileExtension: ext)
                }
                let url = try writeExport(asset: asset, plan: plan, folder: folder, filename: proposed, policy: policy)
                exported.append(url)
                totalBytes += (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            }
            toast = ExportToast(
                title: toCustomFolder == nil ? "已导出 \(exported.count) 张至原图目录" : "已导出 \(exported.count) 张图片",
                filename: exported.last?.lastPathComponent ?? automaticFilename,
                sizeLabel: FileSizeFormat.label(bytes: totalBytes),
                fileURL: exported.last ?? targets[0].url
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func exportSingle(asset: AssetItem?, folder: URL?, filename: String, policy: DuplicatePolicy) {
        guard let asset, let folder else { return }
        isExporting = true
        defer { isExporting = false }
        do {
            let destination = try writeExport(
                asset: asset,
                plan: plan(for: asset),
                folder: folder,
                filename: filename,
                policy: policy
            )
            let size = (try? destination.resourceValues(forKeys: [.fileSizeKey]).fileSize).map { Int64($0) } ?? 0
            toast = ExportToast(
                title: folder.path == asset.url.deletingLastPathComponent().path ? "已导出至原图目录" : "已导出图片",
                filename: destination.lastPathComponent,
                sizeLabel: FileSizeFormat.label(bytes: size),
                fileURL: destination
            )
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func writeExport(
        asset: AssetItem,
        plan: ExportPlan,
        folder: URL,
        filename: String,
        policy: DuplicatePolicy
    ) throws -> URL {
        let existing = Set((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
        let resolved = FilenameRules.resolvedFilename(proposed: filename, existing: existing, policy: policy)
        let destination = folder.appendingPathComponent(resolved)
        let processed = try ImageEngine.process(
            source: asset.bitmap.cgImage,
            plan: plan,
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
            originalExtension: asset.originalExtension
        )
        return destination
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
