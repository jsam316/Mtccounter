import SwiftUI

// Shared by the iPhone and Watch apps: the box a signature is drawn in, and
// the shape that draws a stored signature. Both work in the signature's own
// grid (0…1000 each way on a box three times as wide as it is tall), so a
// signature looks the same on either device and in the PDF.

// MARK: - Signature pad

/// A white box to sign in. Strokes are reported in the signature's own grid
/// (0…1000 each way), so they look the same at any size and in the PDF.
struct SignaturePad: View {
    let strokes: [[Int]]
    let color: Color
    let enabled: Bool
    /// Shown and read out; the iPhone app passes these in its own language.
    var prompt = "Sign here"
    var boxLabel = "Signature box"
    let onStroke: ([Int]) -> Void

    @State private var current: [Int] = []

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                Color.white
                SignatureShape(strokes: current.isEmpty ? strokes : strokes + [current])
                    .stroke(color, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                if strokes.isEmpty && current.isEmpty {
                    Text(prompt)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(.bottom, 6)
                }
            }
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard enabled, geo.size.width > 0, geo.size.height > 0 else { return }
                        let x = SignaturePad.grid(value.location.x / geo.size.width)
                        let y = SignaturePad.grid(value.location.y / geo.size.height)
                        let n = current.count
                        // Skip tiny movements so a signature stays a few hundred numbers.
                        if n >= 2 && abs(x - current[n - 2]) < 3 && abs(y - current[n - 1]) < 6 { return }
                        if n < OffertorySignature.maxStrokeNumbers { current.append(contentsOf: [x, y]) }
                    }
                    .onEnded { _ in
                        if current.count >= 2 { onStroke(current) }
                        current = []
                    }
            )
        }
        .aspectRatio(CGFloat(OffertorySignature.aspect), contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.4), lineWidth: 1))
        .opacity(enabled ? 1 : 0.55)
        .accessibilityLabel(boxLabel)
    }

    private static func grid(_ fraction: CGFloat) -> Int {
        let scaled = (fraction * CGFloat(OffertorySignature.grid)).rounded()
        return Int(min(CGFloat(OffertorySignature.grid), max(0, scaled)))
    }
}

/// The strokes of a signature as one path.
struct SignatureShape: Shape {
    let strokes: [[Int]]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let grid = CGFloat(OffertorySignature.grid)
        for stroke in strokes where stroke.count >= 2 {
            func point(_ i: Int) -> CGPoint {
                CGPoint(x: rect.minX + CGFloat(stroke[i]) / grid * rect.width,
                        y: rect.minY + CGFloat(stroke[i + 1]) / grid * rect.height)
            }
            let start = point(0)
            path.move(to: start)
            if stroke.count == 2 {
                // A tap: a very short line, which the round cap shows as a dot.
                path.addLine(to: CGPoint(x: start.x + 0.1, y: start.y))
                continue
            }
            var i = 2
            while i + 1 < stroke.count {
                path.addLine(to: point(i))
                i += 2
            }
        }
        return path
    }
}

extension OffertoryInk {
    /// The pen colour for drawing on screen.
    var color: Color { Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255) }
}
