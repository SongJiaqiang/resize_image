import Foundation

public struct PixelSize: Equatable, Hashable, Codable, Sendable {
    public var width: Int
    public var height: Int

    public init(width: Int, height: Int) {
        self.width = max(1, width)
        self.height = max(1, height)
    }

    public var aspectRatio: Double {
        Double(width) / Double(height)
    }

    public var pixelCount: Int {
        width * height
    }

    public var isLandscape: Bool {
        width >= height
    }

    public func swapped() -> PixelSize {
        PixelSize(width: height, height: width)
    }

    public var displayLabel: String {
        "\(width) × \(height)"
    }

    public var compactLabel: String {
        "\(width)×\(height)"
    }
}

public struct AspectRatioValue: Equatable, Hashable, Codable, Sendable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }

    public var ratio: Double {
        guard height != 0 else { return 1 }
        return width / height
    }

    public var label: String {
        if width == width.rounded(), height == height.rounded() {
            return "\(Int(width)):\(Int(height))"
        }
        let formattedWidth = Self.trim(width)
        let formattedHeight = Self.trim(height)
        return "\(formattedWidth):\(formattedHeight)"
    }

    public func swapped() -> AspectRatioValue {
        AspectRatioValue(width: height, height: width)
    }

    public func oriented(landscape: Bool) -> AspectRatioValue {
        let currentlyLandscape = ratio >= 1
        if landscape == currentlyLandscape {
            return self
        }
        return swapped()
    }

    private static func trim(_ value: Double) -> String {
        if value == value.rounded() {
            return String(Int(value))
        }
        return String(format: "%g", value)
    }
}

public struct CropRect: Equatable, Hashable, Codable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var maxX: Double { x + width }
    public var maxY: Double { y + height }

    public var pixelSize: PixelSize {
        PixelSize(
            width: max(1, Int(width.rounded())),
            height: max(1, Int(height.rounded()))
        )
    }

    public static func fullImage(_ size: PixelSize) -> CropRect {
        CropRect(x: 0, y: 0, width: Double(size.width), height: Double(size.height))
    }
}
