// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecArt
import ParsecEngine
import ParsecInsights
import SwiftUI

/// Drawing layers, back to front (MAP-023). `heatmap` is {M10}.
nonisolated enum MapLayer: Int, CaseIterable, Comparable, Sendable, Hashable {
    case background, heatmap, searchDimming, fullTankRing, rangeRing, wormholeLinks, route, trackedBearing, systems,
         wormholeGlyphs, markers, labels

    static func < (a: MapLayer, b: MapLayer) -> Bool { a.rawValue < b.rawValue }

    /// Every layer drawn in M8 (heatmap arrives in M10).
    static let m8: Set<MapLayer> = Set(allCases).subtracting([.heatmap])
    /// MAP-023 / MAP-096: every layer, including the heatmap.
    static let m10: Set<MapLayer> = Set(allCases)
}

/// Per-render options.
struct MapRenderOptions {
    var style = MapStyle.standard
    /// Systems dimmed to 40% by active search filters (MAP-073).
    var dimmed: Set<Int> = []
    /// The mini chart draws a bearing triangle instead of the bearing line (MAP-041).
    var miniChart = false
    /// MAP-096: the heatmap to tint (nil: none).
    var heatmap: HeatmapResult?
    /// MAP-095: procedural art (nil: the plain M8 drawing).
    var art: MapArt?
    /// UI-BRG-010: the Short-Range Chart's extra marks (nil on the other charts).
    var bridge: BridgeChartMarks?

    static let dimmedOpacity = 0.4
}

/// UI-BRG-010: what the Bridge's Short-Range Chart adds: the word under the target's reticle, the tracked system's
/// name and distance beside its edge arrow, and a brass diamond on the best destinations for the hold.
struct BridgeChartMarks: Equatable {
    var targetLabel: String
    var trackedLabel: String?
    var bestDestinations: Set<Int> = []
}

/// The only drawing code of the map, shared by all three scopes (MAP-023).
enum GalaxyMapRenderer {
    /// A11Y-018: the stroke multiplier of the render in progress (set from `MapStyle.strokeScale` by `draw`).
    private static var strokeScale = 1.0

    /// Draws the enabled layers in `MapLayer.allCases` order.
    static func draw(in context: inout GraphicsContext, snapshot s: MapSnapshot, projected pm: ProjectedMap,
                     layers: Set<MapLayer>, options: MapRenderOptions = MapRenderOptions()) {
        strokeScale = options.style.strokeScale
        for layer in MapLayer.allCases where layers.contains(layer) {
            draw(layer, in: &context, snapshot: s, projected: pm, layers: layers, options: options)
        }
    }

    private static func draw(_ layer: MapLayer, in ctx: inout GraphicsContext, snapshot s: MapSnapshot, projected pm: ProjectedMap,
                             layers: Set<MapLayer>, options: MapRenderOptions) {
        let size = CGSize(width: pm.key.width, height: pm.key.height)
        switch layer {
        case .background:
            ctx.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: [MapStyle.spaceTop, MapStyle.spaceBottom]),
                                           startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
            if let art = options.art, !art.reduceTransparency, let sky = FlightPlate.sky.image() {
                var back = ctx
                back.opacity = 0.66
                back.draw(Image(sky, scale: 1, label: Text(verbatim: "")), in: CGRect(origin: .zero, size: size))
            }
        case .heatmap:
            if let heat = options.heatmap { drawHeatmap(&ctx, s, pm, heat) }
        case .searchDimming:
            break // applied while drawing the systems.
        case .fullTankRing:
            if let r = MapRange.fullTankRadius(s) {
                ring(&ctx, s, pm, radius: r, dashed: true, label: options.style.differentiateWithoutColor
                    ? String(localized: "Full tank \(s.fuelCapacity)") : nil)
            }
        case .rangeRing:
            let r = MapRange.ringRadius(s)
            if r > 0 {
                ring(&ctx, s, pm, radius: r, dashed: false, label: options.style.differentiateWithoutColor
                    ? String(localized: "Range \(s.fuel)") : nil)
            }
        case .wormholeLinks:
            drawLinks(&ctx, s, pm)
        case .route:
            drawRoute(&ctx, s, pm)
        case .trackedBearing:
            drawBearing(&ctx, s, pm, mini: options.miniChart, label: options.bridge?.trackedLabel)
        case .systems:
            let dim = layers.contains(.searchDimming) ? options.dimmed : []
            for i in pm.visible {
                drawGlyph(&ctx, s, pm, i, dimmed: dim.contains(i), dwc: options.style.differentiateWithoutColor, art: options.art)
            }
        case .wormholeGlyphs:
            if options.art?.vorticesInOverlay == true { break }
            for w in s.wormholes where pm.visible.contains(w) {
                drawVortex(&ctx, center: MapGeometry.wormholeGlyphCenter(w, snapshot: s, projection: pm.projection, metrics: pm.metrics),
                           radius: pm.metrics.wormholeRadius)
            }
        case .markers:
            drawMarkers(&ctx, s, pm, dwc: options.style.differentiateWithoutColor, bridge: options.bridge)
        case .labels:
            for label in pm.labels { drawLabel(&ctx, label) }
        }
    }

    // MARK: Heatmap (MAP-096)

    private static func drawHeatmap(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap, _ heat: HeatmapResult) {
        let strengths = HeatmapTint.strengths(heat)
        for i in pm.visible where strengths.indices.contains(i) {
            guard let t = strengths[i] else { continue }
            let c = pm.centers[i]
            let r = pm.metrics.radius(s.systems[i].size) * 3.2
            let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
            let color = HeatmapTint.color(t)
            ctx.fill(Path(ellipseIn: rect), with: .radialGradient(Gradient(colors: [color.opacity(0.55), color.opacity(0)]),
                                                                center: c, startRadius: 0, endRadius: r))
            if heat.values[i].note == .estimate {
                ctx.stroke(Path(ellipseIn: rect.insetBy(dx: r * 0.45, dy: r * 0.45)), with: .color(color.opacity(0.8)),
                           style: StrokeStyle(lineWidth: 1 * strokeScale, dash: [2, 2]))
            }
        }
    }

    // MARK: Rings

    private static func ring(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap, radius: Double, dashed: Bool,
                             label: String?) {
        let c = pm.centers[s.currentSystem]
        let r = radius * pm.projection.scale
        let path = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
        if dashed {
            ctx.stroke(path, with: .color(MapStyle.range.opacity(0.7)), style: StrokeStyle(lineWidth: 1 * strokeScale, dash: [5, 4]))
        } else {
            ctx.fill(path, with: .color(MapStyle.range.opacity(0.10)))
            ctx.stroke(path, with: .color(MapStyle.range.opacity(0.85)), lineWidth: 1.5 * strokeScale)
        }
        if let label {
            ctx.draw(Text(verbatim: label).font(.caption2).foregroundStyle(MapStyle.range), at: CGPoint(x: c.x, y: c.y - r - 2),
                     anchor: .bottom)
        }
    }

    // MARK: Wormholes

    private static func drawLinks(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap) {
        for link in MapGeometry.wormholeLinks(s) {
            let a = MapGeometry.linkArc(link, snapshot: s, projection: pm.projection, metrics: pm.metrics)
            let targeted = s.targetWormhole == link.origin && s.warpSystem == link.destination
            var path = Path()
            path.move(to: a.start)
            path.addQuadCurve(to: a.end, control: a.control)
            let style = targeted ? StrokeStyle(lineWidth: 2 * strokeScale) : StrokeStyle(lineWidth: 1 * strokeScale, dash: [4, 4])
            var g = ctx
            g.opacity = targeted ? 1 : 0.6
            g.stroke(path, with: .linearGradient(Gradient(colors: [MapStyle.wormholeA, MapStyle.wormholeB]),
                                                  startPoint: a.start, endPoint: a.end), style: style)
            arrowhead(&ctx, from: a.control, to: a.end, inset: pm.metrics.radius(s.systems[link.destination].size) + 2,
                      color: MapStyle.wormholeB.opacity(targeted ? 1 : 0.7))
        }
    }

    private static func arrowhead(_ ctx: inout GraphicsContext, from a: CGPoint, to b: CGPoint, inset: Double, color: Color) {
        let dx = b.x - a.x, dy = b.y - a.y
        let d = (dx * dx + dy * dy).squareRoot()
        guard d > 1e-6 else { return }
        let ux = dx / d, uy = dy / d
        let tip = CGPoint(x: b.x - ux * inset, y: b.y - uy * inset)
        var p = Path()
        p.move(to: tip)
        p.addLine(to: CGPoint(x: tip.x - ux * 7 - uy * 3.5, y: tip.y - uy * 7 + ux * 3.5))
        p.addLine(to: CGPoint(x: tip.x - ux * 7 + uy * 3.5, y: tip.y - uy * 7 - ux * 3.5))
        p.closeSubpath()
        ctx.fill(p, with: .color(color))
    }

    /// MAP-037 / ART-030: the three-arm vortex; at `phase` 0 it is the static M8 geometry, and it turns once per 6 s.
    static func drawVortex(_ ctx: inout GraphicsContext, center c: CGPoint, radius r: Double, phase: Double = 0) {
        let halo = CGRect(x: c.x - 2 * r, y: c.y - 2 * r, width: 4 * r, height: 4 * r)
        ctx.fill(Path(ellipseIn: halo), with: .radialGradient(Gradient(colors: [.white, MapStyle.wormholeB.opacity(0.32), .clear]),
                                                             center: c, startRadius: 0, endRadius: 2 * r))
        for p in WormholeVortex.arms(center: c, radius: r, phase: phase) {
            ctx.stroke(p, with: .linearGradient(Gradient(colors: [MapStyle.wormholeA, MapStyle.wormholeB]),
                                                 startPoint: CGPoint(x: c.x - r, y: c.y), endPoint: CGPoint(x: c.x + r, y: c.y)),
                       lineWidth: 1.3 * strokeScale)
        }
    }

    // MARK: Route and bearing

    private static func drawRoute(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap) {
        let segments = MapGeometry.routeSegments(s, projection: pm.projection, metrics: pm.metrics)
        for seg in segments {
            var p = Path()
            p.move(to: seg.start)
            if let c = seg.control { p.addQuadCurve(to: seg.end, control: c) } else { p.addLine(to: seg.end) }
            ctx.stroke(p, with: .color(MapStyle.route.opacity(seg.isNext ? 0.19 : 0.07)), lineWidth: 6 * strokeScale)
            ctx.stroke(p, with: .color(MapStyle.route.opacity(seg.isNext ? 1 : 0.75)),
                       style: StrokeStyle(lineWidth: (seg.isNext ? 4 : 2.5) * strokeScale, lineCap: .round))
        }
    }

    private static func drawBearing(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap, mini: Bool, label: String? = nil) {
        guard let (a, b) = MapGeometry.trackedBearing(s, projection: pm.projection) else { return }
        if mini {
            guard let tri = MapGeometry.bearingTriangle(from: a, toward: b) else { return }
            var p = Path()
            p.addLines(tri)
            p.closeSubpath()
            ctx.fill(p, with: .color(MapStyle.tracked))
            if let label, let tip = tri.first {
                // The name and distance sit beside the arrow, pulled inside the chart's edges.
                let text = ctx.resolve(Text(verbatim: label).font(MapStyle.font(10, .semibold)).foregroundStyle(MapStyle.label))
                let size = text.measure(in: CGSize(width: 400, height: 40))
                let x = min(max(tip.x, size.width / 2 + 6), pm.key.width - size.width / 2 - 6)
                let y = min(max(tip.y + (tip.y < pm.key.height / 2 ? 16 : -16), size.height / 2 + 4), pm.key.height - size.height / 2 - 4)
                ctx.draw(text, at: CGPoint(x: x, y: y))
            }
        } else {
            var p = Path()
            p.move(to: a)
            p.addLine(to: b)
            ctx.stroke(p, with: .color(MapStyle.tracked.opacity(0.8)), style: StrokeStyle(lineWidth: 1.2 * strokeScale, dash: [1.5, 4]))
        }
    }

    // MARK: Glyphs

    private static func drawGlyph(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap, _ i: Int, dimmed: Bool, dwc: Bool,
                                  art: MapArt?) {
        let sys = s.systems[i]
        let st = MapGlyphStyle.style(for: sys, in: s, differentiateWithoutColor: dwc, zoom: pm.metrics.zoom)
        let c = pm.centers[i], r = st.radius
        let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        var g = ctx
        g.opacity = st.opacity * (dimmed ? MapRenderOptions.dimmedOpacity : 1)
        if let art, MapArtRenderer.drawsPlanets(zoom: pm.metrics.zoom) {
            MapArtRenderer.drawPlanet(&g, system: sys, center: c, radius: r, filled: st.filled, art: art)
        } else if st.filled {
            g.fill(Path(ellipseIn: rect), with: .color(MapStyle.visited))
        } else {
            g.fill(Path(ellipseIn: rect), with: .color(MapStyle.glyphCenter))
            g.stroke(Path(ellipseIn: rect.insetBy(dx: 0.6, dy: 0.6)), with: .color(MapStyle.unvisited), lineWidth: 1.4 * strokeScale)
        }
        if st.halo {
            g.stroke(Path(ellipseIn: rect.insetBy(dx: -2, dy: -2)), with: .color(.white.opacity(0.7)),
                     style: StrokeStyle(lineWidth: 0.8 * strokeScale, dash: [1, 2]))
        }
    }

    private static func drawMarkers(_ ctx: inout GraphicsContext, _ s: MapSnapshot, _ pm: ProjectedMap, dwc: Bool, bridge: BridgeChartMarks? = nil) {
        let visible = Set(pm.visible)
        for i in pm.visible {
            let st = MapGlyphStyle.style(for: s.systems[i], in: s, differentiateWithoutColor: dwc, zoom: pm.metrics.zoom)
            let c = pm.centers[i], r = st.radius
            if st.markers.contains(.current) {
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r - 4, y: c.y - r - 4, width: 2 * r + 8, height: 2 * r + 8)),
                           with: .color(MapStyle.brass), lineWidth: 1.5 * strokeScale)
            }
            if st.markers.contains(.target) {
                crosshair(&ctx, at: c, radius: r, color: bridge == nil ? MapStyle.target : MapStyle.brass)
                if let bridge {
                    // UI-BRG-010: the reticle and the word, never the colour alone.
                    ctx.draw(Text(verbatim: bridge.targetLabel).font(MapStyle.font(9, .bold)).foregroundStyle(MapStyle.brass),
                             at: CGPoint(x: c.x, y: c.y - r - 14))
                }
            }
            if let bridge, bridge.bestDestinations.contains(i) { diamond(&ctx, at: CGPoint(x: c.x + r + 6, y: c.y + r + 4)) }
            if st.markers.contains(.tracked) { pennant(&ctx, at: CGPoint(x: c.x + r * 0.7, y: c.y - r * 0.7)) }
            if st.markers.contains(.quest) { sparkle(&ctx, at: CGPoint(x: c.x - r - 3, y: c.y - r - 3)) }
        }
        if let w = s.targetWormhole, visible.contains(w) {
            crosshair(&ctx, at: MapGeometry.wormholeGlyphCenter(w, snapshot: s, projection: pm.projection, metrics: pm.metrics),
                      radius: pm.metrics.wormholeRadius)
        }
        for seg in MapGeometry.routeSegments(s, projection: pm.projection, metrics: pm.metrics) {
            hopBadge(&ctx, number: seg.hop, at: CGPoint(x: seg.end.x, y: seg.end.y + 12), emphasised: seg.isNext)
        }
    }

    /// UI-BRG-010: a brass diamond: a best destination for the hold.
    private static func diamond(_ ctx: inout GraphicsContext, at c: CGPoint) {
        var p = Path()
        p.move(to: CGPoint(x: c.x, y: c.y - 4.5))
        p.addLine(to: CGPoint(x: c.x + 3.5, y: c.y))
        p.addLine(to: CGPoint(x: c.x, y: c.y + 4.5))
        p.addLine(to: CGPoint(x: c.x - 3.5, y: c.y))
        p.closeSubpath()
        ctx.fill(p, with: .color(MapStyle.brass))
        ctx.stroke(p, with: .color(.black.opacity(0.6)), lineWidth: 0.6)
    }

    private static func crosshair(_ ctx: inout GraphicsContext, at c: CGPoint, radius r: Double, color: Color = MapStyle.target) {
        var p = Path()
        for (dx, dy) in [(1.0, 0.0), (-1, 0), (0, 1), (0, -1)] {
            p.move(to: CGPoint(x: c.x + dx * (r + 3), y: c.y + dy * (r + 3)))
            p.addLine(to: CGPoint(x: c.x + dx * (r + 8), y: c.y + dy * (r + 8)))
        }
        ctx.stroke(p, with: .color(color), lineWidth: 1.5 * strokeScale)
    }

    private static func pennant(_ ctx: inout GraphicsContext, at base: CGPoint) {
        var pole = Path()
        pole.move(to: base)
        pole.addLine(to: CGPoint(x: base.x, y: base.y - 10))
        ctx.stroke(pole, with: .color(MapStyle.tracked), lineWidth: 1.2 * strokeScale)
        var flag = Path()
        flag.move(to: CGPoint(x: base.x, y: base.y - 10))
        flag.addLine(to: CGPoint(x: base.x + 7, y: base.y - 7.5))
        flag.addLine(to: CGPoint(x: base.x, y: base.y - 5))
        flag.closeSubpath()
        ctx.fill(flag, with: .color(MapStyle.tracked))
    }

    private static func sparkle(_ ctx: inout GraphicsContext, at c: CGPoint) {
        var p = Path()
        let a = 4.0, b = 1.2
        p.move(to: CGPoint(x: c.x, y: c.y - a))
        p.addLine(to: CGPoint(x: c.x + b, y: c.y - b))
        p.addLine(to: CGPoint(x: c.x + a, y: c.y))
        p.addLine(to: CGPoint(x: c.x + b, y: c.y + b))
        p.addLine(to: CGPoint(x: c.x, y: c.y + a))
        p.addLine(to: CGPoint(x: c.x - b, y: c.y + b))
        p.addLine(to: CGPoint(x: c.x - a, y: c.y))
        p.addLine(to: CGPoint(x: c.x - b, y: c.y - b))
        p.closeSubpath()
        ctx.fill(p, with: .color(MapStyle.quest))
    }

    private static func hopBadge(_ ctx: inout GraphicsContext, number: Int, at c: CGPoint, emphasised: Bool) {
        let r = emphasised ? 7.0 : 6.0
        let rect = CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        ctx.fill(Path(ellipseIn: rect), with: .color(MapStyle.route))
        if emphasised { ctx.stroke(Path(ellipseIn: rect.insetBy(dx: -1.5, dy: -1.5)), with: .color(.white), lineWidth: 1 * strokeScale) }
        ctx.draw(Text(verbatim: "\(number)").font(MapStyle.font(8, .bold)).foregroundStyle(.black), at: c)
    }

    // MARK: Labels

    private static func drawLabel(_ ctx: inout GraphicsContext, _ label: MapLabel) {
        ctx.draw(Text(verbatim: label.name).font(MapStyle.font(10, .medium)).foregroundStyle(MapStyle.label),
                 at: label.rect.origin, anchor: .topLeading)
        if let cap = label.caption {
            let text = Text("\(SystemText.techLevel(cap.techLevel)) · \(SystemText.government(cap.politics))")
            ctx.draw(text.font(MapStyle.font(9)).foregroundStyle(MapStyle.caption),
                     at: CGPoint(x: label.rect.minX, y: label.rect.minY + MapLabelPolicy.nameHeight), anchor: .topLeading)
        }
    }

    /// The hover highlight and Show on Map pulse, drawn in the light overlay canvas (MAP-089).
    static func drawHighlight(_ ctx: inout GraphicsContext, center c: CGPoint, radius r: Double, pulse: Double, name: String?) {
        let rr = r + 6 + 6 * pulse
        ctx.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: 2 * rr, height: 2 * rr)),
                   with: .color(MapStyle.highlight.opacity(0.9 - 0.4 * pulse)), lineWidth: 2 * strokeScale)
        if let name {
            ctx.draw(Text(verbatim: name).font(MapStyle.font(10, .semibold)).foregroundStyle(MapStyle.label),
                     at: CGPoint(x: c.x + r + 4, y: c.y - MapLabelPolicy.nameHeight / 2), anchor: .topLeading)
        }
    }
}
