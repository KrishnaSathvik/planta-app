import SwiftUI

/// The year as one flat band: blue while it can freeze, green while it can't, and a mark for today.
struct YearLine: View {
    let a: Double?, b: Double?, today: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, x = max(0, a ?? 0) * w, y = min(1, b ?? 1) * w
            ZStack(alignment: .leading) {
                HStack(spacing: 2) {
                    if x > 2 { Rectangle().fill(Ink.blue).frame(width: x - 2) }
                    Rectangle().fill(Ink.green)
                    if y < w - 2 { Rectangle().fill(Ink.blue).frame(width: w - y) }
                }.frame(height: h * 0.55).clipShape(.rect(cornerRadius: 5))
                Capsule().fill(Ink.main).frame(width: 5, height: h).overlay { Capsule().stroke(Ink.page, lineWidth: 2).padding(-1) }.offset(x: min(w - 5, max(0, today * w - 2.5)))
            }.frame(maxHeight: .infinity)
        }.accessibilityHidden(true)
    }
}
