import Foundation

/// Presets cinematográficos — óptica separada do filme (lente ≠ LUT).
enum Presets {
    static let neutral = PresetDefinition(
        id: "neutral_original",
        name: "Neutral Original",
        shortName: "Neutral",
        description: "Imagem fiel ao sensor, sem estilização.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.00, aspectRatio: "9:16"),
        film: FilmSpec(presetId: "neutral_original", lutName: nil, grainAmount: 0.0, contrast: 1.0, saturation: 1.0)
    )

    static let cinemaAnamorphic = PresetDefinition(
        id: "cinema_anamorphic",
        name: "Cinema Anamorphic",
        shortName: "Anamorphic",
        description: "Formato 2.39:1 com suporte a desqueeze anamórfico e contraste cinematográfico.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.33, aspectRatio: "2.39:1"),
        film: FilmSpec(presetId: "cinema_anamorphic", lutName: "cinema_anamorphic_v1", grainAmount: 0.15, contrast: 1.12, saturation: 0.94)
    )

    static let tokyoStreet = PresetDefinition(
        id: "tokyo_street_35",
        name: "Tokyo Street Rangefinder",
        shortName: "Tokyo 35",
        description: "Ambiente urbano noturno, frios profundos e realces dourados.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.00, aspectRatio: "3:2"),
        film: FilmSpec(presetId: "tokyo_street_35", lutName: "tokyo_street_v1", grainAmount: 0.22, contrast: 1.18, saturation: 1.06)
    )

    static let super8 = PresetDefinition(
        id: "super8_16mm",
        name: "Super 8 / 16mm",
        shortName: "Super 8",
        description: "Película nostálgica em 4:3 com grão orgânico quente.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.00, aspectRatio: "4:3"),
        film: FilmSpec(presetId: "super8_16mm", lutName: "super8_warm_v1", grainAmount: 0.35, contrast: 1.08, saturation: 0.88)
    )

    static let bwNoir = PresetDefinition(
        id: "bw_noir",
        name: "B&W Noir",
        shortName: "B&W Noir",
        description: "Preto e branco dramático de alto contraste.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.00, aspectRatio: "16:9"),
        film: FilmSpec(presetId: "bw_noir", lutName: "bw_noir_v1", grainAmount: 0.25, contrast: 1.30, saturation: 0.0)
    )

    static let dreamSoft = PresetDefinition(
        id: "dream_soft_50",
        name: "Dream Soft",
        shortName: "Dream Soft",
        description: "Suavidade tonal com realces aveludados e cores pastéis.",
        optics: OpticsSpec(lensFacing: .back, desqueeze: 1.00, aspectRatio: "4:5"),
        film: FilmSpec(presetId: "dream_soft_50", lutName: "dream_soft_v1", grainAmount: 0.12, contrast: 0.94, saturation: 0.92)
    )

    static let all: [PresetDefinition] = [
        neutral,
        cinemaAnamorphic,
        tokyoStreet,
        super8,
        bwNoir,
        dreamSoft
    ]

    static func byId(_ id: String) -> PresetDefinition {
        all.first { $0.id == id } ?? neutral
    }
}
