import SwiftUI

// MARK: - 12A Stances Library

struct StanceLibraryView: View {
    @Environment(AppModel.self) private var app

    private var stances: [BodyChecks.Stance] { BodyChecks.Stance.allCases }
    private func learned(_ s: BodyChecks.Stance) -> Bool { app.store.isMastered("stance:\(s.rawValue)") }
    private var learnedCount: Int { stances.filter(learned).count }
    /// The first stance not yet learned; nil once all three are.
    private var upNext: BodyChecks.Stance? { stances.first { !learned($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                BackLink(label: "Home")
                Text("Stances").font(NFont.display(34)).foregroundStyle(Color.jasmine)
                Text("The three ways a dancer stands. Every adavu begins in one of them.")
                    .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
            }
            HStack(spacing: 12) {
                ForEach(Array(stances.enumerated()), id: \.element) { i, s in
                    Button { app.go(.stancePractice(s.rawValue)) } label: {
                        StanceTile(stance: s, number: i + 1, learned: learned(s), upNext: s == upNext)
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
            .frame(maxHeight: .infinity)
            HStack {
                Text("Three stances, from standing to a full sit. Tap any card to practise it.")
                    .font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                Spacer()
                let next = upNext ?? .samapadam
                if upNext != nil {
                    Text("Up next for you").font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                }
                Button("\(upNext == nil ? "Practise" : "Continue With") \(next.name)") {
                    app.go(.stancePractice(next.rawValue))
                }
                .buttonStyle(PrimaryButtonStyle())
            }
        }
        .glass(radius: 22, padding: 24)
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear { app.counterText = "\(learnedCount) of \(stances.count) Learned" }
    }
}

struct StanceTile: View {
    let stance: BodyChecks.Stance
    let number: Int
    let learned: Bool
    let upNext: Bool
    @State private var hover = false

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(String(format: "%02d", number)).font(NFont.semibold(12)).tracking(1.6).foregroundStyle(Color.jasmine60)
                Spacer()
                if learned {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 14)).foregroundStyle(Color.mangoLeaf)
                } else if upNext {
                    Circle().fill(Color.turmeric).frame(width: 8, height: 8)
                }
            }
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: 0xFDF6E5))
                if let img = StancesView.drawings[stance] {
                    Image(nsImage: img).resizable().interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .padding(.vertical, 12)
                }
            }
            .frame(maxHeight: .infinity)
            Text(stance.name).font(NFont.heading(20)).foregroundStyle(Color.jasmine)
            Text(stance.meaning).font(NFont.body(14)).foregroundStyle(Color.jasmine82)
        }
        .padding(.horizontal, 10).padding(.top, 10).padding(.bottom, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.jasmine.opacity(upNext ? 0.1 : 0.06)))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(hover ? Color.sindoor : (upNext ? Color.turmeric : Color.jasmine.opacity(0.12)), lineWidth: upNext || hover ? 1.5 : 1))
        .scaleEffect(hover ? 1.01 : 1)
        .animation(.easeOut(duration: 0.15), value: hover)
        .onHover { hover = $0 }
    }
}
