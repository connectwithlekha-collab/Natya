import SwiftUI

// MARK: - 2A Home (floats over the camera)

struct HomeView: View {
    @Environment(AppModel.self) private var app

    private var nextHasta: Hasta {
        HastaLibrary.all.first { !app.store.isMastered("hasta:\($0.id)") && $0.tracking != .guided } ?? HastaLibrary.pataka
    }

    private var allHastasGot: Bool { app.store.masteredHastaCount >= HastaLibrary.all.count }

    /// Once the nine hastas are done: the first thing still open, in the order of the
    /// cards below, or a round of the game.
    private var afterHastas: (line: String, button: String, route: Route) {
        let s = app.store
        if !s.isMastered("namaskaram") { return ("let's try the Namaskaram", "Continue With Namaskaram", .namaskaramCards) }
        if let x = BodyChecks.Stance.allCases.first(where: { !s.isMastered("stance:\($0.rawValue)") }) {
            return ("let's try \(x.name)", "Continue With \(x.name)", .stancePractice(x.rawValue))
        }
        if let b = Bheda.all.first(where: { !s.isMastered("bheda:\($0.id)") }) {
            return ("let's try \(b.name)", "Continue With \(b.name)", .bhedaPractice(b.id))
        }
        if !s.isMastered("adavu:tattadavu-1") || !s.isMastered("adavu:nattadavu-1") {
            return ("let's dance an adavu", "Continue With Adavus", .adavu)
        }
        return ("how about a round of Hasta Rush", "Play Hasta Rush", .hastaRush)
    }

    private var lastMastered: Hasta? {
        app.store.state.mastered
            .filter { $0.key.hasPrefix("hasta:") && HastaLibrary.isInSet(String($0.key.dropFirst(6))) }
            .max(by: { $0.value < $1.value })
            .flatMap { HastaLibrary.byID(String($0.key.dropFirst(6))) }
    }

    private var headline: String {
        app.store.state.sessions.isEmpty ? "Let's take your first step." : "Ready when you are."
    }

    private var message: String {
        if allHastasGot {
            let n = afterHastas
            return "You've got all nine hastas. Today, \(n.line)\(n.route == .hastaRush ? "?" : ".")"
        }
        if let last = lastMastered, last.id != nextHasta.id {
            return "You've got \(last.name). Today, let's meet \(nextHasta.name), \(nextHasta.meaning.lowercased())."
        }
        if app.store.state.sessions.isEmpty {
            return "Start with a short warm-up, or go straight to your first hasta, Pataka."
        }
        return "Pick up where you left off with \(nextHasta.name), or choose anything below."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                greeting
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    quickLink("First Class Ready", "\(Int(app.store.readiness * 100))%", .firstClass)
                    quickLink("Practice Log", "\(app.store.totalMinutes) min", .practiceLog)
                    quickLink("Glossary", "\(Glossary.terms.count) words", .glossary)
                }
            }
            Spacer()
            if app.updater.showsBubble {
                updateBubble
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 20)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
            modules
        }
        .animation(.easeInOut(duration: 0.3), value: app.updater.showsBubble)
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear { app.thumbsUpEnabled = false }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: app.greeting)
            DisplayText(headline, size: 36)
            Text(message).font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("FIRST CLASS READY").font(NFont.eyebrow(10)).tracking(1.2).foregroundStyle(Color.jasmine82)
                    Spacer()
                    Text("\(Int(app.store.readiness * 100))%").font(NFont.semibold(12)).foregroundStyle(Color.jasmine82)
                }
                ProgressBar(value: app.store.readiness)
            }
            .padding(.top, 4)
            HStack(spacing: 10) {
                Button(allHastasGot ? afterHastas.button : "Continue With \(nextHasta.name)") {
                    app.go(allHastasGot ? afterHastas.route : .hastaIntro(nextHasta.id))
                }
                    .buttonStyle(PrimaryButtonStyle())
                    .keyboardShortcut(.defaultAction)
                Button("5-Min Warm-Up") { app.go(.warmUp) }
                    .buttonStyle(GhostButtonStyle())
            }
            .padding(.top, 4)
        }
        .frame(width: 430, alignment: .leading)
        .glass(radius: 20, padding: 24)
    }

    /// 21.04 Home, Update Ready: a new version has downloaded.
    private var updateBubble: some View {
        CoachBubble(
            title: "Something new is ready.",
            message: "Restart Natya to see it. Your progress stays just as it is.",
            trailing: AnyView(HStack(spacing: 8) {
                Button("Later") { app.updater.bubbleDismissed = true }
                    .buttonStyle(GhostButtonStyle())
                Button("Restart") { app.store.saveNow(); app.updater.restart() }
                    .buttonStyle(PrimaryButtonStyle())
            }.fixedSize())
        )
        .frame(width: 640)
    }

    private func quickLink(_ title: String, _ value: String, _ route: Route) -> some View {
        Button { app.go(route) } label: {
            HStack(spacing: 10) {
                Text(title).font(NFont.medium(13)).foregroundStyle(Color.jasmine)
                Text(value).font(NFont.semibold(12)).foregroundStyle(Color.turmeric)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Color.jasmine60)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(Capsule().fill(Color.ink.opacity(0.66)))
            .background(Capsule().fill(.ultraThinMaterial).environment(\.colorScheme, .dark))
            .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
        }
        .buttonStyle(RowButtonStyle())
    }

    private struct Module: Identifiable {
        let id: String
        let title: String
        let subtitle: String
        let art: Sprite
        let route: Route
        let active: Bool
        /// Shows this hasta's drawing instead of the character art.
        var hasta: Hasta? = nil
    }

    private var moduleList: [Module] {
        let s = app.store
        let stanceNext = s.isMastered("stance:aramandi") ? "Aramandi Held" : (s.isMastered("stance:samapadam") ? "Aramandi Next" : "Start With Samapadam")
        let hastaCount = s.masteredHastaCount
        let bhedas = Bheda.all.filter { s.wasTried("bheda:\($0.id)") }.count
        let bhedasGot = Bheda.all.allSatisfy { s.isMastered("bheda:\($0.id)") }
        // A card turns red once everything in it is Got It.
        return [
            Module(id: "namaskaram", title: "Namaskaram",
                   subtitle: s.isMastered("namaskaram") ? "Completed" : "Begin Here",
                   art: .handAnjali, route: .namaskaramCards, active: s.isMastered("namaskaram")),
            Module(id: "stances", title: "Stances", subtitle: stanceNext, art: .figAramandi, route: .stanceLibrary, active: s.isMastered("stance:samapadam") && s.isMastered("stance:aramandi")),
            Module(id: "hastas", title: "Hastas",
                   subtitle: hastaCount == 0 ? "\(HastaLibrary.all.count) to Discover" : "\(hastaCount) of \(HastaLibrary.all.count) Got",
                   art: .figPataka, route: .hastaLibrary, active: hastaCount == HastaLibrary.all.count),
            Module(id: "bhedas", title: "Bhedas",
                   subtitle: bhedas == 0 ? "Head, Neck, Eyes" : "\(bhedas) Tried",
                   art: .faceSideGlance, route: .bhedas, active: bhedasGot),
            Module(id: "adavus", title: "Adavus",
                   subtitle: s.isMastered("adavu:tattadavu-1") ? "Tattadavu Got" : "Tatadavu and Natadavu",
                   art: .figDance, route: .adavu, active: s.isMastered("adavu:tattadavu-1")),
            Module(id: "rush", title: "Hasta Rush", subtitle: "A Quick Hand Game",
                   art: .handTripataka, route: .hastaRush, active: s.rush.best != nil, hasta: HastaLibrary.byID("tripataka")),
        ]
    }

    private var modules: some View {
        HStack(spacing: 12) {
            ForEach(moduleList) { m in
                Button { app.go(m.route) } label: { ModuleCard(title: m.title, subtitle: m.subtitle, art: m.art, active: m.active, hasta: m.hasta) }
                    .buttonStyle(RowButtonStyle())
            }
        }
    }
}

struct ModuleCard: View {
    let title: String
    let subtitle: String
    let art: Sprite
    var active = false
    var hasta: Hasta? = nil
    @State private var hover = false

    var body: some View {
        VStack(spacing: 10) {
            ArchIllustration(paisley: .jasmine, inset: 10) {
                if let hasta { HastaArt(hasta: hasta, drawing: true) } else { SpriteImage(sprite: art) }
            }
            .aspectRatio(0.78, contentMode: .fit)
            .frame(maxHeight: 150)
            Text(title).font(NFont.display(18)).foregroundStyle(Color.jasmine)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(subtitle).font(NFont.medium(12)).foregroundStyle(active ? Color.turmeric : Color.jasmine82)
                .lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(
            ZStack {
                if active { PaisleyFill(style: .kumkum, tile: 260) }
                else {
                    Color.ink.opacity(0.66)
                    Rectangle().fill(.ultraThinMaterial).environment(\.colorScheme, .dark).opacity(0.6)
                }
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(active ? Color.sindoor : (hover ? Color.jasmine.opacity(0.35) : Color.hairline), lineWidth: 1.5))
        .scaleEffect(hover ? 1.02 : 1)
        .animation(.easeOut(duration: 0.15), value: hover)
        .onHover { hover = $0 }
    }
}
