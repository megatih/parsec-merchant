// SPDX-License-Identifier: GPL-2.0-or-later
import CoreGraphics
import Metal

/// Sheets are composited separately by AppKit. Give SwiftUI a resolved image for that surface so the
/// first frame is part of the sheet transaction, including during presentation or a window snapshot.
struct FleetTarget {
    let pass: MTLRenderPassDescriptor
    let output: MTLTexture

    init?(renderer: HullRenderer, width: Int, height: Int) {
        func texture(_ format: MTLPixelFormat, samples: Int = 1, cpu: Bool = false) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = cpu ? .shared : .private
            if samples > 1 {
                d.textureType = .type2DMultisample
                d.sampleCount = samples
            }
            return renderer.device.makeTexture(descriptor: d)
        }
        let pass = MTLRenderPassDescriptor()
        guard let output = texture(.bgra8Unorm_srgb, cpu: true), let color = pass.colorAttachments[0],
              let depth = texture(.depth32Float, samples: renderer.samples) else { return nil }
        color.texture = output
        color.loadAction = .clear
        color.storeAction = .store
        color.clearColor = MTLClearColorMake(0, 0, 0, 0)
        if renderer.samples > 1 {
            guard let surface = texture(output.pixelFormat, samples: renderer.samples) else { return nil }
            color.texture = surface
            color.resolveTexture = output
            color.storeAction = .multisampleResolve
        }
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        self.pass = pass
        self.output = output
    }

    func image() -> CGImage? {
        let w = output.width
        let h = output.height
        var data = Data(count: w * h * 4)
        data.withUnsafeMutableBytes { bytes in
            if let ptr = bytes.baseAddress {
                output.getBytes(ptr, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            }
        }
        guard let provider = CGDataProvider(data: data as CFData), let rgb = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: rgb,
                       bitmapInfo: CGBitmapInfo(rawValue: format), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}
