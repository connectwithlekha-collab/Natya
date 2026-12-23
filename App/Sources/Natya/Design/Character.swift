import SwiftUI
import AppKit

/// Crops from the character sheet (assets/character-sheet-cutout.png, 2720×1530,
/// transparent background). Rects are in original pixels, top-left origin.
enum Sprite: String, CaseIterable {
    case figAramandi, figPataka, figSide, figBack, figDance
    case faceHappy, faceSurprised, faceDetermined, faceGentle
    case faceShy, faceAmazed, faceSideGlance, faceSerene
    case handPataka, handTripataka, handShikhara, handPinch, handFlowing
    case handSuchi, handHamsasya, handBeak, handKartarimukha, handMayura, handSoft
    case handAnjali, handSimhamukha
    case feetBells, feetCrossed

    var rect: CGRect {
        switch self {
        case .figAramandi: return CGRect(x: 130, y: 60, width: 370, height: 810)
        case .figPataka: return CGRect(x: 650, y: 60, width: 354, height: 812)
        case .figSide: return CGRect(x: 1160, y: 55, width: 250, height: 820)
        case .figBack: return CGRect(x: 1520, y: 60, width: 425, height: 815)
        case .figDance: return CGRect(x: 2036, y: 50, width: 494, height: 820)
        case .faceHappy: return CGRect(x: 85, y: 925, width: 255, height: 300)
        case .faceSurprised: return CGRect(x: 415, y: 925, width: 230, height: 300)
        case .faceDetermined: return CGRect(x: 715, y: 925, width: 270, height: 300)
        case .faceGentle: return CGRect(x: 1060, y: 925, width: 240, height: 300)
        case .faceShy: return CGRect(x: 95, y: 1250, width: 200, height: 280)
        case .faceAmazed: return CGRect(x: 410, y: 1250, width: 225, height: 280)
        case .faceSideGlance: return CGRect(x: 744, y: 1250, width: 212, height: 280)
        case .faceSerene: return CGRect(x: 1071, y: 1250, width: 210, height: 280)
        case .handPataka: return CGRect(x: 1405, y: 925, width: 126, height: 270)
        case .handTripataka: return CGRect(x: 1595, y: 935, width: 115, height: 265)
        case .handShikhara: return CGRect(x: 1770, y: 940, width: 165, height: 185)
        case .handPinch: return CGRect(x: 1968, y: 935, width: 172, height: 172)
        case .handFlowing: return CGRect(x: 2170, y: 935, width: 205, height: 178)
        case .handSuchi: return CGRect(x: 1760, y: 1150, width: 200, height: 115)
        case .handHamsasya: return CGRect(x: 1975, y: 1110, width: 140, height: 156)
        case .handBeak: return CGRect(x: 2180, y: 1105, width: 190, height: 160)
        case .handKartarimukha: return CGRect(x: 1383, y: 1278, width: 160, height: 250)
        case .handMayura: return CGRect(x: 1595, y: 1278, width: 150, height: 250)
        case .handSoft: return CGRect(x: 1779, y: 1278, width: 170, height: 250)
        case .handAnjali: return CGRect(x: 1976, y: 1280, width: 194, height: 250)
        case .handSimhamukha: return CGRect(x: 2215, y: 1280, width: 135, height: 250)
        case .feetBells: return CGRect(x: 2418, y: 945, width: 190, height: 230)
        case .feetCrossed: return CGRect(x: 2429, y: 1235, width: 232, height: 295)
        }
    }

    private static let sheet: CGImage? = {
        Res.image("character")?.cgImage(forProposedRect: nil, context: nil, hints: nil)
    }()
    private static var cache: [Sprite: NSImage] = [:]

    var image: NSImage? {
        if let hit = Sprite.cache[self] { return hit }
        guard let sheet = Sprite.sheet, let cg = sheet.cropping(to: rect) else { return nil }
        let img = NSImage(cgImage: cg, size: rect.size)
        Sprite.cache[self] = img
        return img
    }
}

struct SpriteImage: View {
    let sprite: Sprite
    var body: some View {
        if let img = sprite.image {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            Color.clear
        }
    }
}

// MARK: - Arch frame

/// Temple-arch silhouette: straight sides, semicircular top.
struct ArchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + r))
        p.addArc(center: CGPoint(x: rect.midX, y: rect.minY + r), radius: r,
                 startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// An illustration inside an arch, with the paisley texture BEHIND it.
struct ArchIllustration<Art: View>: View {
    var paisley: Paisley = .jasmine
    var inset: CGFloat = 14
    var border: Color = .brass
    @ViewBuilder var art: Art

    var body: some View {
        ZStack {
            PaisleyFill(style: paisley, tile: 220)
            art.padding(.horizontal, inset).padding(.top, inset * 1.6).padding(.bottom, inset * 0.6)
        }
        .clipShape(ArchShape())
        .overlay(ArchShape().stroke(border.opacity(0.7), lineWidth: 1.5))
    }
}

/// Coach avatar: a circle crop of a face.
struct CoachAvatar: View {
    var face: Sprite = .faceHappy
    var size: CGFloat = 52
    var body: some View {
        ZStack {
            PaisleyFill(style: .jasmine, tile: 140)
            SpriteImage(sprite: face).padding(.top, size * 0.06)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(Color.brass.opacity(0.8), lineWidth: 1.5))
    }
}
