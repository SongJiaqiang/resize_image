import XCTest
@testable import ResizeImageCore

final class CropGeometryTests: XCTestCase {
    func testLargestCenteredFourByFiveCropOnLandscapePhoto() {
        let image = PixelSize(width: 4032, height: 3024)
        let crop = CropGeometry.largestCenteredCrop(image: image, aspect: 4.0 / 5.0)
        XCTAssertEqual(crop.height, 3024, accuracy: 0.001)
        XCTAssertEqual(crop.width, 3024 * 4.0 / 5.0, accuracy: 0.001)
        XCTAssertEqual(crop.y, 0, accuracy: 0.001)
        XCTAssertEqual(crop.x, (4032 - crop.width) / 2, accuracy: 0.001)
    }

    func testClampKeepsCropInsideImage() {
        let image = PixelSize(width: 100, height: 80)
        let clamped = CropGeometry.clamped(
            CropRect(x: -20, y: 70, width: 50, height: 40),
            to: image
        )
        XCTAssertEqual(clamped.x, 0)
        XCTAssertEqual(clamped.y, 40)
        XCTAssertEqual(clamped.width, 50)
        XCTAssertEqual(clamped.height, 40)
    }

    func testMoveCannotLeaveBounds() {
        let image = PixelSize(width: 200, height: 100)
        let moved = CropGeometry.moved(
            CropRect(x: 10, y: 10, width: 50, height: 40),
            dx: 500,
            dy: -80,
            image: image
        )
        XCTAssertEqual(moved.x, 150)
        XCTAssertEqual(moved.y, 0)
    }

    func testLockedResizePreservesAspect() {
        let image = PixelSize(width: 400, height: 400)
        let start = CropRect(x: 50, y: 50, width: 80, height: 100)
        let resized = CropGeometry.resized(
            start,
            handle: .bottomRight,
            dx: 40,
            dy: 10,
            image: image,
            lockedAspect: 0.8
        )
        XCTAssertEqual(resized.width / resized.height, 0.8, accuracy: 0.02)
        XCTAssertGreaterThanOrEqual(resized.x, 0)
        XCTAssertLessThanOrEqual(resized.maxX, 400)
    }

    func testRotateClockwiseMovesCropAndSwapsImage() {
        let image = PixelSize(width: 100, height: 50)
        let crop = CropRect(x: 10, y: 5, width: 40, height: 20)
        let (rotated, newImage) = CropGeometry.rotated90Clockwise(crop, image: image)
        XCTAssertEqual(newImage, PixelSize(width: 50, height: 100))
        XCTAssertEqual(rotated.width, 20, accuracy: 0.001)
        XCTAssertEqual(rotated.height, 40, accuracy: 0.001)
        XCTAssertEqual(rotated.x, 50 - 5 - 20, accuracy: 0.001)
        XCTAssertEqual(rotated.y, 10, accuracy: 0.001)
    }

    func testRotateCounterClockwiseRoundTrip() {
        let image = PixelSize(width: 120, height: 80)
        let crop = CropRect(x: 8, y: 12, width: 30, height: 20)
        let (cw, sizeCW) = CropGeometry.rotated90Clockwise(crop, image: image)
        let (ccw, sizeCCW) = CropGeometry.rotated90CounterClockwise(cw, image: sizeCW)
        XCTAssertEqual(sizeCCW, image)
        XCTAssertEqual(ccw.x, crop.x, accuracy: 0.001)
        XCTAssertEqual(ccw.y, crop.y, accuracy: 0.001)
        XCTAssertEqual(ccw.width, crop.width, accuracy: 0.001)
        XCTAssertEqual(ccw.height, crop.height, accuracy: 0.001)
    }
}
