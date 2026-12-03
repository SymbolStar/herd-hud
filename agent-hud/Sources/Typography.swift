import Foundation
import SwiftUI

/// User-adjustable typography scale for the HUD panel (Settings → 外观).
enum HUDTextScale {
    static let key = HUDSettings.Key.textScale
    static let range: ClosedRange<Double> = 0.85...1.6
    static let defaultScale: Double = 1.15

    static var stored: Double {
        let raw = UserDefaults.standard.double(forKey: key)
        guard raw > 0 else { return defaultScale }
        return clamp(raw)
    }

    static func clamp(_ value: Double) -> Double {
        min(max(value, range.lowerBound), range.upperBound)
    }
}

private struct HUDTextScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var hudTextScale: CGFloat {
        get { self[HUDTextScaleKey.self] }
        set { self[HUDTextScaleKey.self] = newValue }
    }
}

private struct HUDFontModifier: ViewModifier {
    let size: CGFloat
    var weight: Font.Weight = .regular
    var design: Font.Design = .default
    var monospacedDigit: Bool = false
    @Environment(\.hudTextScale) private var scale

    func body(content: Content) -> some View {
        let font = Font.system(size: size * scale, weight: weight, design: design)
        content.font(monospacedDigit ? font.monospacedDigit() : font)
    }
}

extension View {
    func hudFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design = .default,
        monospacedDigit: Bool = false
    ) -> some View {
        modifier(
            HUDFontModifier(
                size: size,
                weight: weight,
                design: design,
                monospacedDigit: monospacedDigit
            )
        )
    }
}
