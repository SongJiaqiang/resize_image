import Foundation

public enum PresetCategory: String, CaseIterable, Codable, Sendable {
    case social
    case screen
    case ratio
}

public enum InspectorFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case social
    case screen
    case ratio

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .all: return "全部"
        case .social: return "社交媒体"
        case .screen: return "屏幕尺寸"
        case .ratio: return "常用比例"
        }
    }
}

public struct CropPreset: Equatable, Hashable, Identifiable, Codable, Sendable {
    public var id: String
    public var name: String
    public var ratioLabel: String
    public var aspect: AspectRatioValue
    public var pixelSize: PixelSize?
    public var slug: String
    public var category: PresetCategory

    public init(
        id: String,
        name: String,
        ratioLabel: String,
        aspect: AspectRatioValue,
        pixelSize: PixelSize?,
        slug: String,
        category: PresetCategory
    ) {
        self.id = id
        self.name = name
        self.ratioLabel = ratioLabel
        self.aspect = aspect
        self.pixelSize = pixelSize
        self.slug = slug
        self.category = category
    }

    public func oriented(landscape: Bool) -> CropPreset {
        var copy = self
        copy.aspect = aspect.oriented(landscape: landscape)
        if let pixelSize {
            let currentlyLandscape = pixelSize.isLandscape
            if landscape != currentlyLandscape && pixelSize.width != pixelSize.height {
                copy.pixelSize = pixelSize.swapped()
            }
        }
        if copy.aspect.width == copy.aspect.width.rounded(),
           copy.aspect.height == copy.aspect.height.rounded() {
            copy.ratioLabel = copy.aspect.label
        } else if landscape {
            copy.ratioLabel = copy.aspect.label
        }
        return copy
    }
}

public enum PresetCatalog {
    public static let social: [CropPreset] = [
        CropPreset(
            id: "xhs-3x4",
            name: "小红书 封面",
            ratioLabel: "3:4",
            aspect: AspectRatioValue(width: 3, height: 4),
            pixelSize: PixelSize(width: 1242, height: 1660),
            slug: "xhs-3x4",
            category: .social
        ),
        CropPreset(
            id: "ig-4x5",
            name: "Instagram 帖子",
            ratioLabel: "4:5",
            aspect: AspectRatioValue(width: 4, height: 5),
            pixelSize: PixelSize(width: 1080, height: 1350),
            slug: "ig-4x5",
            category: .social
        ),
        CropPreset(
            id: "dy-9x16",
            name: "抖音 / Reels",
            ratioLabel: "9:16",
            aspect: AspectRatioValue(width: 9, height: 16),
            pixelSize: PixelSize(width: 1080, height: 1920),
            slug: "dy-9x16",
            category: .social
        ),
        CropPreset(
            id: "yt-16x9",
            name: "YouTube / B站",
            ratioLabel: "16:9",
            aspect: AspectRatioValue(width: 16, height: 9),
            pixelSize: PixelSize(width: 1920, height: 1080),
            slug: "yt-16x9",
            category: .social
        ),
        CropPreset(
            id: "x-16x9",
            name: "X (Twitter) 横图",
            ratioLabel: "16:9",
            aspect: AspectRatioValue(width: 16, height: 9),
            pixelSize: PixelSize(width: 1600, height: 900),
            slug: "x-16x9",
            category: .social
        ),
        CropPreset(
            id: "wx-235x1",
            name: "公众号 头图",
            ratioLabel: "2.35:1",
            aspect: AspectRatioValue(width: 2.35, height: 1),
            pixelSize: PixelSize(width: 900, height: 383),
            slug: "wx-235x1",
            category: .social
        )
    ]

    public static let screen: [CropPreset] = [
        CropPreset(
            id: "mac-16x10",
            name: "MacBook 壁纸",
            ratioLabel: "16:10",
            aspect: AspectRatioValue(width: 16, height: 10),
            pixelSize: PixelSize(width: 2880, height: 1800),
            slug: "mac-16x10",
            category: .screen
        ),
        CropPreset(
            id: "4k-16x9",
            name: "4K 显示器",
            ratioLabel: "16:9",
            aspect: AspectRatioValue(width: 16, height: 9),
            pixelSize: PixelSize(width: 3840, height: 2160),
            slug: "4k-16x9",
            category: .screen
        ),
        CropPreset(
            id: "iphone",
            name: "iPhone 锁屏",
            ratioLabel: "9:19.5",
            aspect: AspectRatioValue(width: 9, height: 19.5),
            pixelSize: PixelSize(width: 1290, height: 2796),
            slug: "iphone",
            category: .screen
        ),
        CropPreset(
            id: "ipad-4x3",
            name: "iPad 横屏",
            ratioLabel: "4:3",
            aspect: AspectRatioValue(width: 4, height: 3),
            pixelSize: PixelSize(width: 2732, height: 2048),
            slug: "ipad-4x3",
            category: .screen
        )
    ]

    public static let ratios: [CropPreset] = [
        ratioPreset("1:1", 1, 1),
        ratioPreset("4:3", 4, 3),
        ratioPreset("3:2", 3, 2),
        ratioPreset("16:9", 16, 9),
        ratioPreset("9:16", 9, 16),
        ratioPreset("4:5", 4, 5),
        ratioPreset("3:4", 3, 4)
    ]

    public static let all: [CropPreset] = social + screen + ratios

    public static func preset(id: String) -> CropPreset? {
        all.first { $0.id == id }
    }

    public static func presets(for filter: InspectorFilter) -> [CropPreset] {
        switch filter {
        case .all: return social + screen
        case .social: return social
        case .screen: return screen
        case .ratio: return ratios
        }
    }

    private static func ratioPreset(_ label: String, _ width: Double, _ height: Double) -> CropPreset {
        let slug = label.replacingOccurrences(of: ":", with: "x")
        return CropPreset(
            id: "ratio-\(slug)",
            name: label,
            ratioLabel: label,
            aspect: AspectRatioValue(width: width, height: height),
            pixelSize: nil,
            slug: slug,
            category: .ratio
        )
    }
}

public enum MultiplierPreset: Double, CaseIterable, Identifiable, Sendable {
    case two = 2.0
    case eighty = 0.8
    case sixty = 0.6
    case half = 0.5
    case quarter = 0.25

    public var id: Double { rawValue }

    public var title: String {
        MultiplierFormat.token(rawValue)
    }
}
