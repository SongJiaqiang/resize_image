import XCTest
@testable import ResizeImageCore

final class BatchAndSelectionTests: XCTestCase {
    func testSelectAllInvertAndClear() {
        var selection = AssetSelection(
            orderedIDs: ["a", "b", "c", "d", "e"],
            selectedIDs: ["a", "b", "c"]
        )
        XCTAssertEqual(selection.selectedCount, 3)
        XCTAssertTrue(selection.isBatch)

        selection.selectAll()
        XCTAssertEqual(selection.selectedIDs, Set(["a", "b", "c", "d", "e"]))

        selection.invert()
        XCTAssertTrue(selection.selectedIDs.isEmpty)

        selection.invert()
        XCTAssertEqual(selection.selectedCount, 5)

        selection.toggle("b")
        XCTAssertFalse(selection.selectedIDs.contains("b"))
        XCTAssertEqual(selection.selectedInOrder, ["a", "c", "d", "e"])

        selection.clear()
        XCTAssertTrue(selection.orderedIDs.isEmpty)
        XCTAssertTrue(selection.selectedIDs.isEmpty)
    }

    func testAppendDeduplicatesAndSelectsNewItems() {
        var selection = AssetSelection(orderedIDs: ["a"], selectedIDs: ["a"])
        selection.append(["a", "b", "c"], selectNew: true)
        XCTAssertEqual(selection.orderedIDs, ["a", "b", "c"])
        XCTAssertEqual(selection.selectedIDs, Set(["a", "b", "c"]))
    }

    func testCanvasUsesMaxDimensionsAndCentersEachImage() {
        let images = [
            PixelSize(width: 4032, height: 3024),
            PixelSize(width: 2688, height: 3688),
            PixelSize(width: 3840, height: 2160)
        ]
        let canvas = StackCropMath.canvasSize(for: images)
        XCTAssertEqual(canvas, PixelSize(width: 4032, height: 3688))

        let landscape = StackCropMath.placement(image: images[0], canvas: canvas)
        XCTAssertEqual(landscape.displayWidth, 4032, accuracy: 0.001)
        XCTAssertEqual(landscape.originX, 0, accuracy: 0.001)
        XCTAssertGreaterThan(landscape.originY, 0)

        let portrait = StackCropMath.placement(image: images[1], canvas: canvas)
        XCTAssertEqual(portrait.displayHeight, 3688, accuracy: 0.001)
        XCTAssertGreaterThan(portrait.originX, 0)
        XCTAssertEqual(StackCropMath.stackedOpacity, 0.60, accuracy: 0.0001)
    }

    func testSharedCropMapsIntoEachImagePixelSpace() {
        let images = [
            PixelSize(width: 400, height: 200),
            PixelSize(width: 200, height: 400)
        ]
        let canvas = StackCropMath.canvasSize(for: images)
        XCTAssertEqual(canvas, PixelSize(width: 400, height: 400))

        let shared = CropGeometry.largestCenteredCrop(image: canvas, aspect: 3.0 / 4.0)
        let mapped = StackCropMath.mappedCrops(sharedCrop: shared, images: images)
        XCTAssertEqual(mapped.count, 2)

        // Landscape 400×200 is centered vertically in the 400×400 canvas, so the
        // shared 3:4 frame maps to x=50 and is clamped to the image height.
        XCTAssertEqual(mapped[0].x, 50, accuracy: 0.001)
        XCTAssertEqual(mapped[0].y, 0, accuracy: 0.001)
        XCTAssertEqual(mapped[0].width, 300, accuracy: 0.001)
        XCTAssertEqual(mapped[0].height, 200, accuracy: 0.001)

        // Portrait 200×400 is centered horizontally, so the same frame clamps to the image width.
        XCTAssertEqual(mapped[1].x, 0, accuracy: 0.001)
        XCTAssertEqual(mapped[1].y, 0, accuracy: 0.001)
        XCTAssertEqual(mapped[1].width, 200, accuracy: 0.001)
        XCTAssertEqual(mapped[1].height, 400, accuracy: 0.001)

        for (image, crop) in zip(images, mapped) {
            XCTAssertGreaterThanOrEqual(crop.x, 0)
            XCTAssertGreaterThanOrEqual(crop.y, 0)
            XCTAssertLessThanOrEqual(crop.maxX, Double(image.width) + 0.001)
            XCTAssertLessThanOrEqual(crop.maxY, Double(image.height) + 0.001)
        }
    }

    func testBatchFilenamePatternAndPerFileNames() {
        let pattern = BatchExport.filenamePattern(
            cropSlug: "ig-4x5",
            multiplier: nil,
            outputSize: PixelSize(width: 1080, height: 1350),
            fileExtension: "jpg"
        )
        XCTAssertEqual(pattern, "{原名}_ig-4x5_1080x1350.jpg")

        let items = BatchExport.makeItems(
            filenames: ["IMG_4820.JPG", "CAFE_0912.JPG"],
            imageSizes: [
                PixelSize(width: 4032, height: 3024),
                PixelSize(width: 2688, height: 3688)
            ],
            sharedCrop: CropRect(x: 800, y: 400, width: 1800, height: 2250),
            cropSlug: "ig-4x5",
            multiplier: nil,
            outputSize: PixelSize(width: 1080, height: 1350),
            fileExtension: "jpg"
        )
        XCTAssertEqual(items.map(\.outputFilename), [
            "IMG_4820_ig-4x5_1080x1350.jpg",
            "CAFE_0912_ig-4x5_1080x1350.jpg"
        ])
        XCTAssertEqual(items.count, 2)
        XCTAssertGreaterThan(items[0].mappedCrop.width, 1)
    }

    func testAspectRatioLabelPrefersCommonRatios() {
        XCTAssertEqual(AspectRatioLabel.display(for: PixelSize(width: 4032, height: 3024)), "4:3")
        XCTAssertEqual(AspectRatioLabel.display(for: PixelSize(width: 2688, height: 3688)), "3:4")
        XCTAssertEqual(AspectRatioLabel.display(for: PixelSize(width: 3840, height: 2160)), "16:9")
    }
}
