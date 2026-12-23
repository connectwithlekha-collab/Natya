import SwiftUI

/// Maps normalised (unmirrored, top-left) image points to view points for an
/// aspect-filled, optionally mirrored preview.
struct FrameMapper {
    let viewSize: CGSize
    let imageAspect: CGFloat
    let mirrored: Bool

    func map(_ p: CGPoint) -> CGPoint {
        let va = viewSize.width / max(viewSize.height, 1)
        let w: CGFloat, h: CGFloat
        if imageAspect > va { h = viewSize.height; w = h * imageAspect } else { w = viewSize.width; h = w / imageAspect }
        let ox = (viewSize.width - w) / 2, oy = (viewSize.height - h) / 2
        let x = mirrored ? 1 - p.x : p.x
        return CGPoint(x: ox + x * w, y: oy + p.y * h)
    }

    /// Size of one unit of normalised height, in points.
    var unit: CGFloat {
        let va = viewSize.width / max(viewSize.height, 1)
        return imageAspect > va ? viewSize.height : viewSize.width / imageAspect
    }
}

/// Dots and lines drawn over the user's own body, hands and face.
struct SkeletonOverlay: View {
    @Environment(AppModel.self) private var app
    var highlight: [Finger: Color]
    var tint: Color

    static let fingerChains: [(Finger, [HandJoint])] = [
        (.thumb, [.wrist, .thumbCMC, .thumbMP, .thumbIP, .thumbTip]),
        (.index, [.wrist, .indexMCP, .indexPIP, .indexDIP, .indexTip]),
        (.middle, [.wrist, .middleMCP, .middlePIP, .middleDIP, .middleTip]),
        (.ring, [.wrist, .ringMCP, .ringPIP, .ringDIP, .ringTip]),
        (.little, [.wrist, .littleMCP, .littlePIP, .littleDIP, .littleTip]),
    ]
    static let palmRing: [HandJoint] = [.indexMCP, .middleMCP, .ringMCP, .littleMCP]

    static let bodyBones: [(BodyJoint, BodyJoint)] = [
        (.leftShoulder, .rightShoulder), (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.neck, .root), (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
        (.nose, .neck),
    ]

    var body: some View {
        let frame = app.pose.frame
        let aspect = app.camera.frameSize.width / max(app.camera.frameSize.height, 1)
        let mirrored = app.store.settings.mirrored
        Canvas { ctx, size in
            let m = FrameMapper(viewSize: size, imageAspect: aspect, mirrored: mirrored)
            let lineW = max(2, m.unit * 0.0035)

            if let body = frame.body {
                var path = Path()
                var warnPath = Path()
                let warn = app.skeletonWarn
                for (a, b) in Self.bodyBones {
                    guard let p = body[a], let q = body[b] else { continue }
                    // The shoulder and hip lines join two limbs, so they keep the main colour.
                    let across = (a == .leftShoulder && b == .rightShoulder) || (a == .leftHip && b == .rightHip)
                    if !across, warn.contains(a), warn.contains(b) {
                        warnPath.move(to: m.map(p)); warnPath.addLine(to: m.map(q))
                    } else {
                        path.move(to: m.map(p)); path.addLine(to: m.map(q))
                    }
                }
                ctx.drawLayer { l in
                    l.addFilter(.shadow(color: tint.opacity(0.6), radius: 6))
                    l.stroke(path, with: .color(tint.opacity(0.85)), style: StrokeStyle(lineWidth: lineW, lineCap: .round))
                }
                if !warnPath.isEmpty {
                    ctx.stroke(warnPath, with: .color(.turmeric), style: StrokeStyle(lineWidth: lineW * 1.4, lineCap: .round))
                }
                for (j, p) in body.points {
                    let c = m.map(p)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)),
                             with: .color(warn.contains(j) ? .turmeric : tint))
                }
            }

            for hand in frame.hands {
                for (finger, chain) in Self.fingerChains {
                    let pts = chain.compactMap { hand[$0] }.map(m.map)
                    guard pts.count > 1 else { continue }
                    var path = Path()
                    path.addLines(pts)
                    let color = highlight[finger] ?? tint
                    ctx.drawLayer { l in
                        l.addFilter(.shadow(color: color.opacity(0.7), radius: 5))
                        l.stroke(path, with: .color(color.opacity(0.95)),
                                 style: StrokeStyle(lineWidth: highlight[finger] != nil ? lineW * 1.6 : lineW, lineCap: .round, lineJoin: .round))
                    }
                    for (i, p) in pts.enumerated() where i > 0 {
                        let r: CGFloat = i == pts.count - 1 ? 5 : 3.5
                        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                    }
                    if let tip = pts.last, highlight[finger] != nil {
                        ctx.stroke(Path(ellipseIn: CGRect(x: tip.x - 11, y: tip.y - 11, width: 22, height: 22)),
                                   with: .color(color.opacity(0.7)), lineWidth: 2)
                    }
                }
                let ring = Self.palmRing.compactMap { hand[$0] }.map(m.map)
                if ring.count == 4 {
                    var p = Path(); p.addLines(ring)
                    ctx.stroke(p, with: .color(tint.opacity(0.7)), lineWidth: lineW * 0.8)
                }
                if let w = hand[.wrist] {
                    let c = m.map(w)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 6, width: 12, height: 12)), with: .color(tint))
                }
            }

            if let face = frame.face {
                for p in face.landmarks {
                    let c = m.map(p)
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 1.6, y: c.y - 1.6, width: 3.2, height: 3.2)), with: .color(tint.opacity(0.9)))
                }
            }

            if let g = app.faceGuide { Self.draw(g, in: &ctx, m: m) }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Hand diagram

/// A dot-and-line drawing of a hasta, generated from its HastaShape.
/// Used wherever the character sheet has no matching hand.
struct HandDiagram: View {
    let shape: HastaShape
    var ink: Color = .ink
    var accent: Color = .sindoor

    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width, size.height)
            let ox = (size.width - s) / 2, oy = (size.height - s) / 2
            func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }

            let wrist = P(0.5, 0.93)
            // Knuckle positions across the top of the palm.
            let bases: [Finger: CGPoint] = [
                .index: P(0.36, 0.52), .middle: P(0.47, 0.49), .ring: P(0.58, 0.51), .little: P(0.68, 0.56),
            ]
            let lengths: [Finger: CGFloat] = [.index: 0.34, .middle: 0.38, .ring: 0.35, .little: 0.27]
            let spread: CGFloat = shape.apart.isEmpty ? (shape.together ? 2.5 : 6) : 14
            let baseAngle: [Finger: CGFloat] = [.index: -spread * 1.5, .middle: -spread * 0.5, .ring: spread * 0.5, .little: spread * 1.5]

            // Where touching fingertips meet the thumb.
            let meet = P(0.37, 0.5)

            var tips: [Finger: CGPoint] = [:]
            var chains: [Finger: [CGPoint]] = [:]

            for f in [Finger.index, .middle, .ring, .little] {
                let base = bases[f]!, len = lengths[f]! * s
                var a = baseAngle[f]!
                if shape.apart.contains(where: { $0.1 == f && $0.0 != .thumb }) && f == .little { a += 10 }
                let touching = shape.touches.contains { ($0.0 == .thumb && $0.1 == f) || ($0.1 == .thumb && $0.0 == f) }
                var pts: [CGPoint] = [base]
                if touching {
                    let ctrl = CGPoint(x: base.x + (meet.x - base.x) * 0.2, y: base.y - len * 0.45)
                    for i in 1...3 {
                        let t = CGFloat(i) / 3
                        let x = (1 - t) * (1 - t) * base.x + 2 * (1 - t) * t * ctrl.x + t * t * meet.x
                        let y = (1 - t) * (1 - t) * base.y + 2 * (1 - t) * t * ctrl.y + t * t * meet.y
                        pts.append(CGPoint(x: x, y: y))
                    }
                } else {
                    // Front view: bending towards the camera shortens a segment;
                    // folding takes it back down over the palm.
                    let scale: [CGFloat]
                    switch shape.state(f) {
                    case .straight, .open, .any: scale = [1, 1, 1]
                    case .curved, .bent: scale = [0.92, 0.62, 0.42]
                    case .folded: scale = [0.62, -0.32, -0.28]
                    case .curled: scale = [0.36, -0.3, -0.24]
                    }
                    let dir = (-90 + a) * .pi / 180
                    let ux = cos(dir), uy = sin(dir)
                    var p = base
                    let seg: [CGFloat] = [0.45, 0.3, 0.25]
                    for i in 0..<3 {
                        let d = seg[i] * len * scale[i]
                        // Folded segments drift a little sideways so the dots don't stack.
                        let side: CGFloat = scale[i] < 0 ? 0.04 * len : 0
                        p = CGPoint(x: p.x + ux * d + side, y: p.y + uy * d)
                        pts.append(p)
                    }
                }
                chains[f] = pts
                tips[f] = pts.last
            }

            // Thumb.
            let thumbBase = P(0.34, 0.8)
            var thumb: [CGPoint] = [thumbBase]
            let touchesThumb = shape.touches.contains { $0.0 == .thumb || $0.1 == .thumb }
            if touchesThumb {
                thumb += [P(0.27, 0.68), P(0.3, 0.57), meet]
            } else {
                switch shape.thumb {
                case .alongside: thumb += [P(0.3, 0.68), P(0.34, 0.6), P(0.38, 0.57)]
                case .out, .any: thumb += [P(0.25, 0.7), P(0.17, 0.62), P(0.1, 0.55)]
                case .across: thumb += [P(0.32, 0.67), P(0.42, 0.62), P(0.54, 0.62)]
                case .up: thumb += [P(0.3, 0.66), P(0.29, 0.52), P(0.29, 0.4)]
                }
            }
            chains[.thumb] = thumb

            // Palm outline.
            var palm = Path()
            palm.move(to: wrist)
            palm.addLine(to: thumbBase)
            palm.addLine(to: bases[.index]!)
            palm.addLine(to: bases[.middle]!)
            palm.addLine(to: bases[.ring]!)
            palm.addLine(to: bases[.little]!)
            palm.addLine(to: P(0.66, 0.84))
            palm.closeSubpath()
            ctx.fill(palm, with: .color(ink.opacity(0.06)))
            ctx.stroke(palm, with: .color(ink.opacity(0.35)), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))

            for f in Finger.allCases {
                guard let pts = chains[f] else { continue }
                var path = Path(); path.addLines(pts)
                let isKey = shape.state(f) != .straight && shape.state(f) != .any || (f == .thumb && shape.thumb != .any)
                let color = isKey ? accent : ink
                ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: s * 0.022, lineCap: .round, lineJoin: .round))
                for (i, p) in pts.enumerated() {
                    let r = s * (i == pts.count - 1 ? 0.026 : 0.017)
                    ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(color))
                }
            }
            let wr = s * 0.03
            ctx.fill(Path(ellipseIn: CGRect(x: wrist.x - wr, y: wrist.y - wr, width: wr * 2, height: wr * 2)), with: .color(ink))
            if touchesThumb {
                ctx.stroke(Path(ellipseIn: CGRect(x: meet.x - s * 0.05, y: meet.y - s * 0.05, width: s * 0.1, height: s * 0.1)),
                           with: .color(accent.opacity(0.6)), lineWidth: 1.5)
            }
        }
    }
}

/// The redrawn hand when `drawing` is on (hasta screens), otherwise character
/// art when the sheet has the hand, otherwise the generated diagram.
struct HastaArt: View {
    let hasta: Hasta
    var drawing = false
    var body: some View {
        if drawing, let img = Res.image("hasta-\(hasta.id)") {
            Image(nsImage: img)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else if let sprite = hasta.sprite {
            SpriteImage(sprite: sprite)
        } else {
            HandDiagram(shape: hasta.shape).padding(6)
        }
    }
}

// MARK: - Face guide

/// Where a moving bheda should take the head, in image space (top-left
/// origin, unmirrored), like the face box.
struct FaceGuide: Equatable {
    var target: CGRect
    var from: CGPoint?
    var shoulderY: CGFloat?
    var shoulderLabel: String? = nil
}

extension SkeletonOverlay {
    static func draw(_ g: FaceGuide, in ctx: inout GraphicsContext, m: FrameMapper) {
        let a = m.map(CGPoint(x: g.target.minX, y: g.target.minY))
        let b = m.map(CGPoint(x: g.target.maxX, y: g.target.maxY))
        let r = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
        let dash = StrokeStyle(lineWidth: 2.5, lineCap: .round, dash: [8, 8])
        ctx.stroke(Path(ellipseIn: r.insetBy(dx: -r.width * 0.08, dy: -r.height * 0.12)), with: .color(Color.jasmine.opacity(0.85)), style: dash)

        if let from = g.from {
            let s = m.map(from), e = CGPoint(x: r.midX, y: r.midY)
            let dx = e.x - s.x
            if abs(dx) > 14 {
                let dir: CGFloat = dx > 0 ? 1 : -1
                let tip = CGPoint(x: e.x - dir * 6, y: s.y)
                var p = Path()
                p.move(to: s); p.addLine(to: tip)
                p.move(to: CGPoint(x: tip.x - dir * 12, y: tip.y - 9)); p.addLine(to: tip)
                p.addLine(to: CGPoint(x: tip.x - dir * 12, y: tip.y + 9))
                ctx.stroke(p, with: .color(.turmeric), style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
            }
        }

        if let y = g.shoulderY {
            let w = g.target.width * 1.6
            let l = m.map(CGPoint(x: g.target.midX - w, y: y)), rr = m.map(CGPoint(x: g.target.midX + w, y: y))
            var p = Path()
            p.move(to: l); p.addLine(to: rr)
            ctx.stroke(p, with: .color(Color.jasmine.opacity(0.6)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [6, 8]))
            if let label = g.shoulderLabel {
                ctx.draw(Text(label).font(NFont.medium(13)).foregroundColor(.jasmine),
                         at: CGPoint(x: max(l.x, rr.x) - 4, y: l.y - 14), anchor: .trailing)
            }
        }
    }
}
