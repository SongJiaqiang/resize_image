import Foundation

public struct AssetSelection: Equatable, Sendable {
    public var orderedIDs: [String]
    public var selectedIDs: Set<String>

    public init(orderedIDs: [String] = [], selectedIDs: Set<String> = []) {
        self.orderedIDs = orderedIDs
        self.selectedIDs = selectedIDs.intersection(Set(orderedIDs))
    }

    public var selectedCount: Int { selectedIDs.count }

    public var isBatch: Bool { selectedIDs.count > 1 }

    public var selectedInOrder: [String] {
        orderedIDs.filter { selectedIDs.contains($0) }
    }

    public mutating func replaceLibrary(_ ids: [String], selectingAll: Bool) {
        orderedIDs = ids
        selectedIDs = selectingAll ? Set(ids) : selectedIDs.intersection(Set(ids))
    }

    public mutating func append(_ ids: [String], selectNew: Bool) {
        for id in ids where !orderedIDs.contains(id) {
            orderedIDs.append(id)
            if selectNew {
                selectedIDs.insert(id)
            }
        }
    }

    public mutating func remove(_ id: String) {
        orderedIDs.removeAll { $0 == id }
        selectedIDs.remove(id)
    }

    public mutating func toggle(_ id: String) {
        guard orderedIDs.contains(id) else { return }
        if selectedIDs.contains(id) {
            selectedIDs.remove(id)
        } else {
            selectedIDs.insert(id)
        }
    }

    public mutating func selectAll() {
        selectedIDs = Set(orderedIDs)
    }

    public mutating func invert() {
        selectedIDs = Set(orderedIDs).subtracting(selectedIDs)
    }

    public mutating func clear() {
        selectedIDs.removeAll()
        orderedIDs.removeAll()
    }

    public mutating func clearSelection() {
        selectedIDs.removeAll()
    }
}

public enum AspectRatioLabel {
    public static func display(for size: PixelSize) -> String {
        let candidates: [(Int, Int)] = [
            (1, 1), (4, 3), (3, 4), (3, 2), (2, 3),
            (16, 9), (9, 16), (16, 10), (10, 16),
            (4, 5), (5, 4), (9, 19), (19, 9)
        ]
        let ratio = size.aspectRatio
        if let match = candidates.min(by: {
            abs(Double($0.0) / Double($0.1) - ratio) < abs(Double($1.0) / Double($1.1) - ratio)
        }), abs(Double(match.0) / Double(match.1) - ratio) < 0.04 {
            return "\(match.0):\(match.1)"
        }
        let divisor = gcd(size.width, size.height)
        let w = size.width / divisor
        let h = size.height / divisor
        if w <= 32 && h <= 32 {
            return "\(w):\(h)"
        }
        return String(format: "%.2f:1", ratio)
    }

    private static func gcd(_ a: Int, _ b: Int) -> Int {
        var x = abs(a)
        var y = abs(b)
        while y != 0 {
            let t = x % y
            x = y
            y = t
        }
        return max(x, 1)
    }
}
