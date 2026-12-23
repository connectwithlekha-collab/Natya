import SwiftUI
import AVFoundation

// MARK: - 11 Glossary

struct GlossaryView: View {
    @Environment(AppModel.self) private var app
    @State private var query = ""
    @State private var category = "All"

    private var shown: [GlossaryTerm] {
        Glossary.terms.filter { t in
            (category == "All" || t.category == category) &&
            (query.isEmpty || t.term.localizedCaseInsensitiveContains(query) || t.definition.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    BackLink(label: "Home")
                    Text("Glossary").font(NFont.display(36)).foregroundStyle(Color.jasmine)
                    Text("Words you will hear in class, explained simply. No need to learn them all at once.")
                        .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                }
                Spacer()
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.jasmine60)
                    TextField("Search a word, like Aramandi", text: $query)
                        .textFieldStyle(.plain)
                        .font(NFont.body(14))
                        .foregroundStyle(Color.jasmine)
                }
                .padding(.horizontal, 14).padding(.vertical, 9)
                .frame(width: 300)
                .background(Capsule().fill(Color.jasmine.opacity(0.07)))
                .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1))
            }
            HStack(spacing: 6) {
                ForEach(Glossary.categories, id: \.self) { c in
                    Button { category = c } label: { Chip(text: c, selected: category == c) }.buttonStyle(RowButtonStyle())
                }
                Spacer()
                Text("\(shown.count) Terms").font(NFont.medium(12)).foregroundStyle(Color.jasmine60)
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(shown) { t in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(t.term).font(NFont.display(19)).foregroundStyle(Color.jasmine)
                                Spacer()
                                Text(t.category.uppercased()).font(NFont.eyebrow(9.5)).tracking(1).foregroundStyle(Color.turmeric)
                            }
                            Text(t.definition).font(NFont.body(13.5)).foregroundStyle(Color.jasmine82)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.jasmine.opacity(0.05)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hairline, lineWidth: 1))
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .glass(radius: 22, padding: 26)
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .onAppear { app.counterText = "\(Glossary.terms.count) Terms"; app.thumbsUpEnabled = false }
    }
}

// MARK: - 16 Session Complete

struct SessionCompleteView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let s = app.lastSession
        HStack(spacing: 48) {
            ArchIllustration(paisley: .jasmine, inset: 24) { SpriteImage(sprite: .figDance) }
                .frame(width: 300, height: 440)
                .shadow(color: .black.opacity(0.35), radius: 26, y: 12)
            VStack(alignment: .leading, spacing: 18) {
                Eyebrow(text: "Session Complete")
                DisplayText(headline(s), size: 42)
                HStack(spacing: 12) {
                    stat(s.map { "\(max(1, Int(($0.seconds / 60).rounded())))" } ?? "0", "Minutes")
                    stat("\(s?.gotIt.count ?? 0)", "Got It")
                    stat(s.map { "\(Int($0.bestHold))s" } ?? "0s", "Best Hold")
                    stat("\(max(app.store.streak, 1))", "Day Streak")
                }
                if let s, !s.items.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Eyebrow(text: "You Practised", color: .jasmine60)
                        FlowLayout(spacing: 6) {
                            ForEach(s.items, id: \.self) { item in
                                HStack(spacing: 5) {
                                    if s.gotIt.contains(item) {
                                        Image(systemName: "checkmark.circle.fill").font(.system(size: 11)).foregroundStyle(Color.mangoLeaf)
                                    }
                                    Text(item).font(NFont.medium(13)).foregroundStyle(Color.jasmine)
                                }
                                .padding(.horizontal, 10).padding(.vertical, 5)
                                .background(Capsule().fill(Color.jasmine.opacity(0.07)))
                            }
                        }
                    }
                }
                HStack(alignment: .top, spacing: 12) {
                    CoachAvatar(face: .faceHappy, size: 44)
                    Text(coachNote(s)).font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 10) {
                    Button("Back Home") { app.home() }.buttonStyle(PrimaryButtonStyle()).keyboardShortcut(.defaultAction)
                    Button("Practice Log") { app.go(.practiceLog) }.buttonStyle(GhostButtonStyle())
                    Button("First Class Ready") { app.go(.firstClass) }.buttonStyle(GhostButtonStyle())
                }
            }
            .frame(width: 560, alignment: .leading)
            .glass(radius: 26, padding: 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { app.thumbsUpEnabled = false }
        .onChange(of: app.command) { _, e in if e?.command == .next { app.home() } }
    }

    private func headline(_ s: PracticeSession?) -> String {
        guard let s, !s.gotIt.isEmpty else { return "Every practice counts." }
        return s.gotIt.count == 1 ? "You got \(s.gotIt[0]) today." : "\(s.gotIt.count) new things, got."
    }

    private func coachNote(_ s: PracticeSession?) -> String {
        guard let s else { return "Come back tomorrow, even for five minutes. Little and often is how dancers are made." }
        if s.gotIt.isEmpty { return "Showing up is the hardest part, and you did. Tomorrow it will feel easier." }
        return "That's real progress. Your guru will notice the care in your hands. See you tomorrow?"
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(NFont.display(28)).foregroundStyle(Color.jasmine)
            Text(label.uppercased()).font(NFont.eyebrow(9.5)).tracking(1).foregroundStyle(Color.jasmine60)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.jasmine.opacity(0.06)))
    }
}

// MARK: - 17 First Class Ready

struct FirstClassReadyView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let ready = app.store.readiness
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 18) {
                BackLink(label: "Home")
                Eyebrow(text: "First Class Ready")
                DisplayText(ready >= 1 ? "You're ready for class." : "Getting ready for your first class.", size: 34)
                HStack(spacing: 20) {
                    ZStack {
                        Circle().stroke(Color.jasmine.opacity(0.14), lineWidth: 12)
                        Circle().trim(from: 0, to: ready)
                            .stroke(Color.sindoor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text("\(Int(ready * 100))%").font(NFont.display(32)).foregroundStyle(Color.jasmine)
                    }
                    .frame(width: 130, height: 130)
                    Text("These are the things a guru usually checks in the first few classes. Arrive knowing them and you'll feel at home.")
                        .font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                        .fixedSize(horizontal: false, vertical: true)
                }
                VStack(spacing: 10) {
                    ForEach(app.store.milestones) { m in
                        Button { open(m.id) } label: {
                            HStack(spacing: 14) {
                                Image(systemName: m.progress >= 1 ? "checkmark.circle.fill" : "circle.dotted")
                                    .font(.system(size: 18))
                                    .foregroundStyle(m.progress >= 1 ? Color.mangoLeaf : Color.jasmine60)
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(m.title).font(NFont.semibold(14.5)).foregroundStyle(Color.jasmine)
                                        Spacer()
                                        Text(m.detail).font(NFont.body(12)).foregroundStyle(Color.jasmine82)
                                    }
                                    ProgressBar(value: m.progress, color: m.progress >= 1 ? .mangoLeaf : .sindoor, height: 4)
                                }
                                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(Color.jasmine60)
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.jasmine.opacity(0.05)))
                        }
                        .buttonStyle(RowButtonStyle())
                    }
                }
            }
            .frame(width: 560, alignment: .leading)
            .glass(radius: 22, padding: 26)

            VStack(alignment: .leading, spacing: 14) {
                ArchIllustration(paisley: .jasmine, inset: 18) { SpriteImage(sprite: .handAnjali) }
                    .frame(height: 230)
                Text("For Your First Class").font(NFont.heading(19)).foregroundStyle(Color.jasmine)
                ForEach(tips, id: \.self) { t in
                    HStack(alignment: .top, spacing: 10) {
                        Circle().fill(Color.turmeric).frame(width: 6, height: 6).padding(.top, 7)
                        Text(t).font(NFont.body(13.5)).foregroundStyle(Color.jasmine82)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(width: 320, alignment: .leading)
            .glass(radius: 22, padding: 22)
            Spacer()
        }
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .onAppear { app.thumbsUpEnabled = false }
    }

    private let tips = [
        "Wear comfortable cotton clothes you can sit low in.",
        "Remove footwear before you step onto the floor.",
        "Bring water and a small towel.",
        "Do Namaskaram before and after class.",
        "It's fine to say you're new. Every dancer was.",
    ]

    private func open(_ id: String) {
        switch id {
        case "namaskaram": app.go(.namaskaram)
        case "aramandi": app.go(.stances)
        case "hastas": app.go(.hastaLibrary)
        case "tattadavu": app.go(.adavu)
        default: app.go(.bhedas)
        }
    }
}

// MARK: - 18 Practice Log

struct PracticeLogView: View {
    @Environment(AppModel.self) private var app
    private let weeks = 16

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 16) {
                BackLink(label: "Home")
                Text("Practice Log").font(NFont.display(34)).foregroundStyle(Color.jasmine)
                HStack(spacing: 12) {
                    stat("\(app.store.streak)", "Day Streak")
                    stat("\(app.store.totalMinutes)", "Minutes")
                    stat("\(app.store.state.sessions.count)", "Sessions")
                }
                Eyebrow(text: "Last \(weeks) Weeks", color: .jasmine60)
                heatmap
                HStack(spacing: 6) {
                    Text("Less").font(NFont.body(11)).foregroundStyle(Color.jasmine60)
                    ForEach([0.0, 4, 10, 20], id: \.self) { m in
                        RoundedRectangle(cornerRadius: 3).fill(color(for: m)).frame(width: 12, height: 12)
                    }
                    Text("More").font(NFont.body(11)).foregroundStyle(Color.jasmine60)
                }
            }
            .frame(width: 560, alignment: .leading)
            .glass(radius: 22, padding: 26)

            VStack(alignment: .leading, spacing: 12) {
                Text("Sessions").font(NFont.heading(19)).foregroundStyle(Color.jasmine)
                if app.store.state.sessions.isEmpty {
                    VStack(spacing: 12) {
                        CoachAvatar(face: .faceGentle, size: 56)
                        Text("Your sessions will appear here. Even five minutes counts.")
                            .font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                            .multilineTextAlignment(.center)
                        Button("Start a Warm-Up") { app.go(.warmUp) }.buttonStyle(PrimaryButtonStyle())
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
                } else {
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(app.store.state.sessions.sorted { $0.start > $1.start }.prefix(40)) { s in
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(s.start.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                                            .font(NFont.semibold(14)).foregroundStyle(Color.jasmine)
                                        Text(practised(s.module)).font(NFont.body(12.5)).foregroundStyle(Color.jasmine82)
                                        Text("Started " + s.start.formatted(date: .omitted, time: .shortened))
                                            .font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                                    }
                                    Spacer()
                                    Text("\(max(1, Int((s.seconds / 60).rounded()))) min").font(NFont.medium(13)).foregroundStyle(Color.jasmine82)
                                }
                                .padding(12)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.jasmine.opacity(0.05)))
                            }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            .frame(width: 380, alignment: .leading)
            .frame(maxHeight: 560, alignment: .top)
            .glass(radius: 22, padding: 22)
            Spacer()
        }
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .onAppear { app.thumbsUpEnabled = false }
    }

    /// "Warm-Up, Hastas" reads as "Warm-Up And Hastas".
    private func practised(_ modules: String) -> String {
        let parts = modules.components(separatedBy: ", ")
        guard parts.count > 1 else { return modules }
        return parts.dropLast().joined(separator: ", ") + " And " + parts.last!
    }

    private var heatmap: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        // Columns are weeks (oldest first), rows are Monday … Sunday.
        let weekday = (cal.component(.weekday, from: today) + 5) % 7   // Monday = 0
        let start = cal.date(byAdding: .day, value: -(weeks - 1) * 7 - weekday, to: today)!
        return HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .trailing, spacing: 4) {
                ForEach(Array(["Mon", "", "Wed", "", "Fri", "", "Sun"].enumerated()), id: \.offset) { _, d in
                    Text(d).font(NFont.body(10)).foregroundStyle(Color.jasmine60).frame(height: 22)
                }
            }
            ForEach(0..<weeks, id: \.self) { w in
                VStack(spacing: 4) {
                    ForEach(0..<7, id: \.self) { d in
                        let day = cal.date(byAdding: .day, value: w * 7 + d, to: start)!
                        let future = day > today
                        RoundedRectangle(cornerRadius: 4)
                            .fill(future ? Color.clear : color(for: app.store.minutes(on: day)))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(cal.isDate(day, inSameDayAs: today) ? Color.jasmine : Color.clear, lineWidth: 1.5))
                            .frame(width: 22, height: 22)
                            .help(future ? "" : "\(day.formatted(.dateTime.day().month())): \(Int(app.store.minutes(on: day))) min")
                    }
                }
            }
        }
    }

    private func color(for minutes: Double) -> Color {
        switch minutes {
        case ..<0.5: return Color.jasmine.opacity(0.08)
        case ..<5: return Color.sindoor.opacity(0.35)
        case ..<15: return Color.sindoor.opacity(0.65)
        default: return Color.sindoor
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(NFont.display(26)).foregroundStyle(Color.jasmine)
            Text(label.uppercased()).font(NFont.eyebrow(9.5)).tracking(1).foregroundStyle(Color.jasmine60)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.jasmine.opacity(0.06)))
    }
}

// MARK: - 19 Settings

struct SettingsView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmReset = false

    var body: some View {
        let s = app.store.settings
        HStack(alignment: .top, spacing: 20) {
            VStack(alignment: .leading, spacing: 16) {
                BackLink()
                Text("Settings").font(NFont.display(34)).foregroundStyle(Color.jasmine)

                section("Camera") {
                    HStack {
                        Text("Camera").font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                        Spacer()
                        Picker("", selection: Binding(
                            get: { app.camera.currentDeviceID ?? "" },
                            set: { id in app.updateSettings { $0.cameraID = id } })) {
                            ForEach(app.camera.devices, id: \.uniqueID) { d in Text(d.localizedName).tag(d.uniqueID) }
                        }
                        .labelsHidden()
                        .frame(width: 240)
                    }
                    toggle("Mirror the camera", "Like a dance studio mirror.", s.mirrored) { v in app.updateSettings { $0.mirrored = v } }
                    toggle("Show dots and lines", "The skeleton drawn over your body.", s.showSkeleton) { v in app.updateSettings { $0.showSkeleton = v } }
                }
                section("Coaching") {
                    toggle("Coach voice", "Hear the coach's tips out loud.", s.coachVoice) { v in app.updateSettings { $0.coachVoice = v } }
                    toggle("Thumbs up to move on", "Hold a thumbs up to go to the next step.", s.gestures) { v in app.updateSettings { $0.gestures = v } }
                    HStack {
                        Text("Tala volume").font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                        Spacer()
                        Slider(value: Binding(get: { s.talaVolume }, set: { v in app.updateSettings { $0.talaVolume = v } }), in: 0...1)
                            .frame(width: 240)
                            .tint(Color.sindoor)
                    }
                }
                if app.updater.isAvailable { updates }
            }
            .frame(width: 560, alignment: .leading)
            .glass(radius: 22, padding: 26)

            VStack(alignment: .leading, spacing: 16) {
                section("You") {
                    HStack {
                        Text("Experience").font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                        Spacer()
                        Picker("", selection: Binding(get: { app.store.profile.experience },
                                                      set: { v in var p = app.store.profile; p.experience = v; app.store.profile = p })) {
                            ForEach(Experience.allCases) { e in Text(e.title).tag(e) }
                        }
                        .labelsHidden()
                        .frame(width: 210)
                    }
                    HStack {
                        Text("Style").font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                        Spacer()
                        Text("Kalakshetra").font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                    }
                }
                section("Privacy") {
                    Text("Your camera is processed on this Mac by Apple's Vision framework. No video is recorded or sent anywhere. Only your progress is saved, in your Library folder.")
                        .font(NFont.body(13)).foregroundStyle(Color.jasmine82)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("Replay Welcome") {
                            var p = app.store.profile; p.onboarded = false; app.store.profile = p
                            app.replace(.welcome)
                        }
                        .buttonStyle(GhostButtonStyle())
                        Button("Reset Progress") { confirmReset = true }
                            .buttonStyle(GhostButtonStyle())
                    }
                }
                section("Keyboard") {
                    shortcut("→  ←", "Next and back")
                    shortcut("Space", "Again")
                    shortcut("H", "Show me")
                    shortcut("M", "Mirror")
                    shortcut("S", "Dots and lines")
                    shortcut("Esc", "Pause")
                }
            }
            .frame(width: 400, alignment: .leading)
            .glass(radius: 22, padding: 22)
            Spacer()
        }
        .padding(.top, 70)
        .padding(.horizontal, 24)
        .onAppear { app.thumbsUpEnabled = false; app.camera.refreshDevices() }
        .confirmationDialog("Reset all progress?", isPresented: $confirmReset) {
            Button("Reset Progress", role: .destructive) { app.store.resetAll() }
        } message: {
            Text("Your sessions and every hasta you've got will be cleared. Settings stay.")
        }
    }

    /// 30.02, 30.07 and 30.08: the app version, Check Now, the download, Restart To Update.
    private var updates: some View {
        let u = app.updater
        return section("Updates") {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text("Natya \(u.currentVersion)").font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                        if let status = updateStatus {
                            Text(status.text).font(NFont.semibold(12)).foregroundStyle(status.color)
                        }
                    }
                    Text(updateDetail).font(NFont.body(12)).foregroundStyle(Color.jasmine60)
                        .lineLimit(1)
                }
                Spacer()
                switch u.phase {
                case .downloading(let p):
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.jasmine.opacity(0.14))
                        Capsule().fill(Color.turmeric).frame(width: 180 * max(p, 0.02))
                    }
                    .frame(width: 180, height: 4)
                    .animation(.linear(duration: 0.2), value: p)
                case .ready:
                    Button("Restart To Update") { app.store.saveNow(); u.restart() }
                        .buttonStyle(PrimaryButtonStyle())
                case .checking:
                    Button("Checking…") {}.buttonStyle(GhostButtonStyle()).disabled(true)
                default:
                    Button("Check Now") { u.checkNow() }.buttonStyle(GhostButtonStyle())
                }
            }
            toggle("Get updates automatically", "New versions download in the background.", u.automatic) { v in u.automatic = v }
        }
    }

    private var updateStatus: (text: String, color: Color)? {
        let u = app.updater
        switch u.phase {
        case .upToDate: return ("Up to date", Color(hex: 0x7FD3A1))
        case .downloading: return ("Natya \(u.newVersion ?? "") is downloading", .turmeric)
        case .ready: return ("Natya \(u.newVersion ?? "") is ready", .turmeric)
        default: return nil
        }
    }

    private var updateDetail: String {
        let u = app.updater
        switch u.phase {
        case .checking: return "Looking for a new version."
        case .downloading(let p): return "\(Int(p * 100))% downloaded."
        case .ready: return u.newNotes.map { "New: \($0)" } ?? "Restart Natya to start using it."
        case .failed: return "Couldn't check just now. Try again in a while."
        default:
            guard let d = u.lastChecked else { return "Not checked yet." }
            let day = Calendar.current.isDateInToday(d) ? "today" : d.formatted(.dateTime.day().month(.abbreviated))
            let time = d.formatted(date: .omitted, time: .shortened).lowercased()
            return "Last checked \(day) at \(time)."
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Eyebrow(text: title, color: .jasmine60)
            content()
        }
    }

    private func toggle(_ title: String, _ detail: String, _ value: Bool, _ set: @escaping (Bool) -> Void) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                Text(detail).font(NFont.body(12)).foregroundStyle(Color.jasmine60)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { value }, set: set))
                .toggleStyle(.switch)
                .tint(Color.sindoor)
                .labelsHidden()
        }
    }

    private func shortcut(_ key: String, _ label: String) -> some View {
        HStack {
            Text(label).font(NFont.body(13)).foregroundStyle(Color.jasmine82)
            Spacer()
            KeyCap(label: key)
        }
    }
}
