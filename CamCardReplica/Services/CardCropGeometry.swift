import Foundation
import CoreGraphics

enum CardCropGeometry {
    nonisolated static let fullImage = CardQuadrilateral(
        topLeft: CGPoint(x: 0, y: 1), topRight: CGPoint(x: 1, y: 1),
        bottomRight: CGPoint(x: 1, y: 0), bottomLeft: CGPoint(x: 0, y: 0)
    )

    nonisolated static func isValid(_ quad: CardQuadrilateral) -> Bool {
        let points = [quad.topLeft, quad.topRight, quad.bottomRight, quad.bottomLeft]
        guard points.allSatisfy({ $0.x.isFinite && $0.y.isFinite && (0...1).contains($0.x) && (0...1).contains($0.y) }) else { return false }
        var area: CGFloat = 0
        for index in 0..<4 {
            let a = points[index], b = points[(index + 1) % 4], c = points[(index + 2) % 4]
            guard hypot(a.x - b.x, a.y - b.y) >= 0.04,
                  (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x) < -0.0001 else { return false }
            area += a.x * b.y - b.x * a.y
        }
        return abs(area) / 2 >= 0.02
    }

    nonisolated static func fittedRect(imageSize: CGSize, canvasSize: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0, canvasSize.width > 0, canvasSize.height > 0 else { return .zero }
        let scale = min(canvasSize.width / imageSize.width, canvasSize.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(x: (canvasSize.width - size.width) / 2, y: (canvasSize.height - size.height) / 2, width: size.width, height: size.height)
    }

    nonisolated static func viewPoint(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + (1 - point.y) * rect.height)
    }

    nonisolated static func imagePoint(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        guard rect.width > 0, rect.height > 0 else { return .zero }
        return CGPoint(x: min(1, max(0, (point.x - rect.minX) / rect.width)), y: min(1, max(0, 1 - (point.y - rect.minY) / rect.height)))
    }

    nonisolated static func replacing(_ index: Int, with point: CGPoint, in quad: CardQuadrilateral) -> CardQuadrilateral {
        var points = [quad.topLeft, quad.topRight, quad.bottomRight, quad.bottomLeft]
        guard points.indices.contains(index) else { return quad }
        points[index] = point
        return CardQuadrilateral(topLeft: points[0], topRight: points[1], bottomRight: points[2], bottomLeft: points[3])
    }
}
