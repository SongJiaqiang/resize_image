import XCTest
@testable import ResizeImageCore

final class PresetAndResizeTests: XCTestCase {
    func testSocialPresetCatalogMatchesSpec() {
        XCTAssertEqual(PresetCatalog.social.count, 6)
        let instagram = PresetCatalog.preset(id: "ig-4x5")
        XCTAssertEqual(instagram?.name, "Instagram 帖子")
        XCTAssertEqual(instagram?.pixelSize, PixelSize(width: 1080, height: 1350))
        XCTAssertEqual(instagram?.slug, "ig-4x5")
        XCTAssertEqual(instagram?.ratioLabel, "4:5")
    }

    func testScreenAndRatioCatalogs() {
        XCTAssertEqual(PresetCatalog.screen.count, 4)
        XCTAssertEqual(PresetCatalog.ratios.map(\.ratioLabel), ["1:1", "4:3", "3:2", "16:9", "9:16", "4:5", "3:4"])
        XCTAssertEqual(PresetCatalog.preset(id: "iphone")?.pixelSize, PixelSize(width: 1290, height: 2796))
        XCTAssertEqual(PresetCatalog.preset(id: "wx-235x1")?.pixelSize, PixelSize(width: 900, height: 383))
    }

    func testLandscapeOrientationSwapsPresetPixels() {
        let instagram = PresetCatalog.preset(id: "ig-4x5")!.oriented(landscape: true)
        XCTAssertEqual(instagram.pixelSize, PixelSize(width: 1350, height: 1080))
        XCTAssertEqual(instagram.aspect.ratio, 5.0 / 4.0, accuracy: 0.0001)
    }

    func testHalfScaleOfSamplePhoto() {
        let source = PixelSize(width: 4032, height: 3024)
        let target = ResizeMath.scaledSize(from: source, multiplier: 0.5)
        XCTAssertEqual(target, PixelSize(width: 2016, height: 1512))
        XCTAssertEqual(ResizeMath.lockedHeight(width: 2016, source: source), 1512)
        XCTAssertEqual(MultiplierFormat.token(0.5), "0.5x")
        XCTAssertEqual(MultiplierFormat.token(2), "2x")
        XCTAssertEqual(ResizeMath.percentLabel(0.5), "50%")
    }

    func testMultiplierIsClampedToSliderRange() {
        XCTAssertEqual(ResizeMath.clampMultiplier(0.01), 0.10)
        XCTAssertEqual(ResizeMath.clampMultiplier(3), 2.00)
        let scaled = ResizeMath.scaledSize(from: PixelSize(width: 100, height: 50), multiplier: 0.25)
        XCTAssertEqual(scaled, PixelSize(width: 25, height: 13))
    }

    func testFileSizeEstimateShrinksWithScale() {
        let original: Int64 = 6_710_886
        let estimated = FileSizeFormat.estimateBytes(
            originalBytes: original,
            source: PixelSize(width: 4032, height: 3024),
            target: PixelSize(width: 2016, height: 1512),
            format: .jpeg,
            quality: 0.9
        )
        XCTAssertLessThan(estimated, original)
        XCTAssertGreaterThan(estimated, original / 8)
        XCTAssertTrue(FileSizeFormat.label(bytes: original).contains("MB"))
    }

    func testCropOnlyExportPlanUsesPresetFilename() {
        let source = PixelSize(width: 4032, height: 3024)
        let preset = PresetCatalog.preset(id: "ig-4x5")!
        let crop = CropGeometry.largestCenteredCrop(image: source, aspect: preset.aspect.ratio)
        let plan = ExportPlan.make(
            sourceSize: source,
            cropRect: crop,
            rotationQuarterTurnsClockwise: 0,
            selectedPreset: preset,
            freeform: false,
            cropOutputSize: preset.pixelSize!,
            resizeMultiplier: 1,
            mode: .crop
        )
        XCTAssertEqual(
            plan.automaticFilename(originalFilename: "IMG_4820.JPG", fileExtension: "jpg"),
            "IMG_4820_ig-4x5_1080x1350.jpg"
        )
    }

    func testResizeOnlyExportPlanUsesMultiplierFilename() {
        let source = PixelSize(width: 4032, height: 3024)
        let plan = ExportPlan.make(
            sourceSize: source,
            cropRect: .fullImage(source),
            rotationQuarterTurnsClockwise: 0,
            selectedPreset: nil,
            freeform: true,
            cropOutputSize: source,
            resizeMultiplier: 0.5,
            mode: .resize
        )
        XCTAssertEqual(
            plan.automaticFilename(originalFilename: "IMG_4820.JPG", fileExtension: "jpg"),
            "IMG_4820_0.5x_2016x1512.jpg"
        )
    }

    func testCropThenHalfResizeFilename() {
        let source = PixelSize(width: 4032, height: 3024)
        let preset = PresetCatalog.preset(id: "ig-4x5")!
        let crop = CropGeometry.largestCenteredCrop(image: source, aspect: preset.aspect.ratio)
        let plan = ExportPlan.make(
            sourceSize: source,
            cropRect: crop,
            rotationQuarterTurnsClockwise: 0,
            selectedPreset: preset,
            freeform: false,
            cropOutputSize: preset.pixelSize!,
            resizeMultiplier: 0.5,
            mode: .resize
        )
        XCTAssertEqual(
            plan.automaticFilename(originalFilename: "IMG_4820.JPG", fileExtension: "jpg"),
            "IMG_4820_ig-4x5_0.5x_540x675.jpg"
        )
    }
}
