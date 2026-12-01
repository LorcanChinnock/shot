import CoreGraphics
import Foundation

public struct ScrollFrame {
    public let width: Int
    public let height: Int
    public let bytesPerRow: Int
    public let pixels: UnsafeRawBufferPointer

    public init(width: Int, height: Int, bytesPerRow: Int, pixels: UnsafeRawBufferPointer) {
        self.width = width
        self.height = height
        self.bytesPerRow = bytesPerRow
        self.pixels = pixels
    }
}

public final class ScrollStitcher {
    public enum ByteOrder: Sendable {
        case bgra
        case rgba
    }

    public struct Update: Sendable {
        public let status: ScrollCaptureStatus
        public let size: CGSize
        public let viewport: CGRect
        public let changed: Bool
        public let framesKept: Int
        public let hasStickyHeader: Bool
    }

    let width: Int
    let height: Int
    let scale: Int
    let byteOrder: ByteOrder
    let tile: Int
    let columns: Int
    let rows: Int
    private let width1: Int, height1: Int, width2: Int, height2: Int
    private let correlator: PhaseCorrelator

    private var previous: UnsafeMutablePointer<UInt8>
    private var current: UnsafeMutablePointer<UInt8>
    private var previous1: [Float]
    private var current1: [Float]
    private var previous2: [Float]
    private var current2: [Float]
    private var textured: [Bool]
    private var texturedCount = 0
    private var residuals: [Float]

    private var followX: [Float]
    private var followY: [Float]
    private var changing: [Float]
    private var flags: [UInt8]
    private var previousFlags: [UInt8]
    private var bands: [Band]
    private var previousBands: [Band]

    let canvas: ScrollCanvas
    private(set) var position = (x: 0, y: 0)
    private var previousPosition = (x: 0, y: 0)
    private(set) var extremes = (minX: 0, maxX: 0, minY: 0, maxY: 0)
    private var lastShift = (x: 0, y: 0)
    private var overshoot = ScrollOvershoot()
    public var composes = ProcessInfo.processInfo.environment["NOCOMPOSE"] == nil
    private var keys: [ScrollKeyFrame] = []
    private var keyCoverage = Set<Int>()
    private var furthest: [ScrollKeyFrame?] = [nil, nil, nil, nil]
    private var reachingBefore = [true, true, true, true]
    private var reach = (minX: 0, maxX: 0, minY: 0, maxY: 0)
    private var bandVotes: ScrollBandVotes
    private let voteReference: UnsafeMutablePointer<UInt8>
    private var voteReferencePosition = (x: 0, y: 0)
    private var keyBytes = 0
    private var keySpacing = 6
    private var keysIncomplete = false
    var frameBytes: Int { width * height * 4 }
    var keyBudget = 400_000_000
    private var excludesPinned = false
    private var stayPut: [Bool]
    private var failures = 0
    private static let sweepFailures = 4
    private var lastReceived1: [Float] = []
    private var stillSinceLastFrame = false
    private var frames = 0
    private var linedUp = 0
    public private(set) var hasStickyHeader = false
    private var hitLimit = false
    public private(set) var status: ScrollCaptureStatus = .ready
    public var collectsDiagnostics = false
    public private(set) var diagnostics = ""

    private struct GreyLevelThresholds: Sendable {
        let agree: Float
        let cap: Float
    }

    private static let halfPointLevel = GreyLevelThresholds(agree: 10, cap: 24)
    private static let pointLevel = GreyLevelThresholds(agree: 14, cap: 32)
    private static let deviceLevel = GreyLevelThresholds(agree: 28, cap: 56)
    private static let deviceAcceptGreyLimit: Float = 14
    private static let texturedGreyDeviation: Float = 8
    private static let decisiveVoteGreyGap: Float = 8
    private static let peakCount = 5
    private static let rivalCount = 12
    private static let voteSpacing = 12
    private static let decisivePartsShareGap: Float = 0.08
    private static let stayPutGreyResidual: Float = 3
    private static let barWidth = 16

    public init(width: Int, height: Int, scale: Int, byteOrder: ByteOrder, limits: ScrollCaptureLimits = .standard) {
        precondition(width >= 16 && height >= 16 && scale >= 1)
        self.width = width
        self.height = height
        self.scale = scale
        self.byteOrder = byteOrder
        canvas = ScrollCanvas(limits: limits)
        tile = 8 * scale
        columns = (width + tile - 1) / tile
        rows = (height + tile - 1) / tile
        width1 = width / scale
        height1 = height / scale
        width2 = width1 / 2
        height2 = height1 / 2
        correlator = PhaseCorrelator(width: width2, height: height2)
        previous = .allocate(capacity: width * height * 4)
        current = .allocate(capacity: width * height * 4)
        previous1 = [Float](repeating: 0, count: width1 * height1)
        current1 = previous1
        previous2 = [Float](repeating: 0, count: width2 * height2)
        current2 = previous2
        let tiles = columns * rows
        textured = [Bool](repeating: false, count: tiles)
        stayPut = textured
        bandVotes = ScrollBandVotes(width: width, height: height)
        voteReference = .allocate(capacity: width * height * 4)
        voteReference.initialize(repeating: 0, count: width * height * 4)
        residuals = [Float](repeating: .nan, count: tiles)
        followX = [Float](repeating: 0, count: tiles)
        followY = followX
        changing = followX
        flags = [UInt8](repeating: 0, count: tiles)
        previousFlags = flags
        bands = [Band](repeating: Band(), count: tiles)
        previousBands = bands
    }

    deinit {
        previous.deallocate()
        current.deallocate()
        voteReference.deallocate()
    }

    public var size: CGSize {
        canvas.seen.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
    }

    public var viewport: CGRect {
        let seen = canvas.seen ?? ScrollCanvas.Bounds(x0: position.x, y0: position.y, x1: position.x + width, y1: position.y + height)
        return CGRect(x: position.x - seen.x0, y: position.y - seen.y0, width: width, height: height)
    }

    public func process(_ frame: ScrollFrame) -> Update {
        guard frame.width == width, frame.height == height else {
            return update(changed: false)
        }
        diagnostics = ""
        lapMark = ContinuousClock.now
        copy(frame, into: current)
        greys()
        stillSinceLastFrame = frames > 0 && Self.meanDifference(current1, lastReceived1) < 1.5
        lastReceived1 = current1
        lap("copy+greys")
        frames += 1
        if frames == 1 {
            linedUp = 1
            canvas.paintContent(current, width: width, height: height, at: (0, 0), rect: (0, 0, width, height))
            recordKey()
            voteReference.update(from: current, count: width * height * 4)
            voteReferencePosition = (0, 0)
            status = .ready
            swapFrames()
            return update(changed: true)
        }
        flags = previousFlags
        bands = previousBands
        texturedCount = measureTexture()
        for t in 0..<(columns * rows) {
            stayPut[t] = textured[t] && deviceResidual(tile: t, shift: (0, 0)) < Self.stayPutGreyResidual
        }
        lap("texture")
        guard texturedCount >= 10 else {
            status = .notEnough
            return update(changed: false)
        }
        var lined = bestShift()
        if lined == nil || lined == .ambiguous {
            excludesPinned = true
            let again = bestShift()
            excludesPinned = false
            if case .value = again {
                lined = again
            }
        }
        if lined == nil, failures < Self.sweepFailures {
            lined = bestShift(sweeping: true)
        }
        lap("bestShift")
        guard let lined else {
            fail()
            return update(changed: false)
        }
        guard case let .value(settled) = lined else {
            status = .notEnough
            return update(changed: false)
        }
        let shift = settled
        let moved = shift.x != 0 || shift.y != 0
        let classified = classify(shift: shift)
        lap("classify")
        if !moved {
            if overshoot.update(frame: frames, before: extremes, after: extremes, position: position, width: width, height: height, scale: scale) {
                appendKey()
            }
            if status.isWarning {
                status = .live
            }
            swapFrames()
            return update(changed: false)
        }
        failures = 0
        lastShift = shift
        previousPosition = position
        position = (position.x + shift.x, position.y + shift.y)
        let before = extremes
        extremes.minX = min(extremes.minX, position.x)
        extremes.maxX = max(extremes.maxX, position.x)
        extremes.minY = min(extremes.minY, position.y)
        extremes.maxY = max(extremes.maxY, position.y)
        let restedHere = overshoot.update(frame: frames, before: before, after: extremes, position: position, width: width, height: height, scale: scale)
        if classified {
            assignFlags()
        }
        lap("flags")
        splitBands(shift: shift)
        lap("split")
        let changed = paint(movedAnchors: before)
        lap("paint")
        status = hitLimit ? .sizeLimit : .live
        linedUp += 1
        recordKey(force: restedHere)
        collectBandVotes()
        swapFrames()
        return update(changed: changed)
    }

    public var framesKept: Int {
        composes && !keysIncomplete ? keys.count : linedUp
    }

    private func update(changed: Bool) -> Update {
        note("frame \(frames) → \(status) at \(position) size \(size)")
        if !hasStickyHeader {
            hasStickyHeader = previousFlags.contains { $0 & Anchor.top != 0 }
        }
        return Update(status: status, size: size, viewport: viewport, changed: changed, framesKept: framesKept, hasStickyHeader: hasStickyHeader)
    }

    private func note(_ line: @autoclosure () -> String) {
        if collectsDiagnostics {
            diagnostics += line() + "\n"
        }
    }

    private var lapMark = ContinuousClock.now

    private func lap(_ name: String) {
        if collectsDiagnostics {
            let now = ContinuousClock.now
            note("\(name) \(now - lapMark)")
            lapMark = now
        }
    }

    private func swapFrames() {
        swap(&previous, &current)
        swap(&previous1, &current1)
        swap(&previous2, &current2)
        swap(&previousFlags, &flags)
        swap(&previousBands, &bands)
    }

    private static func meanDifference(_ a: [Float], _ b: [Float]) -> Float {
        guard a.count == b.count, !a.isEmpty else {
            return .infinity
        }
        var sum: Float = 0
        for i in stride(from: 0, to: a.count, by: 3) {
            sum += abs(a[i] - b[i])
        }
        return sum / Float((a.count + 2) / 3)
    }

    private func fail() {
        failures += 1
        if stillSinceLastFrame {
            for t in 0..<changing.count {
                changing[t] *= 0.5
            }
            status = .tooFar
            return
        }
        let shifts: [(Int, Int)] = [(0, 0), (lastShift.x, lastShift.y)]
        var unmatched = 0
        for t in 0..<(columns * rows) where textured[t] {
            var best: Float = .infinity
            for shift in shifts {
                let residual = deviceResidual(tile: t, shift: shift)
                if !residual.isNaN {
                    best = min(best, residual)
                }
            }
            if best > Self.deviceLevel.agree {
                changing[t] = min(1, changing[t] + 0.34)
                if changing[t] >= 0.5 {
                    unmatched += 1
                }
            } else {
                changing[t] *= 0.5
            }
        }
        status = Float(unmatched) >= 0.4 * Float(texturedCount) ? .changing : .tooFar
    }

    private func copy(_ frame: ScrollFrame, into buffer: UnsafeMutablePointer<UInt8>) {
        let rowBytes = width * 4
        let source = frame.pixels.baseAddress!.assumingMemoryBound(to: UInt8.self)
        if frame.bytesPerRow == rowBytes {
            buffer.update(from: source, count: rowBytes * height)
            return
        }
        for y in 0..<height {
            (buffer + y * rowBytes).update(from: source + y * frame.bytesPerRow, count: rowBytes)
        }
    }

    private func greys() {
        let scale = scale, width = width, width1 = width1, height1 = height1
        let divisor = Float(3 * scale * scale)
        let frame = current
        current1.withUnsafeMutableBufferPointer { grey in
            for y1 in 0..<height1 {
                for x1 in 0..<width1 {
                    var sum = 0
                    for dy in 0..<scale {
                        var p = frame + ((y1 * scale + dy) * width + x1 * scale) * 4
                        for _ in 0..<scale {
                            sum += Int(p[0]) + Int(p[1]) + Int(p[2])
                            p += 4
                        }
                    }
                    grey[y1 * width1 + x1] = Float(sum) / divisor
                }
            }
        }
        let width2 = width2, height2 = height2
        current1.withUnsafeBufferPointer { fine in
            current2.withUnsafeMutableBufferPointer { coarse in
                for y2 in 0..<height2 {
                    let row = y2 * 2 * width1
                    for x2 in 0..<width2 {
                        let i = row + x2 * 2
                        coarse[y2 * width2 + x2] = (fine[i] + fine[i + 1] + fine[i + width1] + fine[i + width1 + 1]) * 0.25
                    }
                }
            }
        }
    }

    private func measureTexture() -> Int {
        var count = 0
        let tile1 = 8, width1 = width1, height1 = height1
        current1.withUnsafeBufferPointer { grey in
            for r in 0..<rows {
                let y0 = r * tile1, y1 = min(y0 + tile1, height1)
                for c in 0..<columns {
                    let x0 = c * tile1, x1 = min(x0 + tile1, width1)
                    let t = r * columns + c
                    guard x1 > x0, y1 > y0 else {
                        textured[t] = false
                        continue
                    }
                    var sum: Float = 0
                    for y in y0..<y1 {
                        for x in x0..<x1 {
                            sum += grey[y * width1 + x]
                        }
                    }
                    let n = Float((x1 - x0) * (y1 - y0))
                    let mean = sum / n
                    var deviation: Float = 0
                    for y in y0..<y1 {
                        for x in x0..<x1 {
                            deviation += abs(grey[y * width1 + x] - mean)
                        }
                    }
                    textured[t] = deviation / n > Self.texturedGreyDeviation
                    if textured[t] {
                        count += 1
                    }
                }
            }
        }
        return count
    }

    private enum Coarse: Equatable {
        case value((x: Int, y: Int))
        case ambiguous

        static func == (lhs: Coarse, rhs: Coarse) -> Bool {
            switch (lhs, rhs) {
            case (.ambiguous, .ambiguous): true
            case let (.value(a), .value(b)): a == b
            default: false
            }
        }
    }

    private struct Candidate {
        let shift: (x: Int, y: Int)
        let score: Float
        let agreement: Float
        let evaluable: Int
    }

    private func bestShift(sweeping: Bool = false) -> Coarse? {
        var shifts: [(x: Int, y: Int)] = []
        for peak in correlator.peaks(from: previous2, to: current2, count: Self.peakCount) {
            shifts.append((peak.dx * 2, peak.dy * 2))
        }
        let found = shifts
        var rungs: [(x: Int, y: Int)] = []
        for (i, a) in found.enumerated() where !sweeping {
            for b in found[(i + 1)...] where a.x == b.x || a.y == b.y {
                rungs.append(((a.x + b.x) / 2, (a.y + b.y) / 2))
                rungs.append((2 * a.x - b.x, 2 * a.y - b.y))
                rungs.append((2 * b.x - a.x, 2 * b.y - a.y))
            }
        }
        shifts.append(contentsOf: rungs)
        shifts.append(contentsOf: [(0, 0), (lastShift.x / scale, lastShift.y / scale)])
        for k in [2, 4, 6] {
            shifts.append(contentsOf: [(0, k), (0, -k), (k, 0), (-k, 0)])
        }
        if sweeping {
            shifts = []
            for k in stride(from: -(height1 * 3 / 4), through: height1 * 3 / 4, by: 2) {
                shifts.append((0, k))
            }
            for k in stride(from: -(width1 * 3 / 4), through: width1 * 3 / 4, by: 2) where k != 0 {
                shifts.append((k, 0))
            }
        }
        lap("peaks")
        var ranked: [Candidate] = []
        var seen = Set<Int>()
        let minimum = max(10, texturedCount / 5)
        var coarse: [Candidate] = []
        var tried: [(x: Int, y: Int)] = []
        for around in shifts where abs(around.x) * 4 <= width1 * 3 && abs(around.y) * 4 <= height1 * 3 {
            guard !tried.contains(where: { abs($0.x - around.x) <= 1 && abs($0.y - around.y) <= 1 }) else {
                continue
            }
            tried.append(around)
            levelResiduals(level: 2, shift: (around.x / 2, around.y / 2), rowStep: 1)
            if let candidate = score(shift: around, agree: Self.halfPointLevel.agree, cap: Self.halfPointLevel.cap), candidate.evaluable >= minimum {
                coarse.append(candidate)
            }
        }
        var toRefine = coarse.sorted(by: { $0.score < $1.score }).prefix(3).map(\.shift)
        var rungScores: [Candidate] = []
        for rung in rungs where abs(rung.x) * 4 <= width1 * 3 && abs(rung.y) * 4 <= height1 * 3 && !rungScores.contains(where: { abs($0.shift.x - rung.x) <= 1 && abs($0.shift.y - rung.y) <= 1 }) {
            levelResiduals(level: 1, shift: rung, rowStep: 4, every: 3)
            if let candidate = score(shift: rung, agree: Self.pointLevel.agree, cap: Self.pointLevel.cap) {
                rungScores.append(candidate)
            }
        }
        for rung in rungScores.sorted(by: { $0.score < $1.score }).prefix(3) where !toRefine.contains(where: { abs($0.x - rung.shift.x) <= 1 && abs($0.y - rung.shift.y) <= 1 }) {
            toRefine.append(rung.shift)
        }
        let musts: [(x: Int, y: Int)] = (sweeping ? [shifts.first].compactMap { $0 } : found) + [(lastShift.x / scale, lastShift.y / scale)]
        for must in musts.map({ ($0.x, $0.y) }) {
            if let candidate = coarse.first(where: { abs($0.shift.x - must.0) <= 1 && abs($0.shift.y - must.1) <= 1 }), !toRefine.contains(where: { abs($0.x - candidate.shift.x) <= 1 && abs($0.y - candidate.shift.y) <= 1 }) {
                toRefine.append(candidate.shift)
            }
        }
        for around in toRefine {
            guard let candidate = refine(around), candidate.evaluable >= minimum else {
                continue
            }
            let key = (candidate.shift.x + 1 << 15) * 1 << 16 + (candidate.shift.y + 1 << 15)
            guard seen.insert(key).inserted else {
                continue
            }
            note("L1 \(candidate.shift) score \(candidate.score) agree \(candidate.agreement) n \(candidate.evaluable)/\(texturedCount)")
            ranked.append(candidate)
        }
        ranked.sort { $0.score < $1.score }
        lap("refine ×\(tried.count)")
        guard let first = ranked.first else {
            return nil
        }
        var settled = [settle((x: first.shift.x * scale, y: first.shift.y * scale))]
        var picked = [first.shift]
        for rival in ranked.dropFirst() where picked.count < Self.rivalCount && rival.score < first.score * 3 + 12 {
            guard picked.allSatisfy({ max(abs($0.x - rival.shift.x), abs($0.y - rival.shift.y)) >= 6 }) else {
                continue
            }
            picked.append(rival.shift)
            settled.append(settle((x: rival.shift.x * scale, y: rival.shift.y * scale)))
        }
        lap("settle ×\(settled.count)")
        var judged: [Candidate] = []
        for candidate in settled.compactMap({ $0 }).sorted(by: { $0.score < $1.score }) where !judged.contains(where: { max(abs($0.shift.x - candidate.shift.x), abs($0.shift.y - candidate.shift.y)) < 6 * scale }) {
            judged.append(candidate)
        }
        var decidedByParts = false
        if judged.count > 1, (judged[0].shift.x != 0 && judged[0].shift.y != 0) || (judged[1].shift.x != 0 && judged[1].shift.y != 0) {
            let first = agreementWithParts(judged[0].shift), second = agreementWithParts(judged[1].shift)
            if second > first + Self.decisivePartsShareGap {
                judged.swapAt(0, 1)
                decidedByParts = true
            }
        }
        guard let best = judged.first, best.agreement >= 0.5, best.evaluable >= minimum else {
            return nil
        }
        let continues = lastShift != (0, 0) && abs(best.shift.x - lastShift.x) <= scale && abs(best.shift.y - lastShift.y) <= scale
        let clearlyBest = best.agreement >= 0.65 && judged.dropFirst().allSatisfy { $0.agreement + 0.25 <= best.agreement }
        guard best.score <= Self.deviceAcceptGreyLimit || (continues && clearlyBest && best.score <= Self.deviceAcceptGreyLimit * 1.5) else {
            return nil
        }
        if !decidedByParts, judged.count > 1, judged[1].score < best.score * 1.25 + 0.5 {
            return .ambiguous
        }
        return .value(best.shift)
    }

    private func agreementWithParts(_ shift: (x: Int, y: Int)) -> Float {
        var fitting = 0, counted = 0
        for t in 0..<(columns * rows) where textured[t] {
            var least = deviceResidual(tile: t, shift: shift)
            if shift.x != 0, shift.y != 0 {
                for part in [(0, shift.y), (shift.x, 0)] {
                    let residual = deviceResidual(tile: t, shift: part)
                    if !residual.isNaN, residual < least || least.isNaN {
                        least = residual
                    }
                }
            }
            if !least.isNaN {
                counted += 1
                if least < Self.deviceLevel.agree {
                    fitting += 1
                }
            }
        }
        return counted > 0 ? Float(fitting) / Float(counted) : 0
    }

    private func refine(_ around: (x: Int, y: Int)) -> Candidate? {
        var best = around
        var bestScore: Float = .infinity
        for dy in -1...1 {
            for dx in -1...1 {
                let shift = (x: around.x + dx, y: around.y + dy)
                levelResiduals(level: 1, shift: shift, rowStep: 4, every: 3)
                if let candidate = score(shift: shift, agree: Self.pointLevel.agree, cap: Self.pointLevel.cap), candidate.score < bestScore {
                    bestScore = candidate.score
                    best = shift
                }
            }
        }
        levelResiduals(level: 1, shift: best, rowStep: 4, every: 1)
        return score(shift: best, agree: Self.pointLevel.agree, cap: Self.pointLevel.cap)
    }

    private func settle(_ around: (x: Int, y: Int)) -> Candidate? {
        var best: Candidate?
        let reach = scale - 1
        let minimum = max(10, texturedCount / 5)
        for againstCanvas in [true, false] {
            func residuals(shift: (x: Int, y: Int), every: Int) {
                let at = (position.x + shift.x, position.y + shift.y)
                for t in 0..<(columns * rows) {
                    guard textured[t], previousFlags[t] == 0, (t / columns + t % columns) % every == 0 else {
                        self.residuals[t] = .nan
                        continue
                    }
                    self.residuals[t] = againstCanvas ? canvas.residual(of: current, width: width, height: height, tile: tileRect(t), at: at) : deviceResidual(tile: t, shift: shift)
                }
            }
            var bestShift = around
            var bestScore: Float = .infinity
            for dy in -reach...reach {
                for dx in -reach...reach {
                    let shift = (x: around.x + dx, y: around.y + dy)
                    residuals(shift: shift, every: 5)
                    if let candidate = score(shift: shift, agree: Self.deviceLevel.agree, cap: Self.deviceLevel.cap, unit: 1), candidate.score < bestScore {
                        bestScore = candidate.score
                        bestShift = shift
                    }
                }
            }
            residuals(shift: bestShift, every: 1)
            best = score(shift: bestShift, agree: Self.deviceLevel.agree, cap: Self.deviceLevel.cap, unit: 1)
            if let best, best.evaluable >= minimum {
                note("device \(best.shift) score \(best.score) agree \(best.agreement) n \(best.evaluable)\(againstCanvas ? "" : " vs frame")")
                return best
            }
            best = nil
        }
        return nil
    }

    private func score(shift: (x: Int, y: Int), agree: Float, cap: Float, unit: Int? = nil) -> Candidate? {
        var sum: Float = 0
        var evaluable = 0
        var agreed = 0
        let far = excludesPinned && max(abs(shift.x), abs(shift.y)) * (unit ?? scale) >= tile
        let move = (x: shift.x * (unit ?? scale), y: shift.y * (unit ?? scale))
        for t in 0..<(columns * rows) where textured[t] && !(far && (stayPut[t] || pinnedBehind(t, move: move))) {
            let residual = residuals[t]
            if residual.isNaN {
                continue
            }
            evaluable += 1
            sum += min(residual, cap)
            if residual < agree {
                agreed += 1
            }
        }
        guard evaluable > 0 else {
            return nil
        }
        return Candidate(shift: shift, score: sum / Float(evaluable), agreement: Float(agreed) / Float(evaluable), evaluable: evaluable)
    }

    private func pinnedBehind(_ t: Int, move: (x: Int, y: Int)) -> Bool {
        func floorDivide(_ a: Int, _ b: Int) -> Int { a >= 0 ? a / b : -((-a + b - 1) / b) }
        let x = t % columns * tile + move.x, y = t / columns * tile + move.y
        let c0 = floorDivide(x, tile), r0 = floorDivide(y, tile)
        for r in r0...(r0 + (y - r0 * tile != 0 ? 1 : 0)) where r >= 0 && r < rows {
            for c in c0...(c0 + (x - c0 * tile != 0 ? 1 : 0)) where c >= 0 && c < columns && (stayPut[r * columns + c] || previousFlags[r * columns + c] != 0) {
                return true
            }
        }
        return false
    }

    private func refine(_ around: (x: Int, y: Int)) -> (x: Int, y: Int) {
        var best = around
        var bestScore: Float = .infinity
        for dy in -1...1 {
            for dx in -1...1 {
                let shift = (x: around.x + dx, y: around.y + dy)
                levelResiduals(level: 1, shift: shift, rowStep: 2)
                if let candidate = score(shift: shift, agree: Self.pointLevel.agree, cap: Self.pointLevel.cap), candidate.score < bestScore {
                    bestScore = candidate.score
                    best = shift
                }
            }
        }
        return best
    }

    private func levelResiduals(level: Int, shift: (x: Int, y: Int), rowStep: Int, every: Int = 1) {
        let (w, h, tileSize) = level == 1 ? (width1, height1, 8) : (width2, height2, 4)
        let cur = level == 1 ? current1 : current2
        let prev = level == 1 ? previous1 : previous2
        cur.withUnsafeBufferPointer { a in
            prev.withUnsafeBufferPointer { b in
                for r in 0..<rows {
                    let y0 = r * tileSize, y1 = min(y0 + tileSize, h)
                    for c in 0..<columns {
                        let t = r * columns + c
                        guard textured[t], (r + c) % every == 0 else {
                            residuals[t] = .nan
                            continue
                        }
                        let x0 = c * tileSize, x1 = min(x0 + tileSize, w)
                        guard x1 > x0, y1 > y0, x0 + shift.x >= 0, x1 + shift.x <= w, y0 + shift.y >= 0, y1 + shift.y <= h else {
                            residuals[t] = .nan
                            continue
                        }
                        var sum: Float = 0
                        var n = 0
                        var y = y0
                        while y < y1 {
                            let rowA = y * w, rowB = (y + shift.y) * w + shift.x
                            for x in x0..<x1 {
                                sum += abs(a[rowA + x] - b[rowB + x])
                            }
                            n += x1 - x0
                            y += rowStep
                        }
                        residuals[t] = sum / Float(n)
                    }
                }
            }
        }
    }

    enum Anchor {
        static let top: UInt8 = 1
        static let bottom: UInt8 = 2
        static let left: UInt8 = 4
        static let right: UInt8 = 8
    }

    private func classify(shift: (x: Int, y: Int)) -> Bool {
        let hypotheses: [(x: Int, y: Int)] = [(shift.x, shift.y), (0, 0), (shift.x, 0), (0, shift.y)]
        var voted = false
        let far = max(abs(shift.x), abs(shift.y)) >= tile
        for t in 0..<(columns * rows) where textured[t] {
            if far, pinnedBehind(t, move: shift) {
                continue
            }
            let rS = deviceResidual(tile: t, shift: hypotheses[0])
            let rZ = deviceResidual(tile: t, shift: hypotheses[1])
            let rX = deviceResidual(tile: t, shift: hypotheses[2])
            let rY = deviceResidual(tile: t, shift: hypotheses[3])
            guard !rS.isNaN else {
                continue
            }
            let least = [rS, rZ, rX, rY].filter { !$0.isNaN }.min() ?? rS
            if least > Self.deviceLevel.agree {
                changing[t] = min(1, changing[t] + 0.34)
                continue
            }
            changing[t] *= 0.5
            if shift.x != 0 {
                let follows = min(rS.orInfinite, rX.orInfinite), stays = min(rY.orInfinite, rZ.orInfinite)
                if min(follows, stays) <= Self.deviceLevel.agree, abs(stays - follows) >= Self.decisiveVoteGreyGap {
                    followX[t] = followX[t] * 0.6 + 0.4 * max(-1, min(1, (stays - follows) / (stays + follows + 4)))
                    voted = true
                }
            }
            if shift.y != 0 {
                let follows = min(rS.orInfinite, rY.orInfinite), stays = min(rX.orInfinite, rZ.orInfinite)
                if min(follows, stays) <= Self.deviceLevel.agree, abs(stays - follows) >= Self.decisiveVoteGreyGap {
                    followY[t] = followY[t] * 0.6 + 0.4 * max(-1, min(1, (stays - follows) / (stays + follows + 4)))
                    voted = true
                }
            }
        }
        return voted
    }

    private func deviceResidual(tile t: Int, shift: (x: Int, y: Int)) -> Float {
        let rect = tileRect(t)
        let x0 = rect.x, y0 = rect.y, x1 = rect.x + rect.width, y1 = rect.y + rect.height
        guard x0 + shift.x >= 0, x1 + shift.x <= width, y0 + shift.y >= 0, y1 + shift.y <= height else {
            return .nan
        }
        var sum = 0
        var n = 0
        var y = y0
        while y < y1 {
            var a = current + (y * width + x0) * 4
            var b = previous + ((y + shift.y) * width + x0 + shift.x) * 4
            var x = x0
            while x < x1 {
                sum += abs(Int(a[0]) - Int(b[0])) + abs(Int(a[1]) - Int(b[1])) + abs(Int(a[2]) - Int(b[2]))
                a += 16
                b += 16
                x += 4
                n += 1
            }
            y += 2
        }
        return Float(sum) / Float(3 * n)
    }

    func tileRect(_ t: Int) -> (x: Int, y: Int, width: Int, height: Int) {
        let c = t % columns, r = t / columns
        let x = c * tile, y = r * tile
        return (x, y, min(tile, width - x), min(tile, height - y))
    }

    private func assignFlags() {
        func settled(_ votes: [Float], _ t: Int) -> Float? {
            abs(votes[t]) >= 0.2 ? votes[t] : nil
        }
        let all = 0..<(columns * rows)
        let unknown = Float.nan
        func fill(_ values: [Float], step: Int, length: Int, runs: Int, runStride: Int, combine: (Float, Float) -> Float) -> [Float] {
            var before = [Float](repeating: unknown, count: values.count), after = before
            for run in 0..<runs {
                let start = run * runStride
                var last = unknown
                for i in 0..<length {
                    let t = start + i * step
                    if !values[t].isNaN { last = values[t] }
                    before[t] = last
                }
                last = unknown
                for i in stride(from: length - 1, through: 0, by: -1) {
                    let t = start + i * step
                    if !values[t].isNaN { last = values[t] }
                    after[t] = last
                }
            }
            return all.map { t in
                if !values[t].isNaN { return values[t] }
                switch (before[t].isNaN, after[t].isNaN) {
                case (false, false): return combine(before[t], after[t])
                case (false, true): return before[t]
                case (true, false): return after[t]
                default: return unknown
                }
            }
        }
        let ownY = all.map { settled(followY, $0) ?? unknown }, ownX = all.map { settled(followX, $0) ?? unknown }
        var vertical = fill(ownY, step: 1, length: columns, runs: rows, runStride: columns) { ($0 + $1) / 2 }
        var horizontal = fill(ownX, step: columns, length: rows, runs: columns, runStride: 1) { ($0 + $1) / 2 }
        vertical = fill(vertical, step: columns, length: rows, runs: columns, runStride: 1) { min($0, $1) }
        horizontal = fill(horizontal, step: 1, length: columns, runs: rows, runStride: columns) { min($0, $1) }
        for r in 0..<rows {
            for c in 0..<columns {
                let t = r * columns + c
                var flag: UInt8 = 0
                let wasVertical = previousFlags[t] & (Anchor.top | Anchor.bottom) != 0
                if !vertical[t].isNaN, vertical[t] < (wasVertical ? -0.1 : -0.2) {
                    flag |= r * 2 < rows ? Anchor.top : Anchor.bottom
                }
                let wasHorizontal = previousFlags[t] & (Anchor.left | Anchor.right) != 0
                if !horizontal[t].isNaN, horizontal[t] < (wasHorizontal ? -0.1 : -0.2) {
                    flag |= c * 2 < columns ? Anchor.left : Anchor.right
                }
                flags[t] = flag
            }
        }
    }

    struct Band: Equatable {
        var top: UInt8 = 0
        var bottom: UInt8 = 0
        var left: UInt8 = 0
        var right: UInt8 = 0
    }

    private func anchorX(_ flag: UInt8, extremes: (minX: Int, maxX: Int, minY: Int, maxY: Int), position: (x: Int, y: Int)) -> Int {
        flag & Anchor.left != 0 ? extremes.minX : flag & Anchor.right != 0 ? extremes.maxX : position.x
    }

    private func anchorY(_ flag: UInt8, extremes: (minX: Int, maxX: Int, minY: Int, maxY: Int), position: (x: Int, y: Int)) -> Int {
        flag & Anchor.top != 0 ? extremes.minY : flag & Anchor.bottom != 0 ? extremes.maxY : position.y
    }

    private func splitBands(shift: (x: Int, y: Int)) {
        for t in 0..<(columns * rows) {
            let rect = tileRect(t)
            var band = Band(
                top: flags[t] & Anchor.top != 0 ? UInt8(rect.height) : 0,
                bottom: flags[t] & Anchor.bottom != 0 ? UInt8(rect.height) : 0,
                left: flags[t] & Anchor.left != 0 ? UInt8(rect.width) : 0,
                right: flags[t] & Anchor.right != 0 ? UInt8(rect.width) : 0
            )
            if flags[t] & (Anchor.top | Anchor.bottom) == previousFlags[t] & (Anchor.top | Anchor.bottom) {
                band.top = previousBands[t].top
                band.bottom = previousBands[t].bottom
            }
            if flags[t] & (Anchor.left | Anchor.right) == previousFlags[t] & (Anchor.left | Anchor.right) {
                band.left = previousBands[t].left
                band.right = previousBands[t].right
            }
            bands[t] = band
        }
        for r in 0..<(rows - 1) where shift.y != 0 {
            var c = 0
            while c < columns {
                let t = r * columns + c, u = t + columns
                let pair = (flags[t] & (Anchor.top | Anchor.bottom), flags[u] & (Anchor.top | Anchor.bottom))
                var end = c
                while end + 1 < columns, (flags[r * columns + end + 1] & (Anchor.top | Anchor.bottom), flags[u + end + 1 - c] & (Anchor.top | Anchor.bottom)) == pair {
                    end += 1
                }
                let topEdge = pair.0 & Anchor.top != 0 && pair.1 & Anchor.top == 0
                let bottomEdge = pair.0 & Anchor.bottom == 0 && pair.1 & Anchor.bottom != 0
                if topEdge || bottomEdge {
                    let first = tileRect(t), last = tileRect(r * columns + end), below = tileRect(u)
                    let verdicts = stripVerdicts(x0: first.x, x1: last.x + last.width, y0: first.y, y1: below.y + below.height, acrossRows: true, shift: shift)
                    if topEdge, let edge = verdicts.lastIndex(where: { $0 == .stays }).map({ ($0 + 1) * 2 }) {
                        for k in c...end {
                            let above = r * columns + k
                            bands[above].top = UInt8(min(edge, first.height))
                            bands[above + columns].top = UInt8(max(0, min(below.height, edge - first.height)))
                        }
                    }
                    if bottomEdge, let edge = verdicts.firstIndex(where: { $0 == .stays }).map({ $0 * 2 }) {
                        for k in c...end {
                            let above = r * columns + k
                            bands[above].bottom = UInt8(max(0, first.height - edge))
                            bands[above + columns].bottom = UInt8(below.height - max(0, min(below.height, edge - first.height)))
                        }
                    }
                }
                c = end + 1
            }
        }
        for c in 0..<(columns - 1) where shift.x != 0 {
            var r = 0
            while r < rows {
                let t = r * columns + c, u = t + 1
                let pair = (flags[t] & (Anchor.left | Anchor.right), flags[u] & (Anchor.left | Anchor.right))
                var end = r
                while end + 1 < rows, (flags[(end + 1) * columns + c] & (Anchor.left | Anchor.right), flags[(end + 1) * columns + c + 1] & (Anchor.left | Anchor.right)) == pair {
                    end += 1
                }
                let leftEdge = pair.0 & Anchor.left != 0 && pair.1 & Anchor.left == 0
                let rightEdge = pair.0 & Anchor.right == 0 && pair.1 & Anchor.right != 0
                if leftEdge || rightEdge {
                    let first = tileRect(t), last = tileRect(end * columns + c), beside = tileRect(u)
                    let verdicts = stripVerdicts(x0: first.x, x1: beside.x + beside.width, y0: first.y, y1: last.y + last.height, acrossRows: false, shift: shift)
                    if leftEdge, let edge = verdicts.lastIndex(where: { $0 == .stays }).map({ ($0 + 1) * 2 }) {
                        for k in r...end {
                            let left = k * columns + c
                            bands[left].left = UInt8(min(edge, first.width))
                            bands[left + 1].left = UInt8(max(0, min(beside.width, edge - first.width)))
                        }
                    }
                    if rightEdge, let edge = verdicts.firstIndex(where: { $0 == .stays }).map({ $0 * 2 }) {
                        for k in r...end {
                            let left = k * columns + c
                            bands[left].right = UInt8(max(0, first.width - edge))
                            bands[left + 1].right = UInt8(beside.width - max(0, min(beside.width, edge - first.width)))
                        }
                    }
                }
                r = end + 1
            }
        }
    }

    private enum Verdict {
        case stays, follows, unsure
    }

    private func stripVerdicts(x0: Int, x1: Int, y0: Int, y1: Int, acrossRows: Bool, shift: (x: Int, y: Int)) -> [Verdict] {
        let count = acrossRows ? (y1 - y0) / 2 : (x1 - x0) / 2
        var verdicts: [Verdict] = []
        for i in 0..<count {
            let rect = acrossRows ? (x0, y0 + i * 2, x1, y0 + i * 2 + 2) : (x0 + i * 2, y0, x0 + i * 2 + 2, y1)
            let rS = stripResidual(rect, shift: shift), rZ = stripResidual(rect, shift: (0, 0))
            let rX = stripResidual(rect, shift: (shift.x, 0)), rY = stripResidual(rect, shift: (0, shift.y))
            guard !rS.isNaN else {
                verdicts.append(.unsure)
                continue
            }
            let stays = acrossRows ? min(rZ.orInfinite, rX.orInfinite) : min(rZ.orInfinite, rY.orInfinite)
            let follows = acrossRows ? min(rS.orInfinite, rY.orInfinite) : min(rS.orInfinite, rX.orInfinite)
            if stays <= Self.deviceLevel.agree, stays * 1.5 + 2 < follows {
                verdicts.append(.stays)
            } else if follows <= Self.deviceLevel.agree, follows * 1.5 + 2 < stays {
                verdicts.append(.follows)
            } else {
                verdicts.append(.unsure)
            }
        }
        return verdicts
    }

    private func stripResidual(_ rect: (x0: Int, y0: Int, x1: Int, y1: Int), shift: (x: Int, y: Int)) -> Float {
        guard rect.x0 + shift.x >= 0, rect.x1 + shift.x <= width, rect.y0 + shift.y >= 0, rect.y1 + shift.y <= height else {
            return .nan
        }
        var sum = 0, n = 0
        var y = rect.y0
        while y < rect.y1 {
            var x = rect.x0
            while x < rect.x1 {
                let a = current + (y * width + x) * 4
                let b = previous + ((y + shift.y) * width + x + shift.x) * 4
                sum += abs(Int(a[0]) - Int(b[0])) + abs(Int(a[1]) - Int(b[1])) + abs(Int(a[2]) - Int(b[2]))
                n += 1
                x += 2
            }
            y += 1
        }
        return n > 0 ? Float(sum) / Float(3 * n) : .nan
    }

    private func forEachRun(of t: Int, bands band: Band, _ body: (_ y: Int, _ x0: Int, _ x1: Int, _ flags: UInt8) -> Void) {
        let rect = tileRect(t)
        for row in 0..<rect.height {
            let rowFlag: UInt8 = row < Int(band.top) ? Anchor.top : row >= rect.height - Int(band.bottom) ? Anchor.bottom : 0
            let parts: [(Int, Int, UInt8)] = [
                (0, Int(band.left), Anchor.left),
                (Int(band.left), rect.width - Int(band.right), 0),
                (rect.width - Int(band.right), rect.width, Anchor.right),
            ]
            for part in parts where part.1 > part.0 {
                body(rect.y + row, rect.x + part.0, rect.x + part.1, rowFlag | part.2)
            }
        }
    }

    private func paint(movedAnchors before: (minX: Int, maxX: Int, minY: Int, maxY: Int)) -> Bool {
        for t in 0..<(columns * rows) where flags[t] != previousFlags[t] {
            if previousFlags[t] != 0 {
                guard flags[t] == 0 else {
                    continue
                }
                forEachRun(of: t, bands: previousBands[t]) { y, x0, x1, runFlags in
                    guard runFlags != 0 else {
                        return
                    }
                    let at = (x: anchorX(runFlags, extremes: before, position: previousPosition), y: anchorY(runFlags, extremes: before, position: previousPosition))
                    canvas.releasePinned(rect: (at.x + x0, at.y + y, x1 - x0, 1), flags: runFlags)
                }
            } else {
                let rect = tileRect(t), was = previousBands[t]
                forEachRun(of: t, bands: bands[t]) { y, x0, x1, runFlags in
                    let row = y - rect.y
                    guard runFlags != 0, row >= Int(was.top), row < rect.height - Int(was.bottom) else {
                        return
                    }
                    let from = max(x0, rect.x + Int(was.left)), to = min(x1, rect.x + rect.width - Int(was.right))
                    if to > from {
                        canvas.markPinned(rect: (previousPosition.x + from, previousPosition.y + y, to - from, 1), flags: runFlags)
                    }
                }
            }
        }
        var movedFlags: UInt8 = 0
        if extremes.minX != before.minX { movedFlags |= Anchor.left }
        if extremes.maxX != before.maxX { movedFlags |= Anchor.right }
        if extremes.minY != before.minY { movedFlags |= Anchor.top }
        if extremes.maxY != before.maxY { movedFlags |= Anchor.bottom }
        if movedFlags != 0 {
            canvas.clearPinned(anchoredTo: movedFlags)
        }
        var needed = ScrollCanvas.Bounds(x0: position.x, y0: position.y, x1: position.x + width, y1: position.y + height)
        var used: UInt8 = 0
        for t in 0..<(columns * rows) {
            used |= flags[t]
        }
        for flag in [Anchor.top, Anchor.bottom, Anchor.left, Anchor.right] where used & flag != 0 {
            let x = anchorX(flag, extremes: extremes, position: position), y = anchorY(flag, extremes: extremes, position: position)
            needed = needed.union(ScrollCanvas.Bounds(x0: x, y0: y, x1: x + width, y1: y + height))
        }
        if !canvas.ensure(needed) {
            hitLimit = true
        }
        var content: ScrollCanvas.Bounds?
        var pinned: ScrollCanvas.Bounds?
        for r in 0..<rows {
            let tileHeight = min(tile, height - r * tile)
            for row in 0..<tileHeight {
                let y = r * tile + row
                var runStart = 0
                var runFlags: UInt8 = 0
                var runOpen = false
                func flush(to end: Int) {
                    guard runOpen, end > runStart else {
                        return
                    }
                    let at = (x: anchorX(runFlags, extremes: extremes, position: position), y: anchorY(runFlags, extremes: extremes, position: position))
                    let painted = runFlags == 0
                        ? canvas.paintContentRow(current, width: width, y: y, x0: runStart, x1: end, at: at, edge: Self.barWidth * scale)
                        : canvas.paintPinnedRow(current, width: width, y: y, x0: runStart, x1: end, at: at, flags: runFlags)
                    if let painted {
                        if runFlags == 0 {
                            content = content.map { $0.union(painted) } ?? painted
                        } else {
                            pinned = pinned.map { $0.union(painted) } ?? painted
                        }
                    }
                }
                for c in 0..<columns {
                    let t = r * columns + c
                    let band = bands[t]
                    let tileWidth = min(tile, width - c * tile), x0 = c * tile
                    let rowFlag: UInt8 = row < Int(band.top) ? Anchor.top : row >= tileHeight - Int(band.bottom) ? Anchor.bottom : 0
                    let parts: [(Int, Int, UInt8)] = [
                        (0, Int(band.left), Anchor.left),
                        (Int(band.left), tileWidth - Int(band.right), 0),
                        (tileWidth - Int(band.right), tileWidth, Anchor.right),
                    ]
                    for part in parts where part.1 > part.0 {
                        let partFlags = rowFlag | part.2
                        if !runOpen || partFlags != runFlags {
                            flush(to: x0 + part.0)
                            runStart = x0 + part.0
                            runFlags = partFlags
                            runOpen = true
                        }
                    }
                }
                flush(to: width)
            }
        }
        if let content {
            canvas.painted(content, refreshingOutside: ScrollCanvas.Bounds(x0: previousPosition.x, y0: previousPosition.y, x1: previousPosition.x + width, y1: previousPosition.y + height))
        }
        if let pinned {
            canvas.painted(pinned)
        }
        return content != nil || pinned != nil
    }

    public func preview() -> CGImage? {
        canvas.previewImage(byteOrder: byteOrder)
    }

    public func image(colorSpace: CGColorSpace? = nil) -> CGImage? {
        overshoot.finish(width: width, height: height)
        let space = colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!
        guard let seen = canvas.seen else {
            return nil
        }
        if composes, !keysIncomplete, frames > 1 {
            let kept = overshoot.kept(of: seen) { edge, base, reach in flatBeyond(edge: edge, base: base, reach: reach) }
            if let composed = composed(over: kept, excludingBeyond: kept) {
                return croppedImage(composed, over: kept, to: kept, colorSpace: space)
            }
        }
        return canvas.image(byteOrder: byteOrder, colorSpace: space, keeping: overshoot.kept(of: seen) { edge, base, reach in canvas.isBlank(ScrollOvershoot.region(edge, base: base, reach: reach)) })
    }

    private func collectBandVotes() {
        let move = (x: position.x - voteReferencePosition.x, y: position.y - voteReferencePosition.y)
        guard max(abs(move.x), abs(move.y)) >= Self.voteSpacing * scale else {
            return
        }
        bandVotes.add(from: voteReference, to: current, shift: move, scale: scale, edge: Self.barWidth * scale)
        voteReference.update(from: current, count: width * height * 4)
        voteReferencePosition = position
    }

    private func recordKey(force: Bool = false) {
        guard !keysIncomplete else {
            return
        }
        let reaching = [position.x < reach.minX, position.x > reach.maxX, position.y < reach.minY, position.y > reach.maxY]
        for i in 0..<4 where reachingBefore[i] && !reaching[i] && frames > 1 {
            furthest[i] = ScrollKeyFrame(x: previousPosition.x, y: previousPosition.y, pixels: Array(UnsafeBufferPointer(start: previous, count: width * height * 4)))
        }
        reachingBefore = reaching
        reach = (min(reach.minX, position.x), max(reach.maxX, position.x), min(reach.minY, position.y), max(reach.maxY, position.y))
        let tile = 16
        func floorDivide(_ a: Int, _ b: Int) -> Int { a >= 0 ? a / b : -((-a + b - 1) / b) }
        let tx0 = floorDivide(position.x, tile), tx1 = floorDivide(position.x + width - 1, tile)
        let ty0 = floorDivide(position.y, tile), ty1 = floorDivide(position.y + height - 1, tile)
        var fresh = 0
        for ty in ty0...ty1 {
            for tx in tx0...tx1 where !keyCoverage.contains((tx + (1 << 20)) << 24 | (ty + (1 << 20))) {
                fresh += 1
            }
        }
        let total = (tx1 - tx0 + 1) * (ty1 - ty0 + 1)
        if let last = keys.last, abs(position.x - last.x) * keySpacing < width, abs(position.y - last.y) * keySpacing < height, fresh * 100 < total * 3, !force {
            return
        }
        for ty in ty0...ty1 {
            for tx in tx0...tx1 {
                keyCoverage.insert((tx + (1 << 20)) << 24 | (ty + (1 << 20)))
            }
        }
        appendKey()
    }

    private func appendKey() {
        guard !keysIncomplete, !keys.contains(where: { $0.x == position.x && $0.y == position.y }) else {
            return
        }
        keys.append(ScrollKeyFrame(x: position.x, y: position.y, pixels: Array(UnsafeBufferPointer(start: current, count: width * height * 4))))
        keyBytes += width * height * 4
        while keyBytes > keyBudget {
            let droppable = (1..<max(1, keys.count - 1)).first { i in
                abs(keys[i + 1].x - keys[i - 1].x) * 10 <= width * 6 && abs(keys[i + 1].y - keys[i - 1].y) * 10 <= height * 6
            }
            guard let droppable else {
                keysIncomplete = true
                keys.removeAll()
                keyBytes = 0
                return
            }
            keys.remove(at: droppable)
            keyBytes -= width * height * 4
        }
    }

    private func composed(over bounds: ScrollCanvas.Bounds, excludingBeyond limit: ScrollCanvas.Bounds) -> Data? {
        var all = keys
        for held in (0..<4).compactMap({ extremeFrame($0) }) where !all.contains(where: { $0.x == held.x && $0.y == held.y }) {
            all.append(held)
        }
        let last = ScrollKeyFrame(x: position.x, y: position.y, pixels: Array(UnsafeBufferPointer(start: previous, count: width * height * 4)))
        all.removeAll { $0.x == position.x && $0.y == position.y }
        all.insert(last, at: 0)
        let rested = all.filter { $0.x >= limit.x0 - 1 && $0.y >= limit.y0 - 1 && $0.x + width <= limit.x1 + 1 && $0.y + height <= limit.y1 + 1 }
        if !rested.isEmpty {
            all = rested
        }
        guard bounds.width * bounds.height <= ScrollCaptureLimits.standard.maxPixels else {
            return nil
        }
        let bands = bandVotes.bands(scale: scale)
        let blobs = bandVotes.blobs(bands: bands, scale: scale)
        return ScrollComposer.compose(keys: all, width: width, height: height, bounds: bounds, bands: bands, blobs: blobs, edge: Self.barWidth * scale)
    }

    private func extremeFrame(_ i: Int) -> ScrollKeyFrame? {
        if reachingBefore[i] {
            return ScrollKeyFrame(x: position.x, y: position.y, pixels: Array(UnsafeBufferPointer(start: previous, count: width * height * 4)))
        }
        return furthest[i]
    }

    private func flatBeyond(edge: Int, base: Int, reach: Int) -> Bool {
        guard let frame = extremeFrame(edge < 2 ? (edge == 0 ? 2 : 3) : (edge == 2 ? 0 : 1)) else {
            return false
        }
        switch edge {
        case 0: return ScrollComposer.isFlat(frame.pixels, width: width, height: height, x0: 0, y0: -reach - frame.y, x1: width, y1: -base - frame.y)
        case 1: return ScrollComposer.isFlat(frame.pixels, width: width, height: height, x0: 0, y0: base - frame.y, x1: width, y1: reach - frame.y)
        case 2: return ScrollComposer.isFlat(frame.pixels, width: width, height: height, x0: -reach - frame.x, y0: 0, x1: -base - frame.x, y1: height)
        default: return ScrollComposer.isFlat(frame.pixels, width: width, height: height, x0: base - frame.x, y0: 0, x1: reach - frame.x, y1: height)
        }
    }

    private func croppedImage(_ pixels: Data, over bounds: ScrollCanvas.Bounds, to kept: ScrollCanvas.Bounds, colorSpace: CGColorSpace) -> CGImage? {
        let area = kept.intersection(bounds)
        guard !area.isEmpty else {
            return nil
        }
        if area == bounds {
            return ScrollCanvas.makeImage(pixels, width: area.width, height: area.height, byteOrder: byteOrder, colorSpace: colorSpace)
        }
        var data = Data(count: area.width * area.height * 4)
        data.withUnsafeMutableBytes { out in
            pixels.withUnsafeBytes { source in
                for y in 0..<area.height {
                    let from = ((area.y0 + y - bounds.y0) * bounds.width + area.x0 - bounds.x0) * 4
                    memcpy(out.baseAddress! + y * area.width * 4, source.baseAddress! + from, area.width * 4)
                }
            }
        }
        return ScrollCanvas.makeImage(data, width: area.width, height: area.height, byteOrder: byteOrder, colorSpace: colorSpace)
    }
}

private extension Float {
    var orInfinite: Float { isNaN ? .infinity : self }
}
