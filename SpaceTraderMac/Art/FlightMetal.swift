// SPDX-License-Identifier: GPL-2.0-or-later
import MetalKit
import ParsecArt
import SwiftUI

struct FlightHull: View {
    let input: ShipArtInput
    var yaw: Double = 0.56
    var pitch: Double = 0.31
    var zoom: Double = 1
    var thrust: Double = 0.75
    var debris: Double = 0
    var comparisonWidth: Float = 0
    var inSheet = false

    var body: some View {
        Group {
            if let device = HullRenderer.shared, let assembly = device.assembly(for: input) {
                Group {
                    if inSheet {
                        SheetHull(renderer: device, assembly: assembly, parameters: parameters)
                    } else {
                        HullLayer(renderer: device, assembly: assembly, pose: self)
                    }
                }
                .opacity(input.cloaked ? 0.26 : 1)
            } else {
                ShipArt(input, scaleMode: .fit)
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    var parameters: [SIMD4<Float>] {
        let stats = input.stats
        let paint = Float((input.liverySeed ?? 0) % 191) / 191
        let side: Float = input.facing == .left ? -1 : 1
        let dimmed = input.disabled || input.derelict
        let shield = dimmed || input.cloaked ? 0 : Float(input.shield?.fraction ?? 0)
        let metres = FleetScale.metresPerUnit(stats.sizeClass)
        let finish = input.livery
        return [
            SIMD4(Float(yaw), Float(pitch), Float(zoom), side),
            SIMD4(Float(input.role.rawValue), paint, Float(input.hullFraction), dimmed ? 0 : Float(thrust)),
            SIMD4(Float(debris), Float(input.kind.rawValue), Float(input.phase), metres),
            SIMD4(shield, Float(input.shield?.kind.rawValue ?? 0), comparisonWidth / metres, Float(finish.marking)),
            SIMD4(Float(finish.base.r), Float(finish.base.g), Float(finish.base.b), Float(finish.wear)),
            SIMD4(Float(finish.accent.r), Float(finish.accent.g), Float(finish.accent.b), Float(finish.pattern.rawValue))
        ]
    }
}

private struct SheetHull: View {
    let renderer: HullRenderer
    let assembly: FleetAssembly
    let parameters: [SIMD4<Float>]
    @State private var target: FleetTarget?
    @State private var image: CGImage?

    var body: some View {
        Color.clear.overlay {
            if let image {
                Image(image, scale: 2, label: Text(verbatim: ""))
                    .resizable().scaledToFit()
            }
        }
        .onChange(of: parameters, initial: true) {
            if target == nil { target = FleetTarget(renderer: renderer, width: 1840, height: 1060) }
            guard let target, let command = renderer.queue.makeCommandBuffer(),
                  let encoder = command.makeRenderCommandEncoder(descriptor: target.pass) else { return }
            renderer.encode(assembly, parameters: parameters, size: CGSize(width: target.output.width, height: target.output.height),
                            encoder: encoder)
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            image = target.image()
        }
    }
}

private struct HullLayer: NSViewRepresentable {
    let renderer: HullRenderer
    let assembly: FleetAssembly
    let pose: FlightHull

    func makeNSView(context: Context) -> HullSurface {
        let view = HullSurface(frame: .zero, device: renderer.device)
        view.setAccessibilityElement(false)
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        view.clearColor = MTLClearColorMake(0, 0, 0, 0)
        view.layer?.isOpaque = false
        view.colorPixelFormat = .bgra8Unorm_srgb
        view.depthStencilPixelFormat = .depth32Float
        view.sampleCount = renderer.samples
        return view
    }

    func updateNSView(_ view: HullSurface, context: Context) {
        view.assembly = assembly
        view.params = pose.parameters
        view.needsDisplay = true
    }
}

private final class HullSurface: MTKView {
    var assembly: FleetAssembly?
    var params: [SIMD4<Float>] = []
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    // A paused surface can receive its first update before the sheet has a drawable. Invalidate on
    // attachment, layout and exposure so a stationary ship appears without waiting for a drag.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        let name = NSWindow.didChangeOcclusionStateNotification
        NotificationCenter.default.removeObserver(self, name: name, object: nil)
        if let window {
            NotificationCenter.default.addObserver(self, selector: #selector(exposed), name: name, object: window)
            needsDisplay = true
        }
    }

    @objc private func exposed() { needsDisplay = true }

    override func layout() {
        super.layout()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let renderer = HullRenderer.shared, let assembly, !params.isEmpty,
              drawableSize.width > 0, drawableSize.height > 0,
              let pass = currentRenderPassDescriptor, let drawable = currentDrawable,
              let command = renderer.queue.makeCommandBuffer(), let encoder = command.makeRenderCommandEncoder(descriptor: pass)
        else { return }
        renderer.encode(assembly, parameters: params, size: drawableSize, encoder: encoder)
        encoder.endEncoding()
        command.present(drawable)
        command.commit()
    }
}

final class HullRenderer {
    static let shared = HullRenderer()
    let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let shadowPipeline: MTLRenderPipelineState
    let depth: MTLDepthStencilState
    let samples: Int
    let environment: MTLTexture
    private var meshes: [String: FleetMesh] = [:]
    private struct Configuration: Hashable {
        let kind: ShipArtKind
        let stats: ShipArtStats
        let seed: UInt64
    }
    private var cache: [Configuration: FleetAssembly] = [:]

    private func mesh(_ name: String) -> FleetMesh? {
        if let result = meshes[name] { return result }
        let result = FleetMesh(device: device, name: name)
        meshes[name] = result
        return result
    }

    func assembly(for input: ShipArtInput) -> FleetAssembly? {
        let key = Configuration(kind: input.kind, stats: input.stats, seed: (input.liverySeed ?? 0) % 81)
        if let found = cache[key] { return found }
        let name = String(format: "Hull%02d", input.kind.rawValue)
        guard let body = mesh(name) else { return nil }
        let layout = input.kind == .custom ? FleetPlan(stats: input.stats) : FleetPlan(sockets: body.sockets, input: input)
        var parts = [FleetPart(mesh: body, socket: FleetSocket(name, 0, 0, 0, layout.body))]
        for mount in layout.parts(input) {
            guard let part = mesh(mount.name) else { return nil }
            parts.append(FleetPart(mesh: part, socket: mount))
        }
        guard let shadow = solarDepth(parts) else { return nil }
        let built = FleetAssembly(parts: parts, shadow: shadow)
        if cache.count >= 14, let first = cache.keys.first { cache[first] = nil }
        cache[key] = built
        return built
    }

    func encode(_ ship: FleetAssembly, parameters: [SIMD4<Float>], size: CGSize, encoder: MTLRenderCommandEncoder) {
        var data = parameters
        let aspect = Float(size.width / size.height)
        data.append(ship.frame(yaw: data[0].x, pitch: data[0].y, aspect: aspect, reference: data[3].z))
        data.append(SIMD4(ship.center, 0))
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        encoder.setFragmentTexture(environment, index: 0)
        encoder.setFragmentTexture(ship.shadow, index: 1)
        data.withUnsafeBytes { bytes in
            if let base = bytes.baseAddress {
                encoder.setVertexBytes(base, length: bytes.count, index: 1)
                encoder.setFragmentBytes(base, length: bytes.count, index: 1)
            }
        }
        let small = size.height * CGFloat(data[0].z) < 180
        draw(ship.parts, encoder: encoder, small: small, fragments: data[2].x > 0)
    }

    // Sun and ship are fixed relative to each other as the camera orbits. Build this once per
    // configuration, including any attached equipment. The queue orders it before the color pass.
    private func solarDepth(_ parts: [FleetPart]) -> MTLTexture? {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: 1024, height: 1024, mipmapped: false)
        desc.storageMode = .private
        desc.usage = [.renderTarget, .shaderRead]
        guard let texture = device.makeTexture(descriptor: desc), let command = queue.makeCommandBuffer() else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.depthAttachment.texture = texture
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .store
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return nil }
        encoder.setRenderPipelineState(shadowPipeline)
        encoder.setDepthStencilState(depth)
        encoder.setDepthBias(0.00008, slopeScale: 1.2, clamp: 0.0015)
        draw(parts, encoder: encoder, small: false, fragments: false)
        encoder.endEncoding()
        command.commit()
        return texture
    }

    private func draw(_ parts: [FleetPart], encoder: MTLRenderCommandEncoder, small: Bool, fragments: Bool) {
        for part in parts {
            let mount = part.socket
            var transform = (SIMD4(mount.origin, 0), SIMD4(mount.scale, 0))
            encoder.setVertexBytes(&transform, length: 32, index: 2)
            let mesh = part.mesh
            encoder.setVertexBuffer(mesh.buffer, offset: 40, index: 0)
            let count = small ? mesh.coarseCount : mesh.count
            encoder.setVertexBuffer(mesh.buffer, offset: mesh.indexOffset, index: 3)
            if fragments {
                encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: count)
            } else {
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: count, indexType: .uint32,
                                              indexBuffer: mesh.buffer, indexBufferOffset: mesh.indexOffset)
            }
        }
    }

    private init?() {
        let desc = MTLDepthStencilDescriptor()
        desc.depthCompareFunction = .less
        desc.isDepthWriteEnabled = true
        guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue(),
              let depth = gpu.makeDepthStencilState(descriptor: desc) else { return nil }
        self.device = gpu
        self.queue = queue
        self.depth = depth
        samples = gpu.supportsTextureSampleCount(4) ? 4 : 1
        do {
            guard let image = FlightPlate.berth.image() else { return nil }
            environment = try MTKTextureLoader(device: gpu).newTexture(cgImage: image, options: [.SRGB: true, .generateMipmaps: true])
            let library = try gpu.makeLibrary(source: Self.shader, options: nil)
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: "hull")
            d.fragmentFunction = library.makeFunction(name: "paint")
            d.colorAttachments[0].pixelFormat = .bgra8Unorm_srgb
            d.depthAttachmentPixelFormat = .depth32Float
            d.rasterSampleCount = samples
            pipeline = try gpu.makeRenderPipelineState(descriptor: d)
            let shadow = MTLRenderPipelineDescriptor()
            shadow.vertexFunction = library.makeFunction(name: "solarDepth")
            shadow.depthAttachmentPixelFormat = .depth32Float
            shadowPipeline = try gpu.makeRenderPipelineState(descriptor: shadow)
        } catch {
            NSLog("Hull renderer failed: %@", error.localizedDescription)
            return nil
        }
    }

}
