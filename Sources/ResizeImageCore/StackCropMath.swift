import Foundation

public struct StackPlacement: Equatable, Sendable {
    public var canvas: PixelSize
    public var image: PixelSize
    public var scale: Double
    public var originX: Double
    public var originY: Double
    public var displayWidth: Double
    public var displayHeight: Double

    public init(
        canvas: PixelSize,
        image: PixelSize,
        scale: Double,
        originX: Double,
        originY: Double,
        displayWidth: Double,
        displayHeight: Double
    ) {
        self.canvas = canvas
        self.image = image
        self.scale = scale
        self.originX = originX
        self.originY = originY
        self.displayWidth = displayWidth
        self.displayHeight = displayHeight
    }
}

public enum StackCropMath {
    public static let stackedOpacity: Double = 0.60

    public static func canvasSize(for images: [PixelSize]) -> PixelSize {
        guard !images.isEmpty else {
            return PixelSize(width: 1, height: 1)
        }
        let width = images.map(\.width).max() ?? 1
        let height = images.map(\.height).max() ?? 1
        return PixelSize(width: width, height: height)
    }

    public static func placement(image: PixelSize, canvas: PixelSize) -> StackPlacement {
        let scale = min(
            Double(canvas.width) / Double(max(image.width, 1)),
            Double(canvas.height) / Double(max(image.height, 1))
        )
        let displayWidth = Double(image.width) * scale
        let displayHeight = Double(image.height) * scale
        return StackPlacement(
            canvas: canvas,
            image: image,
            scale: scale,
            originX: (Double(canvas.width) - displayWidth) / 2,
            originY: (Double(canvas.height) - displayHeight) / 2,
            displayWidth: displayWidth,
            displayHeight: displayHeight
        )
    }

    /// Maps a crop rect defined in the shared stacked-canvas space into one image's pixel space.
    public static func mapSharedCrop(_ crop: CropRect, image: PixelSize, canvas: PixelSize) -> CropRect {
        let placed = placement(image: image, canvas: canvas)
        let scale = max(placed.scale, 0.0001)
        let mapped = CropRect(
            x: (crop.x - placed.originX) / scale,
            y: (crop.y - placed.originY) / scale,
            width: crop.width / scale,
            height: crop.height / scale
        )
        return CropGeometry.clamped(mapped, to: image, minSide: 1)
    }

    public static func mappedCrops(
        sharedCrop: CropRect,
        images: [PixelSize]
    ) -> [CropRect] {
        let canvas = canvasSize(for: images)
        return images.map { mapSharedCrop(sharedCrop, image: $0, canvas: canvas) }
    }
}
