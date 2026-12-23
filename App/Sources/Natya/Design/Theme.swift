import SwiftUI
import AppKit
import CoreText

// MARK: - Resources

enum Res {
    /// Resources live in Natya_Natya.bundle. Inside the packaged .app it sits in
    /// Contents/Resources; during `swift run` SwiftPM's own accessor finds it.
    static let bundle: Bundle = {
        if let url = Bundle.main.resourceURL?.appendingPathComponent("Natya_Natya.bundle"),
           let b = Bundle(url: url) { return b }
        return Bundle.module
    }()

    static func url(_ name: String, _ ext: String, in folder: String) -> URL? {
        bundle.url(forResource: name, withExtension: ext, subdirectory: folder)
    }

    static func image(_ name: String) -> NSImage? {
        guard let url = url(name, "png", in: "Images") else { return nil }
        return NSImage(contentsOf: url)
    }

    static func registerFonts() {
        for name in ["Eczar", "Mukta-Regular", "Mukta-Medium", "Mukta-SemiBold", "Mukta-Bold"] {
            if let url = url(name, "ttf", in: "Fonts") {
                CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
            }
        }
    }
}

// MARK: - Colour (Sindoor theme)

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }

    /// Brand and progress. Never used to mean "wrong".
    static let sindoor = Color(hex: 0xC8102E)
    static let kumkum = Color(hex: 0x8A0A1F)
    static let jasmine = Color(hex: 0xF7EBD3)
    static let ink = Color(hex: 0x1A0D0A)
    /// "Adjust this".
    static let turmeric = Color(hex: 0xF2C230)
    /// "Got it".
    static let mangoLeaf = Color(hex: 0x2E9A5E)
    static let cardCream = Color(hex: 0xF8F0E1)
    static let cardCreamLight = Color(hex: 0xFFF8EA)
    static let brass = Color(hex: 0xC9A24A)

    static let jasmine82 = Color.jasmine.opacity(0.82)
    static let jasmine60 = Color.jasmine.opacity(0.6)
    static let hairline = Color.jasmine.opacity(0.18)
}

// MARK: - Type (Manuscript: Eczar + Mukta)

enum NFont {
    static func display(_ size: CGFloat) -> Font { .custom("Eczar", size: size).weight(.bold) }
    static func heading(_ size: CGFloat) -> Font { .custom("Eczar", size: size).weight(.semibold) }
    static func body(_ size: CGFloat = 15) -> Font { .custom("Mukta-Regular", size: size) }
    static func medium(_ size: CGFloat = 15) -> Font { .custom("Mukta-Medium", size: size) }
    static func semibold(_ size: CGFloat = 15) -> Font { .custom("Mukta-SemiBold", size: size) }
    static func bold(_ size: CGFloat = 15) -> Font { .custom("Mukta-Bold", size: size) }
    /// Small spaced capitals, used for eyebrows like "EXERCISE 2 OF 6".
    static func eyebrow(_ size: CGFloat = 11) -> Font { .custom("Mukta-Bold", size: size) }
}

/// Multi-line Eczar heading with tight leading. Eczar's built-in line
/// height is very tall, and SwiftUI can't reduce line spacing below it.
struct DisplayText: View {
    let text: String
    var size: CGFloat = 40
    var color: Color = .jasmine

    init(_ text: String, size: CGFloat = 40, color: Color = .jasmine) {
        self.text = text
        self.size = size
        self.color = color
    }

    var body: some View {
        FlowLayout(spacing: size * 0.24, rowSpacing: -size * 0.42) {
            ForEach(Array(text.split(separator: " ").enumerated()), id: \.offset) { _, word in
                Text(String(word)).font(NFont.display(size)).foregroundStyle(color)
            }
        }
    }
}

extension View {
    /// Trims Eczar's tall built-in line box on single-line display text.
    func tightDisplay(_ size: CGFloat) -> some View {
        padding(.vertical, -size * 0.16)
    }
}

struct Eyebrow: View {
    let text: String
    var color: Color = .turmeric
    var body: some View {
        Text(text.uppercased())
            .font(NFont.eyebrow(11))
            .tracking(1.4)
            .foregroundStyle(color)
    }
}

// MARK: - Glass

struct GlassPanel: ViewModifier {
    var radius: CGFloat = 20
    var padding: CGFloat = 20
    var opacity: Double = 0.66

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(Color.ink.opacity(opacity))
                    )
            }
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 24, y: 10)
    }
}

extension View {
    func glass(radius: CGFloat = 20, padding: CGFloat = 20, opacity: Double = 0.66) -> some View {
        modifier(GlassPanel(radius: radius, padding: padding, opacity: opacity))
    }
}

/// Small rounded glass pill used in the top bar.
struct GlassPill<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 8) { content }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(Color.ink.opacity(0.66)))
            .background(Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .dark))
            .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
    }
}

// MARK: - Paisley

enum Paisley: String {
    case jasmine, kumkum, sindoor

    var image: NSImage? { Res.image("paisley-\(rawValue)") }
}

/// Tiles one of the paisley textures. Always placed BEHIND illustrations.
struct PaisleyFill: View {
    let style: Paisley
    var tile: CGFloat = 300

    var body: some View {
        GeometryReader { geo in
            if let img = style.image {
                Rectangle().fill(
                    ImagePaint(image: Image(nsImage: img), scale: tile / 480)
                )
                .frame(width: geo.size.width, height: geo.size.height)
            } else {
                Rectangle().fill(fallback)
            }
        }
    }

    private var fallback: Color {
        switch style {
        case .jasmine: return .cardCream
        case .kumkum: return Color(hex: 0x6A0E21)
        case .sindoor: return .sindoor
        }
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = .sindoor
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NFont.semibold(15))
            .foregroundStyle(Color.jasmine)
            .padding(.horizontal, 20)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(color.opacity(configuration.isPressed ? 0.8 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .contentShape(Rectangle())
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(NFont.semibold(15))
            .foregroundStyle(Color.jasmine)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.jasmine.opacity(configuration.isPressed ? 0.16 : 0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.hairline, lineWidth: 1)
            )
            .contentShape(Rectangle())
    }
}

/// Plain borderless button with a hover tint.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

// MARK: - Small parts

struct NatyaMark: View {
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            Circle().fill(Color.sindoor)
            Text("N")
                .font(NFont.display(size * 0.56))
                .foregroundStyle(Color.jasmine)
                .offset(y: size * 0.04)
        }
        .frame(width: size, height: size)
    }
}

struct KeyCap: View {
    let label: String
    var body: some View {
        Text(label)
            .font(NFont.semibold(11))
            .foregroundStyle(Color.jasmine82)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Color.jasmine.opacity(0.3), lineWidth: 1))
    }
}

struct Chip: View {
    let text: String
    var selected = false
    var body: some View {
        Text(text)
            .font(NFont.medium(13))
            .foregroundStyle(selected ? Color.jasmine : Color.jasmine82)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(Capsule().fill(selected ? Color.sindoor : Color.jasmine.opacity(0.06)))
            .overlay(Capsule().strokeBorder(selected ? Color.clear : Color.hairline, lineWidth: 1))
    }
}

struct ProgressBar: View {
    var value: Double
    var color: Color = .sindoor
    var height: CGFloat = 5
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.jasmine.opacity(0.14))
                Capsule().fill(color)
                    .frame(width: max(height, geo.size.width * min(max(value, 0), 1)))
            }
        }
        .frame(height: height)
    }
}

/// Status tag shown on cards: "Got It", "Practising", "New".
struct StatusTag: View {
    enum Kind { case gotIt, adjust, new, soon }
    let kind: Kind
    var text: String? = nil

    var body: some View {
        Text(text ?? defaultText)
            .font(NFont.bold(10.5))
            .tracking(0.8)
            .textCase(.uppercase)
            .foregroundStyle(fg)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(bg))
    }

    private var defaultText: String {
        switch kind {
        case .gotIt: return "Got It"
        case .adjust: return "Practising"
        case .new: return "New"
        case .soon: return "Coming Soon"
        }
    }
    private var fg: Color {
        switch kind {
        case .gotIt: return .mangoLeaf
        case .adjust: return Color(hex: 0x8A6A00)
        case .new: return .sindoor
        case .soon: return Color.ink.opacity(0.5)
        }
    }
    private var bg: Color {
        switch kind {
        case .gotIt: return Color.mangoLeaf.opacity(0.14)
        case .adjust: return Color.turmeric.opacity(0.25)
        case .new: return Color.sindoor.opacity(0.1)
        case .soon: return Color.ink.opacity(0.06)
        }
    }
}

extension Double {
    /// 75 → "1:15"
    var clock: String {
        let s = Int(self.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
