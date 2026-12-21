import Foundation

public enum CropHandle: String, CaseIterable, Hashable, Sendable {
    case move
    case topLeft, top, topRight
    case left, right
    case bottomLeft, bottom, bottomRight
}

public enum CropGeometry {
    public static let minimumSide: Double = 16

    public static func largestCenteredCrop(image: PixelSize, aspect: Double) -> CropRect {
        let safeAspect = max(aspect, 0.01)
        let imageAspect = image.aspectRatio
        if imageAspect > safeAspect {
            let height = Double(image.height)
            let width = height * safeAspect
            let x = (Double(image.width) - width) / 2
            return CropRect(x: x, y: 0, width: width, height: height)
        } else {
            let width = Double(image.width)
            let height = width / safeAspect
            let y = (Double(image.height) - height) / 2
            return CropRect(x: 0, y: y, width: width, height: height)
        }
    }

    public static func clamped(_ rect: CropRect, to image: PixelSize, minSide: Double = minimumSide) -> CropRect {
        var result = rect
        let maxWidth = Double(image.width)
        let maxHeight = Double(image.height)
        result.width = min(max(result.width, minSide), maxWidth)
        result.height = min(max(result.height, minSide), maxHeight)
        result.x = min(max(0, result.x), maxWidth - result.width)
        result.y = min(max(0, result.y), maxHeight - result.height)
        return result
    }

    public static func moved(_ rect: CropRect, dx: Double, dy: Double, image: PixelSize) -> CropRect {
        clamped(
            CropRect(x: rect.x + dx, y: rect.y + dy, width: rect.width, height: rect.height),
            to: image
        )
    }

    public static func resized(
        _ rect: CropRect,
        handle: CropHandle,
        dx: Double,
        dy: Double,
        image: PixelSize,
        lockedAspect: Double?
    ) -> CropRect {
        if handle == .move {
            return moved(rect, dx: dx, dy: dy, image: image)
        }

        var minX = rect.x
        var minY = rect.y
        var maxX = rect.maxX
        var maxY = rect.maxY

        switch handle {
        case .topLeft:
            minX += dx
            minY += dy
        case .top:
            minY += dy
        case .topRight:
            maxX += dx
            minY += dy
        case .left:
            minX += dx
        case .right:
            maxX += dx
        case .bottomLeft:
            minX += dx
            maxY += dy
        case .bottom:
            maxY += dy
        case .bottomRight:
            maxX += dx
            maxY += dy
        case .move:
            break
        }

        var width = max(minimumSide, maxX - minX)
        var height = max(minimumSide, maxY - minY)

        if let lockedAspect, lockedAspect > 0 {
            switch handle {
            case .left, .right:
                height = width / lockedAspect
            case .top, .bottom:
                width = height * lockedAspect
            default:
                let widthFromHeight = height * lockedAspect
                let heightFromWidth = width / lockedAspect
                if abs(widthFromHeight - width) < abs(heightFromWidth - height) {
                    width = widthFromHeight
                } else {
                    height = heightFromWidth
                }
            }

            switch handle {
            case .topLeft:
                minX = maxX - width
                minY = maxY - height
            case .top:
                minY = maxY - height
                let centerX = (rect.x + rect.maxX) / 2
                minX = centerX - width / 2
                maxX = minX + width
            case .topRight:
                maxX = minX + width
                minY = maxY - height
            case .left:
                minX = maxX - width
                let centerY = (rect.y + rect.maxY) / 2
                minY = centerY - height / 2
                maxY = minY + height
            case .right:
                maxX = minX + width
                let centerY = (rect.y + rect.maxY) / 2
                minY = centerY - height / 2
                maxY = minY + height
            case .bottomLeft:
                minX = maxX - width
                maxY = minY + height
            case .bottom:
                maxY = minY + height
                let centerX = (rect.x + rect.maxX) / 2
                minX = centerX - width / 2
                maxX = minX + width
            case .bottomRight:
                maxX = minX + width
                maxY = minY + height
            case .move:
                break
            }
        } else {
            maxX = minX + width
            maxY = minY + height
        }

        return clamped(
            CropRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY),
            to: image
        )
    }

    public static func rotated90Clockwise(_ rect: CropRect, image: PixelSize) -> (CropRect, PixelSize) {
        let newImage = image.swapped()
        let rotated = CropRect(
            x: Double(image.height) - rect.y - rect.height,
            y: rect.x,
            width: rect.height,
            height: rect.width
        )
        return (clamped(rotated, to: newImage), newImage)
    }

    public static func rotated90CounterClockwise(_ rect: CropRect, image: PixelSize) -> (CropRect, PixelSize) {
        let newImage = image.swapped()
        let rotated = CropRect(
            x: rect.y,
            y: Double(image.width) - rect.x - rect.width,
            width: rect.height,
            height: rect.width
        )
        return (clamped(rotated, to: newImage), newImage)
    }

    public static func applyingPixelSize(_ size: PixelSize, to rect: CropRect, image: PixelSize, lockedAspect: Double?) -> CropRect {
        var width = Double(size.width)
        var height = Double(size.height)
        if let lockedAspect, lockedAspect > 0 {
            height = width / lockedAspect
        }
        width = min(width, Double(image.width))
        height = min(height, Double(image.height))
        let x = rect.x + (rect.width - width) / 2
        let y = rect.y + (rect.height - height) / 2
        return clamped(CropRect(x: x, y: y, width: width, height: height), to: image)
    }
}
