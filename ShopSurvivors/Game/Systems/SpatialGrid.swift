import CoreGraphics

/// Uniform grid for nearby-neighbor queries (clerks, shelves).
///
/// Indices are bucketed with a counting sort into two flat arrays, so rebuilding every frame
/// neither hashes nor allocates.
struct SpatialGrid {
    let cellSize: CGFloat
    private let columns: Int
    private let rows: Int
    private let origin: CGPoint
    /// `items[cellStart[c]..<cellStart[c + 1]]` are the indices in cell `c`.
    private var cellStart: [Int]
    private var items: [Int] = []
    private var itemCells: [Int] = []

    /// `halfExtent` must cover the arena; points outside are clamped into the border cells.
    init(cellSize: CGFloat, halfExtent: CGSize = CGSize(width: 900, height: 900)) {
        self.cellSize = max(1, cellSize)
        columns = Int((halfExtent.width * 2 / self.cellSize).rounded(.up)) + 1
        rows = Int((halfExtent.height * 2 / self.cellSize).rounded(.up)) + 1
        origin = CGPoint(x: -halfExtent.width, y: -halfExtent.height)
        cellStart = Array(repeating: 0, count: columns * rows + 1)
    }

    var isEmpty: Bool { items.isEmpty }

    mutating func clear() {
        items.removeAll(keepingCapacity: true)
        for i in cellStart.indices { cellStart[i] = 0 }
    }

    mutating func rebuild(count: Int, position: (Int) -> CGPoint) {
        clear()
        guard count > 0 else { return }
        itemCells.removeAll(keepingCapacity: true)
        for i in 0..<count {
            let p = position(i)
            let cell = row(p.y) * columns + column(p.x)
            itemCells.append(cell)
            cellStart[cell] += 1
            items.append(0)
        }
        // Prefix sum to end offsets, then fill backwards so each offset lands on its cell's start.
        var running = 0
        for c in 0..<(cellStart.count - 1) {
            running += cellStart[c]
            cellStart[c] = running
        }
        cellStart[cellStart.count - 1] = running
        for i in stride(from: count - 1, through: 0, by: -1) {
            let cell = itemCells[i]
            cellStart[cell] -= 1
            items[cellStart[cell]] = i
        }
    }

    func forEachNearby(to point: CGPoint, cellsRadius: Int = 1, _ body: (Int) -> Void) {
        guard !items.isEmpty else { return }
        let cx = column(point.x)
        let cy = row(point.y)
        let x0 = max(0, cx - cellsRadius), x1 = min(columns - 1, cx + cellsRadius)
        for gy in max(0, cy - cellsRadius)...min(rows - 1, cy + cellsRadius) {
            // Cells in a row are contiguous, so one range covers the whole span.
            let start = cellStart[gy * columns + x0]
            let end = cellStart[gy * columns + x1 + 1]
            for slot in start..<end { body(items[slot]) }
        }
    }

    private func column(_ x: CGFloat) -> Int {
        min(max(Int((x - origin.x) / cellSize), 0), columns - 1)
    }

    private func row(_ y: CGFloat) -> Int {
        min(max(Int((y - origin.y) / cellSize), 0), rows - 1)
    }
}
