// SPDX-License-Identifier: GPL-2.0-or-later
import SwiftUI

/// ART-014: how the silhouette is sized in its frame.
public enum ShipScaleMode: Sendable, Hashable {
    /// The silhouette fills the frame (ship grid, inspector, designer).
    case fit
    /// `0.5 + 0.1 × sizeClass` of the reference box fitted to the frame, around the frame centre (encounter panes, transit).
    case relative
}

/// Cached geometry and scorch order of one ship.
struct ShipArtModel: Sendable {
    var geometry: ShipGeometry
    var scorch: ShipScorch

    /// Everything the geometry depends on: the statistics and equipment, the special designs' kind, and the livery.
    private struct Key: Hashable {
        var kind: ShipArtKind
        var design: ShipArtKind
        var stats: ShipArtStats
        var livery: ShipLivery
        var derelict: Bool
    }

    @MainActor
    static func make(_ input: ShipArtInput) -> ShipArtModel {
        let key = Key(kind: ShipForge.isSpecial(input.kind) ? input.kind : .custom, design: ShipForge.designClass(input), stats: input.stats,
                      livery: input.livery, derelict: input.derelict)
        return ShipForgeCache.shared.value(key) {
            let g = input.geometry
            return ShipArtModel(geometry: g, scorch: ShipScorch.make(g, seed: ArtSeed.kind(key.kind)))
        }
    }
}

/// ART-SHIP-011: a small cache of built ships (512 entries, least recently used first out).
@MainActor
final class ShipForgeCache {
    static let shared = ShipForgeCache()
    static let capacity = 512
    private var entries: [AnyHashable: (value: Any, used: Int)] = [:]
    private var clock = 0

    func value<K: Hashable, V>(_ key: K, make: () -> V) -> V {
        clock += 1
        let k = AnyHashable(key)
        if let hit = entries[k], let v = hit.value as? V {
            entries[k] = (v, clock)
            return v
        }
        let v = make()
        if entries.count >= Self.capacity, let oldest = entries.min(by: { $0.value.used < $1.value.used }) { entries[oldest.key] = nil }
        entries[k] = (v, clock)
        return v
    }
}

/// ART-014/015: unit space → view space.
public enum ShipArtLayout {
    /// Room left around the silhouette for the shield bubble (12% larger than the bounding box, plus the rim).
    public static let bubbleRoom = 1.16
    /// ART-014: the envelope of every generated hull in unit space; `.relative` sizes ships against it.
    public static let referenceBox = CGSize(width: 0.90, height: 0.56)

    public static func scale(bounds: CGRect, size: CGSize, mode: ShipScaleMode, sizeClass: Int) -> Double {
        switch mode {
        case .fit:
            guard bounds.width > 0, bounds.height > 0 else { return 1 }
            return min(size.width / (bounds.width * bubbleRoom), size.height / (bounds.height * bubbleRoom))
        case .relative:
            // ART-014: k(sizeClass) of the reference box fitted on both axes, never larger than the ship's own fit.
            let k = 0.5 + 0.1 * Double(min(5, max(0, sizeClass)))
            let reference = min(size.width / (referenceBox.width * bubbleRoom), size.height / (referenceBox.height * bubbleRoom))
            return min(k * reference, scale(bounds: bounds, size: size, mode: .fit, sizeClass: sizeClass))
        }
    }

    /// The transform drawing unit-space geometry into a frame of `size`, mirrored for `.left`.
    public static func transform(bounds: CGRect, size: CGSize, mode: ShipScaleMode, sizeClass: Int, facing: ShipFacing) -> CGAffineTransform {
        let s = scale(bounds: bounds, size: size, mode: mode, sizeClass: sizeClass)
        let fx: Double = facing == .left ? -1 : 1
        let cx = bounds.midX, cy = bounds.midY
        // x' = fx·s·(x − cx) + W/2, y' = s·(y − cy) + H/2
        return CGAffineTransform(a: fx * s, b: 0, c: 0, d: s, tx: size.width / 2 - fx * s * cx, ty: size.height / 2 - s * cy)
    }

    /// The silhouette's bounding box in view space (effects aim at it).
    @MainActor
    public static func frame(_ input: ShipArtInput, mode: ShipScaleMode, in size: CGSize) -> CGRect {
        let b = ShipArtModel.make(input).geometry.bounds
        return b.applying(transform(bounds: b, size: size, mode: mode, sizeClass: input.sizeClass, facing: input.facing))
    }
}

/// ART-008…019: a ship portrait with engine glow, shield bubble, scorch, disabled and cloaked overlays.
public struct ShipArt: View {
    public var input: ShipArtInput
    public var scaleMode: ShipScaleMode
    @Environment(\.colorScheme) private var scheme
    @Environment(\.displayScale) private var pixelScale

    public init(_ input: ShipArtInput, scaleMode: ShipScaleMode = .fit) {
        self.input = input
        self.scaleMode = scaleMode
    }

    private var stillPose: ShipArtInput {
        var pose = input
        // A depleted shield draws no bubble. Share the exact same still as an unshielded hull
        // instead of rasterizing identical geometry twice with separate cache keys.
        if let shield = pose.shield, shield.fraction <= 0 { pose.shield = nil }
        if input.derelict || input.accessibility.reduceMotion { pose.phase = 0 }
        return pose
    }

    public var body: some View {
        let model = ShipArtModel.make(input)
        let input = stillPose, mode = scaleMode, ink = ArtInk(scheme: scheme, contrast: input.accessibility.increaseContrast)
        let drawing = Canvas { ctx, size in
            ShipRenderer.draw(&ctx, size: size, model: model, input: input, mode: mode, ink: ink)
        }
        GeometryReader { geo in
            if input.phase == 0, let still = ShipStills.image(input, mode: mode, scheme: scheme, size: geo.size, scale: pixelScale,
                                                               drawing: drawing) {
                Image(decorative: still, scale: pixelScale).resizable()
            } else {
                drawing
            }
        }
        .accessibilityHidden(true)
    }
}

/// Reuse rasterised stills in the software fallback and in repeated exports. Animated frames bypass this cache.
@MainActor
private enum ShipStills {
    private struct Key: Hashable {
        var input: ShipArtInput
        var mode: ShipScaleMode
        var dark: Bool
        var size: CGSize
        var scale: CGFloat
    }

    private static var entries: [Key: CGImage] = [:]
    private static var order: [Key] = []
    private static var bytes = 0

    static func image(_ input: ShipArtInput, mode: ShipScaleMode, scheme: ColorScheme, size: CGSize,
                      scale: CGFloat, drawing: some View) -> CGImage? {
        guard size.width > 0, size.height > 0, size.width * scale <= 1536, size.height * scale <= 1536 else { return nil }
        let key = Key(input: input, mode: mode, dark: scheme == .dark, size: size, scale: scale)
        if let hit = entries[key] { return hit }
        let renderer = ImageRenderer(content: drawing.frame(width: size.width, height: size.height)
            .environment(\.colorScheme, scheme).environment(\.displayScale, scale))
        renderer.scale = scale
        guard let image = renderer.cgImage else { return nil }
        let cost = image.height * image.bytesPerRow
        while bytes + cost > 24 * 1024 * 1024 || order.count >= 128 {
            guard let oldest = order.first, let evicted = entries.removeValue(forKey: oldest) else { break }
            order.removeFirst()
            bytes -= evicted.height * evicted.bytesPerRow
        }
        entries[key] = image
        order.append(key)
        bytes += cost
        return image
    }
}

/// ART-013: the solid alpha mask of a silhouette (no overlays).
public struct ShipSilhouette: View {
    public var input: ShipArtInput
    public var scaleMode: ShipScaleMode

    public init(_ input: ShipArtInput, scaleMode: ShipScaleMode = .fit) {
        self.input = input
        self.scaleMode = scaleMode
    }

    public var body: some View {
        let model = ShipArtModel.make(input)
        let input = input, mode = scaleMode
        Canvas { ctx, size in
            let t = ShipArtLayout.transform(bounds: model.geometry.bounds, size: size, mode: mode, sizeClass: input.sizeClass,
                                            facing: input.facing)
            for part in model.geometry.parts where part.solid { ctx.fill(part.path.applying(t), with: .color(.black)) }
        }
        .accessibilityHidden(true)
    }
}
