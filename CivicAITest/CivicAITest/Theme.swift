//
//  Theme.swift
//  CivicAI
//
//  The central design system. Refined gold & brown — but with calmer,
//  more neutral shades: soft warm-paper backgrounds (not yellow), an
//  antique/amber gold accent (less neon), and far fewer gradients. Most
//  surfaces are now solid colors; gradients are reserved for the emblem
//  and a single subtle accent line.
//

import SwiftUI

// MARK: - Color Palette

/// CivicAI brand colors, defined in code so the whole theme lives in one
/// file. Each adapts to light/dark mode.
enum CivicColor {

    /// Primary brand color — a refined deep coffee brown (not muddy).
    static let bronze = dynamic(
        light: hex(0x5A4636),
        dark:  hex(0xC8A57E)   // light warm tan for contrast on dark
    )

    /// Accent — an antique amber gold. Deeper and less "yellow" than before.
    static let gold = dynamic(
        light: hex(0xAD8235),
        dark:  hex(0xD6A84E)
    )

    /// A soft, muted gold used only for subtle gradients / highlights.
    static let goldSoft = dynamic(
        light: hex(0xC9A867),
        dark:  hex(0xE8C77E)
    )

    /// App background — soft warm paper in light, deep warm charcoal in dark.
    static let background = dynamic(
        light: hex(0xF6F4F1),
        dark:  hex(0x16120E)
    )

    /// Elevated card surface.
    static let card = dynamic(
        light: hex(0xFFFFFF),
        dark:  hex(0x211C16)
    )

    /// Secondary surface (jargon panels, inputs, alt rows).
    static let cardMuted = dynamic(
        light: hex(0xEFEBE6),
        dark:  hex(0x2B241C)
    )

    /// Hairline border color.
    static let border = dynamic(
        light: hex(0xE4DED6),
        dark:  hex(0x3A3127)
    )

    /// Primary text.
    static let textPrimary = dynamic(
        light: hex(0x2A211A),
        dark:  hex(0xF2EDE6)
    )

    /// Secondary / supporting text.
    static let textSecondary = dynamic(
        light: hex(0x6E6258),
        dark:  hex(0xB6A992)
    )

    /// Calm green for "benefits" / positive framing.
    static let positive = dynamic(
        light: hex(0x3E7D5A),
        dark:  hex(0x6FBF92)
    )

    /// Calm clay-red for "concerns" / caution framing.
    static let caution = dynamic(
        light: hex(0xB05B43),
        dark:  hex(0xDD8C6E)
    )

    // Party colors used by the rep finder, tuned to sit on the warm theme.
    static let partyBlue = dynamic(light: hex(0x2B5FA8), dark: hex(0x6E9BE0))
    static let partyRed  = dynamic(light: hex(0xB23B3B), dark: hex(0xE07A7A))

    // MARK: helpers

    private static func hex(_ value: UInt) -> UIColor {
        UIColor(
            red:   CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue:  CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }
}

// MARK: - Gradients (used sparingly)

extension LinearGradient {
    /// A subtle antique-gold gradient — narrow range so it reads as metal,
    /// not a rainbow. Reserved for the emblem + key accents.
    static var civicGold: LinearGradient {
        LinearGradient(
            colors: [CivicColor.goldSoft, CivicColor.gold],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - The Logo / Emblem

/// CivicAILogo — a vector emblem (Capitol dome + scales of justice + AI
/// spark). Now mostly solid gold with one subtle gradient on the ring, for
/// a cleaner, less busy look. Resolution independent and reused everywhere.
struct CivicAILogo: View {
    var size: CGFloat = 120
    /// When false, renders flatter (for small nav-bar use).
    var detailed: Bool = true

    var body: some View {
        ZStack {
            // Outer ring — the one place we keep a subtle gradient.
            Circle()
                .stroke(LinearGradient.civicGold, lineWidth: size * 0.04)
                .frame(width: size, height: size)

            // Inner disc gives the metal a body.
            Circle()
                .fill(CivicColor.card)
                .frame(width: size * 0.86, height: size * 0.86)

            // Center mark — the curiousity.png logo, sitting inside the disc.
            // Falls back to the vector emblem if the image asset isn't added yet.
            if let ui = UIImage(named: "curiousity") {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size * 0.89, height: size * 0.89)
                    .clipShape(Circle())
            } else {
                VStack(spacing: size * 0.02) {
                    AISpark()
                        .fill(CivicColor.gold)
                        .frame(width: size * 0.22, height: size * 0.22)

                    ScalesOfJustice()
                        .stroke(CivicColor.gold,
                                style: StrokeStyle(lineWidth: size * 0.022,
                                                   lineCap: .round, lineJoin: .round))
                        .frame(width: size * 0.48, height: size * 0.30)

                    CapitolDome()
                        .fill(CivicColor.gold)
                        .frame(width: size * 0.5, height: size * 0.18)
                }
                .frame(width: size * 0.7, height: size * 0.7)
            }
        }
        .frame(width: size, height: size)
        .shadow(color: CivicColor.gold.opacity(detailed ? 0.18 : 0),
                radius: size * 0.05, x: 0, y: size * 0.015)
    }
}

// MARK: - Logo Sub-Shapes

struct AISpark: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = rect.width / 2
        let inner = r * 0.32
        let points = 8
        for i in 0..<(points * 2) {
            let angle = (Double(i) * .pi / Double(points)) - .pi / 2
            let radius = i.isMultiple(of: 2) ? r : inner
            let pt = CGPoint(x: c.x + cos(angle) * radius,
                             y: c.y + sin(angle) * radius)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct ScalesOfJustice: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let midX = rect.midX
        let topY = rect.minY
        let beamY = rect.minY + rect.height * 0.18
        let panY = rect.minY + rect.height * 0.62
        let leftX = rect.minX + rect.width * 0.08
        let rightX = rect.maxX - rect.width * 0.08
        let panW = rect.width * 0.30

        p.move(to: CGPoint(x: midX, y: topY))
        p.addLine(to: CGPoint(x: midX, y: rect.maxY))
        p.move(to: CGPoint(x: midX - rect.width * 0.16, y: rect.maxY))
        p.addLine(to: CGPoint(x: midX + rect.width * 0.16, y: rect.maxY))
        p.move(to: CGPoint(x: leftX, y: beamY))
        p.addLine(to: CGPoint(x: rightX, y: beamY))
        p.move(to: CGPoint(x: leftX, y: beamY))
        p.addLine(to: CGPoint(x: leftX, y: panY))
        p.addArc(center: CGPoint(x: leftX, y: panY), radius: panW / 2,
                 startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.move(to: CGPoint(x: rightX, y: beamY))
        p.addLine(to: CGPoint(x: rightX, y: panY))
        p.addArc(center: CGPoint(x: rightX, y: panY), radius: panW / 2,
                 startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        return p
    }
}

struct CapitolDome: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let domeRect = CGRect(x: rect.midX - rect.width * 0.22, y: rect.minY,
                              width: rect.width * 0.44, height: rect.height * 0.7)
        p.addArc(center: CGPoint(x: domeRect.midX, y: domeRect.maxY),
                 radius: domeRect.width / 2,
                 startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        let base = CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.30,
                          width: rect.width, height: rect.height * 0.30)
        p.addRoundedRect(in: base, cornerSize: CGSize(width: 2, height: 2))
        return p
    }
}

// MARK: - Metallic Gleam (launch screen light sweep)

struct MetallicGleam: ViewModifier {
    var progress: CGFloat
    var bandWidth: CGFloat = 0.16

    func body(content: Content) -> some View {
        content.overlay(
            GeometryReader { geo in
                let w = geo.size.width
                LinearGradient(
                    colors: [.clear, .white.opacity(0.85), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(width: w * bandWidth * 2)
                .blur(radius: 3)
                .rotationEffect(.degrees(20))
                .offset(x: (progress * (w + w * bandWidth * 2)) - w * bandWidth)
            }
            .mask(content)
            .blendMode(.screen)
            .allowsHitTesting(false)
        )
    }
}

extension View {
    func metallicGleam(progress: CGFloat) -> some View {
        modifier(MetallicGleam(progress: progress))
    }
}

// MARK: - Shared UI Building Blocks

/// A clean, flat-ish card. Subtle border + very soft shadow (no heavy
/// gradients) for a calmer, more modern look.
struct CivicCard<Content: View>: View {
    var muted: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(muted ? CivicColor.cardMuted : CivicColor.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(CivicColor.border, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}

/// A small tinted pill for labels / tags.
struct CivicTag: View {
    let text: String
    var systemImage: String? = nil
    var color: Color = CivicColor.bronze

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage) }
            Text(text)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.12))
        .clipShape(Capsule())
    }
}

/// Primary CTA — now a solid gold button (no multi-stop gradient).
struct CivicButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(CivicColor.gold)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Secondary, outline button.
struct CivicOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(CivicColor.bronze)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(CivicColor.gold.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 13)
                    .stroke(CivicColor.gold.opacity(0.5), lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

/// Shown on analysis tabs (Impact / Pros-Cons / Media Bias) when a bill was
/// fetched live and has no curated AI analysis yet. Honest about why.
struct AnalysisUnavailable: View {
    let feature: String
    /// The exact reason AI didn't run, if known (e.g. an OpenAI error).
    var detail: String? = nil

    var body: some View {
        CivicCard(muted: true) {
            VStack(alignment: .leading, spacing: 8) {
                Label("AI \(feature) not generated yet",
                      systemImage: "sparkles.rectangle.stack")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CivicColor.bronze)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(CivicColor.caution)
                }
                Text("The bill's facts (title, description, status) are real from bills.csv. The AI \(feature) needs a working OpenAI key in AIService.apiKey. New keys require billing/credits on your OpenAI account.")
                    .font(.caption)
                    .foregroundStyle(CivicColor.textSecondary)
            }
        }
    }
}

/// Reusable screen header (small logo + title).
struct CivicHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            CivicAILogo(size: 38, detailed: false)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.title2.bold())
                    .foregroundStyle(CivicColor.textPrimary)
                if let subtitle {
                    Text(subtitle).font(.subheadline)
                        .foregroundStyle(CivicColor.textSecondary)
                }
            }
            Spacer()
        }
    }
}

#Preview("Logo") {
    VStack(spacing: 24) {
        CivicAILogo(size: 160)
        Button("Look up a bill") {}.buttonStyle(CivicButtonStyle())
        Button("Upload PDF") {}.buttonStyle(CivicOutlineButtonStyle())
    }
    .padding(40)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(CivicColor.background)
}
