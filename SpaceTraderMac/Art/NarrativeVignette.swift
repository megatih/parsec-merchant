// SPDX-License-Identifier: GPL-2.0-or-later
import ParsecArt
import ParsecEngine
import SwiftUI

/// ART-040: which vignette illustrates each special event (an exhaustive table over `SpecialEventType`).
nonisolated enum NarrativeVignette {
    enum Subject: Equatable, Sendable {
        case planet
        case ship(ShipType)
        case object(VignetteObject)
    }

    static func kind(for type: SpecialEventType) -> Subject {
        switch type {
        case .artifact, .artifactDelivery: .object(.artifact)
        case .dragonfly, .dragonflyBaratas, .dragonflyDestroyed, .dragonflyMelina, .dragonflyRegulas, .dragonflyShield: .ship(.dragonfly)
        case .experiment, .experimentFailed, .experimentStopped: .object(.experimentRip)
        case .gemulon, .gemulonFuel, .gemulonInvaded, .gemulonRescued: .object(.gemulonFleet)
        case .japori: .object(.japoriMedicine)
        case .japoriDelivery: .object(.antidote)
        case .moon, .moonRetirement: .object(.moonDeed)
        case .reactor, .reactorDelivered, .reactorLaser: .object(.reactor)
        case .scarab, .scarabDestroyed, .scarabUpgradeHull: .ship(.scarab)
        case .skill: .object(.tonicBottle)
        case .spaceMonster, .spaceMonsterKilled: .ship(.spaceMonster)
        case .sculpture, .sculptureDelivered, .sculptureHiddenBays: .object(.jewels)
        case .princess, .princessCentauri, .princessInthara, .princessQonos: .ship(.scorpion)
        case .cargoForSale, .eraseRecord, .jarek, .jarekGetsOut, .lottery, .tribble, .tribbleBuyer, .wild, .wildGetsOut, .princessQuantum,
             .princessReturned:
            .planet
        }
    }

    /// The ParsecArt input: the event's system (the current one) for planets, the quest ship's portrait for ships.
    static func input(for type: SpecialEventType, state: GameState) -> VignetteKind {
        switch kind(for: type) {
        case .planet: .planet(ArtAdapters.planetInput(system: state.commander.currentSystem, state: state, showPressure: false))
        case let .ship(ship): .ship(ArtAdapters.typeInput(ship, ruleset: state.ruleset))
        case let .object(object): .object(object)
        }
    }
}

/// UI-ENC-075, ART-040: the drawn vignette of the narrative offer page.
struct NarrativeVignetteView: View {
    let type: SpecialEventType
    let state: GameState

    var body: some View {
        Group {
            let kind = NarrativeVignette.input(for: type, state: state)
            switch kind {
            case let .object(item): Plate(.stories, VignetteObject.allCases.firstIndex(of: item) ?? 0)
            case let .ship(input): FlightHull(input: input).background { Plate(.sky) }
            case .planet: Vignette(kind: kind, seed: state.seed)
            }
        }
            .clipShape(RoundedRectangle(cornerRadius: PMRadius.panel))
            .frame(width: ShipPanelSize.vignette.width, height: ShipPanelSize.vignette.height)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(NarrativeVignette.kind(for: type).isShip ? Text("Ship") : Text("Illustration"))
            .accessibilityAddTraits(.isImage)
    }
}

extension NarrativeVignette.Subject {
    var isShip: Bool {
        if case .ship = self { return true }
        return false
    }
}

/// Only the player's open entries receive an illustration. Branch outcomes remain in the report.
struct QuestIllustration: View {
    let kind: QuestLogKind
    let state: GameState

    var body: some View {
        switch kind {
        case .gemulonInformDays, .gemulonInformTomorrow: Plate(.stories, 7)
        case .experimentInformDays, .experimentInformTomorrow: Plate(.stories, 8)
        case .reactor, .reactorFuel: Plate(.stories, 1)
        case .japoriDeliver: Plate(.stories, 3)
        case .artifact: Plate(.stories, 0)
        case .sculpture: Plate(.stories, 2)
        case .moon: Plate(.stories, 5)
        case .gemulonFuel: Plate(.fittings, 14)
        case .reactorLaser: Plate(.fittings, 3)
        case .princessQuantum: Plate(.fittings, 5)
        case .sculptureHiddenBays: Plate(.fittings, 15)
        case .dragonflyShield: Plate(.fittings, 8)
        case .dragonflyBaratas, .dragonflyMelina, .dragonflyRegulas, .dragonflyZalkon: vessel(.dragonfly)
        case .princessCentauri, .princessInthara, .princessQonos: vessel(.scorpion)
        case .scarabFind, .scarabNotify: vessel(.scarab)
        case .scarabHull: Plate(.rooms)
        case .spaceMonsterKill: vessel(.spaceMonster)
        case .jarek, .jarekImpatient: CrewAvatarView(crewID: CrewID.jarek, side: 60)
        case .wild, .wildImpatient: CrewAvatarView(crewID: CrewID.wild, side: 60)
        case let .princessReturn(id), let .princessReturning(id), let .princessReturningImpatient(id):
            CrewAvatarView(crewID: id, side: 60)
        case .tribbles: Plate(.rooms, 3)
        }
    }

    private func vessel(_ kind: ShipType) -> some View {
        FlightHull(input: ArtAdapters.typeInput(kind, ruleset: state.ruleset)).background { Plate(.sky) }
    }
}
