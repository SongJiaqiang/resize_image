import XCTest
@testable import ResizeImageCore

final class FilenameRulesTests: XCTestCase {
    func testCropOnlyFilenameMatchesDesign() {
        let name = FilenameRules.automaticFilename(
            ExportNamingInput(
                originalFilename: "IMG_4820.JPG",
                cropSlug: "ig-4x5",
                multiplier: nil,
                outputSize: PixelSize(width: 1080, height: 1350),
                fileExtension: "jpg"
            )
        )
        XCTAssertEqual(name, "IMG_4820_ig-4x5_1080x1350.jpg")
    }

    func testResizeOnlyFilenameMatchesDesign() {
        let name = FilenameRules.automaticFilename(
            ExportNamingInput(
                originalFilename: "IMG_4820.JPG",
                cropSlug: nil,
                multiplier: 0.5,
                outputSize: PixelSize(width: 2016, height: 1512),
                fileExtension: "jpg"
            )
        )
        XCTAssertEqual(name, "IMG_4820_0.5x_2016x1512.jpg")
    }

    func testCropAndResizeFilenameMatchesDesign() {
        let name = FilenameRules.automaticFilename(
            ExportNamingInput(
                originalFilename: "IMG_4820.JPG",
                cropSlug: "ig-4x5",
                multiplier: 0.5,
                outputSize: PixelSize(width: 540, height: 675),
                fileExtension: "jpg"
            )
        )
        XCTAssertEqual(name, "IMG_4820_ig-4x5_0.5x_540x675.jpg")
    }

    func testOmitsUnityMultiplier() {
        let name = FilenameRules.automaticFilename(
            ExportNamingInput(
                originalFilename: "photo.png",
                cropSlug: nil,
                multiplier: 1.0,
                outputSize: PixelSize(width: 800, height: 600),
                fileExtension: "png"
            )
        )
        XCTAssertEqual(name, "photo_800x600.png")
    }

    func testNormalizesJPEGExtension() {
        XCTAssertEqual(FilenameRules.normalizedExtension("JPEG"), "jpg")
        XCTAssertEqual(FilenameRules.normalizedExtension(".PNG"), "png")
    }

    func testCollisionSuffixingAppendsIndex() {
        let existing: Set<String> = [
            "IMG_4820_0.5x_2016x1512.jpg",
            "IMG_4820_0.5x_2016x1512-1.jpg"
        ]
        let unique = FilenameRules.uniquedFilename(
            "IMG_4820_0.5x_2016x1512.jpg",
            existing: existing
        )
        XCTAssertEqual(unique, "IMG_4820_0.5x_2016x1512-2.jpg")
    }

    func testOverwritePolicyKeepsOriginalName() {
        let resolved = FilenameRules.resolvedFilename(
            proposed: "out.jpg",
            existing: ["out.jpg"],
            policy: .overwrite
        )
        XCTAssertEqual(resolved, "out.jpg")
    }

    func testAppendIndexPolicyAvoidsOverwrite() {
        let resolved = FilenameRules.resolvedFilename(
            proposed: "out.jpg",
            existing: ["out.jpg"],
            policy: .appendIndex
        )
        XCTAssertEqual(resolved, "out-1.jpg")
    }

    func testQuickAppendChips() {
        var stem = "IMG_4820"
        stem = FilenameRules.applyingChip(
            currentStem: stem,
            chip: .cropPreset,
            cropSlug: "ig-4x5",
            multiplier: 0.5,
            outputSize: PixelSize(width: 2016, height: 1512)
        )
        stem = FilenameRules.applyingChip(
            currentStem: stem,
            chip: .multiplier,
            cropSlug: "ig-4x5",
            multiplier: 0.5,
            outputSize: PixelSize(width: 2016, height: 1512)
        )
        stem = FilenameRules.applyingChip(
            currentStem: stem,
            chip: .pixelSize,
            cropSlug: "ig-4x5",
            multiplier: 0.5,
            outputSize: PixelSize(width: 2016, height: 1512)
        )
        XCTAssertEqual(stem, "IMG_4820_ig-4x5_0.5x_2016x1512")
    }
}
