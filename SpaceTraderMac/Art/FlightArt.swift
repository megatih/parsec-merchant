// SPDX-License-Identifier: GPL-2.0-or-later
import ImageIO
import ParsecArt
import ParsecEngine
import SwiftUI

/// Only named, bundled originals are accepted. Atlases stay in their source form on disk.
enum FlightPlate: String, CaseIterable {
    case harbor = "Harbor", berth = "Berth", canopy = "Canopy", rooms = "Rooms", docks = "Docks"
    case sky = "DeepSky", base = "Moonbase", stories = "Stories", cargo = "Cargo", fittings = "Fittings"
    case rosterA = "RosterA", rosterB = "RosterB", rosterC = "RosterC", rosterD = "RosterD"

    var grid: (columns: Int, rows: Int) {
        switch self {
        case .rosterA, .rosterB, .rosterC, .rosterD, .fittings: (4, 4)
        case .rooms, .docks: (2, 2)
        case .cargo: (5, 2)
        case .stories: (3, 3)
        default: (1, 1)
        }
    }

    private static let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 128 * 1024 * 1024
        return cache
    }()

    func image(_ index: Int = 0) -> CGImage? {
        let (cols, rows) = grid
        guard index >= 0, index < cols * rows else { return nil }
        let key = rawValue as NSString
        let source: CGImage
        if let cached = Self.cache.object(forKey: key) {
            source = cached
        } else {
            guard let url = Bundle.main.url(forResource: rawValue, withExtension: "png"),
                  let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let loaded = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
            source = loaded
            Self.cache.setObject(loaded, forKey: key, cost: loaded.bytesPerRow * loaded.height)
        }
        if cols == 1 { return source }
        let part = "\(rawValue)-\(index)" as NSString
        if let cached = Self.cache.object(forKey: part) { return cached }
        // The last row contains three panoramic captain portraits.
        let last = self == .rosterA && index >= 12
        let count = last ? 3 : cols
        let x = Double(last ? min(index - 12, 2) : index % cols) / Double(count)
        let y = Double(index / cols) / Double(rows)
        let rect = CGRect(x: x * Double(source.width), y: y * Double(source.height),
                          width: Double(source.width / count), height: Double(source.height / rows))
        guard let cut = source.cropping(to: rect.insetBy(dx: 4, dy: 4)) else { return nil }
        Self.cache.setObject(cut, forKey: part, cost: cut.width * cut.height * 4)
        return cut
    }
}

struct Plate: View {
    let plate: FlightPlate
    var tile: Int
    var stretch: Bool

    init(_ plate: FlightPlate, _ tile: Int = 0, stretch: Bool = false) {
        self.plate = plate
        self.tile = tile
        self.stretch = stretch
    }

    var body: some View {
        let raster = plate.image(tile)
        Canvas { context, size in
            guard let raster else {
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(PMColor.panelInset))
                return
            }
            let factor = max(size.width / CGFloat(raster.width), size.height / CGFloat(raster.height))
            let w = stretch ? size.width : factor * CGFloat(raster.width)
            let h = stretch ? size.height : factor * CGFloat(raster.height)
            let bounds = CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
            context.draw(Image(raster, scale: 1, label: Text(verbatim: "")), in: bounds)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct CrewPhoto: View {
    let index: Int
    static let named = [11, 9, 1, 10, 12, 13, 14]
    static let available = (16..<64).map { $0 } + [0, 2, 3, 4, 5, 6, 7, 8]

    init(role: PortraitRole) {
        index = Self.named[role.rawValue]
    }

    init(crewID: Int, state: GameState) {
        if let role = ArtAdapters.portraitRole(crewID: crewID) {
            index = Self.named[role.rawValue]
        } else if crewID == CrewID.commander {
            index = [0, 5, 7, 8][Int(ArtAdapters.portraitSeed(crewID: crewID, state: state) % 4)]
        } else {
            let ids = (1..<CrewID.count).filter { ArtAdapters.portraitRole(crewID: $0) == nil }
            let pool = Self.available.filter { ![0, 5, 7, 8].contains($0) }
            index = pool[((ids.firstIndex(of: crewID) ?? 0) + Int(state.seed % UInt64(pool.count))) % pool.count]
        }
    }

    var body: some View {
        ZStack { Plate([.rosterA, .rosterB, .rosterC, .rosterD][index / 16], index % 16) }
    }
}

struct LocationScene: View {
    let section: Section
    var system: SystemCardModel?
    var body: some View {
        switch section {
        case .bridge, .shipyard:
            if let system {
                if system.pressure == .war {
                    Plate(.docks, 3)
                } else {
                    switch system.techLevel.rawValue {
                    case 0...2: Plate(.docks, 0)
                    case 4...5: Plate(.docks, 1)
                    case 7: Plate(.docks, 2)
                    default: Plate(.berth)
                    }
                }
            } else { Plate(.berth) }
        case .outfitter: Plate(.rooms)
        case .crew: Plate(.rooms, 1)
        case .bank: Plate(.rooms, 2)
        case .status, .options, .logbook: Plate(.rooms, 3)
        case .quests: Plate(.harbor)
        case .galaxy: Plate(.sky)
        }
    }
}

struct InstrumentBacking: View {
    var opacity = 0.95
    @Environment(\.accessibilityPreferences) private var prefs

    var body: some View {
        // Detailed photography behind small labels creates local contrast failures.
        PMColor.panel
            .opacity(prefs.increaseContrast || prefs.reduceTransparency ? 1 : opacity)
            .overlay(alignment: .top) {
                LinearGradient(colors: [PMColor.strongLine, PMColor.hairline, PMColor.strongLine],
                               startPoint: .leading, endPoint: .trailing).frame(height: 1)
            }
            .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel))
            .shadow(color: .black.opacity(0.42), radius: 7, y: 4)
            .accessibilityHidden(true)
    }
}

struct HullInspection: View {
    let input: ShipArtInput
    // The camera orbits the hull. A grabbed surface moves opposite the orbit.
    static func rotated(_ angle: Double, by dx: CGFloat, facing: ShipFacing) -> Double {
        angle - Double(dx) / 118 * (facing == .left ? -1 : 1)
    }

    @State private var yaw = 0.54
    @State private var pitch = 0.23
    @GestureState private var drag = CGSize.zero
    @State private var close = false
    @State private var expanded = false

    var body: some View {
        viewport(large: false)
            .sheet(isPresented: $expanded) {
                viewport(large: true)
                    .frame(width: 920, height: 560)
                    .padding(8)
                    .background(PMColor.space)
            }
    }

    private func viewport(large: Bool) -> some View {
        ZStack(alignment: .bottomTrailing) {
            Plate(.sky)
            LinearGradient(colors: [PMColor.info.opacity(0.16), .clear, .black.opacity(0.48)], startPoint: .top, endPoint: .bottom)
            FlightHull(input: input, yaw: Self.rotated(yaw, by: drag.width, facing: input.facing),
                       pitch: max(-1.42, min(1.42, pitch + drag.height / 146)), zoom: close ? 1.55 : 0.98, thrust: 0.18, inSheet: large)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, close ? 0 : 30)
            HStack(spacing: 4) {
                if !large {
                    Button { expanded = true } label: { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                        .buttonStyle(PMButtonStyle(compact: true))
                        .accessibilityLabel(Text("Expand"))
                        .accessibilityIdentifier("inspect.expand")
                        .help(Text("Expand"))
                }
                PMButton(title: "Rotate", systemImage: "rotate.3d", help: "Rotate ship or drag to inspect", identifier: "inspect.rotate") {
                    yaw += .pi / 4
                }
                .accessibilityValue(Text(verbatim: "\(Int((yaw * 180 / .pi).rounded()))°"))
                PMButton(title: close ? "Fit" : "Zoom", systemImage: "scope", help: "Toggle close inspection", identifier: "inspect.zoom") {
                    close.toggle()
                }
                PMButton(title: "Reset", help: "Reset inspection angle", identifier: "inspect.reset") {
                    yaw = 0.54
                    pitch = 0.23
                    close = false
                }
                if large {
                    PMButton(title: "Close", help: "Close", identifier: "inspect.close") { expanded = false }
                        .keyboardShortcut(.cancelAction)
                }
            }.padding(.horizontal, 8)
        }
        .clipShape(RoundedRectangle(cornerRadius: PMRadius.control))
        .contentShape(Rectangle())
        .simultaneousGesture(DragGesture(minimumDistance: 4)
            .updating($drag) { value, state, _ in state = value.translation }
            .onEnded { value in
                yaw = Self.rotated(yaw, by: value.translation.width, facing: input.facing)
                pitch = max(-1.42, min(1.42, pitch + value.translation.height / 146))
            })
    }
}
