// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecArt
import SwiftUI

struct EndingFilm: View {
    let end: GameEndArt
    let elapsed: Double
    let accessibility: ArtAccessibility
    let ship: ShipArtInput

    private var own: ShipArtInput {
        var result = ship
        result.cloaked = false
        result.shield = nil
        result.disabled = end != .retired
        result.facing = end == .retired ? .left : .right
        result.hullFraction = end == .killed ? 0.5 : 1
        result.accessibility = accessibility
        return result
    }

    var body: some View {
        let t = GameOverScene.time(phase: elapsed, reduceMotion: accessibility.reduceMotion)
        let u = t / GameOverScene.duration
        let approach = pow(1 - u, 3)
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                if end == .killed {
                    Plate(.sky)
                    FlightHull(input: own, yaw: -0.6 + 1.1 * u, pitch: 0.12 + 0.5 * u, zoom: 0.71,
                               thrust: 0, debris: 0.08 + 0.68 * sqrt(u))
                    Ignition(progress: u)
                } else {
                    GameOverScene(end: end, phase: t, ship: ship.kind, accessibility: accessibility, shipInput: ship, sceneryOnly: true)
                    if end == .retired {
                        FlightHull(input: own, yaw: -0.6 + 0.4 * u, pitch: -0.11, thrust: approach)
                            .frame(width: 0.36 * w, height: 0.37 * h)
                            .position(x: w * (0.34 + 0.58 * approach), y: h * (0.33 - 0.09 * approach))
                    } else {
                        Plate(.base, stretch: true)
                            .mask(LinearGradient(stops: [.init(color: .clear, location: 0.5), .init(color: .black, location: 0.61)],
                                                 startPoint: .top, endPoint: .bottom))
                        if end == .boughtMoonGirl {
                            let visitor = ShipArtInput(kind: .firefly, disabled: true, role: .famousCaptain, liverySeed: 0x5052_494E_4345_5353)
                            FlightHull(input: visitor, yaw: -0.38, pitch: 0.16, thrust: 0)
                                .frame(width: w * 0.19, height: h * 0.18)
                                .shadow(color: .black.opacity(0.9), radius: 2, x: 6, y: h * 0.04)
                                .position(x: w * 0.46, y: h * 0.712)
                        }
                        Ellipse().fill(.black.opacity(0.8 * (1 - approach)))
                            .frame(width: w * 0.3, height: h * 0.05)
                            .blur(radius: 3).position(x: w * 0.285, y: h * 0.82)
                        FlightHull(input: own, yaw: 0.32, pitch: 0.14, thrust: 0)
                            .frame(width: w * 0.34, height: h * 0.34)
                            .position(x: w * 0.254, y: h * (0.744 - approach * 0.46))
                    }
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel))
        .accessibilityHidden(true)
    }
}

private struct Ignition: View {
    let progress: Double

    var body: some View {
        Canvas { ctx, size in
            let c = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let r = size.height * (0.25 + sqrt(progress))
            ctx.blendMode = .plusLighter
            for i in 1...180 {
                let speed = (Double(i) * 0.618034).truncatingRemainder(dividingBy: 1)
                let a = Double(i) * 1.97
                let p = CGPoint(x: c.x + cos(a) * r * speed, y: c.y + sin(a) * r * speed * 0.7)
                var spark = Path()
                spark.move(to: p)
                spark.addLine(to: CGPoint(x: p.x + 0.05 * (p.x - c.x), y: p.y + 0.05 * (p.y - c.y)))
                ctx.stroke(spark, with: .color(.orange.opacity(0.92 - progress * 0.72)), lineWidth: 0.5 + speed)
            }
            ctx.opacity = pow(1 - progress, 5)
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .radialGradient(Gradient(colors: [.white, .orange, .red.opacity(0.35), .clear]),
                                           center: c, startRadius: 0, endRadius: r * 1.2))
        }
    }
}
