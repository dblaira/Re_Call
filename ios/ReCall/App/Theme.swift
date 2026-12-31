import SwiftUI

/// Notorious Recall palette + type. Page surfaces are black; entry forms are white.
enum Brand {
    static let crimson = Color(red: 0xDC / 255, green: 0x14 / 255, blue: 0x3C / 255)
    static let page    = Color(hex: 0x0A1626)              // deep navy page background (was black)
    static let card    = Color(red: 0xF3 / 255, green: 0xEA / 255, blue: 0xD5 / 255) // entry-form background (cream)
    static let ink     = Color.black
    static let dim     = Color(white: 0.6)

    // Reminders-screen palette (from the Figma "Screen / Reminders" frame).
    static let tan         = Color(hex: 0xD5C194)   // RECALL band + tab bar
    static let nearBlack   = Color(hex: 0x0C1E33)   // deep navy — heroes, dark feed cards, FAB options (was near-black)
    static let darkRed     = Color(hex: 0xB00124)   // story / tile red
    static let recallBlue  = Color(hex: 0x021784)   // "RECALL" label
    static let cyan        = Color(hex: 0x0C8A92)   // deep aqua — white text pops
    static let tileBlue    = Color(hex: 0x0F288E)   // deep blue (cyan-card text)
    // Primary palette — "truest" colors, vivid against the navy.
    static let primaryBlue   = Color(hex: 0x1D4ED8)
    static let primaryYellow = Color(hex: 0xF4C400)
    static let primaryGreen  = Color(hex: 0x1E9E57)
    static let tileGray    = Color(hex: 0xCFD3D9)   // light gray tile
    static let tileDark    = Color(hex: 0x14304D)   // lighter navy tile (was near-black)
    static let tabActive   = Color(hex: 0x2E2716)   // active tab label
    static let tabInactive = Color(hex: 0x7D6A45)   // inactive tab label

    /// Bodoni 72 Oldstyle (the "book" cut from the Figma) for editorial titles, with a graceful
    /// serif fallback if the face is absent.
    static func serif(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        Font.custom("Bodoni 72 Oldstyle", size: size).weight(weight)
    }
}

/// One header size for the four tabs, with navy extending through the status-bar safe area
/// and to both side edges, where iPhone Duo keeps its clock and battery.
struct BrandPageHeader<Controls: View>: View {
    let title: String
    var centered = false
    @ViewBuilder var controls: () -> Controls
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isRegularWidth: Bool { horizontalSizeClass == .regular }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Brand.serif(isRegularWidth ? 52 : 48))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
            controls()
                .font(.system(size: 15, weight: .semibold))
        }
        .foregroundStyle(Brand.tan)
        .padding(.horizontal, isRegularWidth ? 28 : 18)
        .padding(.top, 18)
        .padding(.bottom, 4)
        .frame(height: isRegularWidth ? 132 : 128, alignment: .top)
        .frame(maxWidth: .infinity)
        .background(Brand.nearBlack.ignoresSafeArea(edges: [.top, .horizontal]))
        .overlay(alignment: .bottom) {
            Rectangle().fill(Brand.crimson).frame(height: 2)
                .ignoresSafeArea(.container, edges: .horizontal)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pageHeader")
    }
}

extension Color {
    /// 0xRRGGBB convenience initializer for design-token colors.
    init(hex: UInt, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}
