import SwiftUI
import AppKit

// MARK: - 4 Welcome

struct WelcomeView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 10) {
                    NatyaMark(size: 34)
                    Text("Natya").font(NFont.display(26)).foregroundStyle(Color.jasmine)
                }
                Eyebrow(text: "Bharatanatyam, at Your Own Pace")
                DisplayText("Walk into your first class feeling ready.", size: 46)
                Text("Natya watches through your camera and gently helps you with hastas, stances and adavus. It never replaces your guru; it helps you arrive prepared.")
                    .font(NFont.body(17))
                    .foregroundStyle(Color.jasmine82)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 10) {
                    feature("hand.raised", "Live feedback on 9 hastas")
                    feature("figure.stand", "Stances, Namaskaram and Tattadavu")
                    feature("lock", "Everything stays on this Mac")
                }
                HStack(spacing: 12) {
                    Button("Let's Begin") { app.replace(.choosePath) }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                    Text("Takes about a minute").font(NFont.body(13)).foregroundStyle(Color.jasmine60)
                }
                .padding(.top, 6)
            }
            .frame(width: 470, alignment: .leading)
            .glass(radius: 26, padding: 36)
            Spacer(minLength: 40)
            ArchIllustration(paisley: .jasmine, inset: 22) {
                SpriteImage(sprite: .figDance)
            }
            .frame(width: 360, height: 520)
            .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
        }
        .padding(.horizontal, 90)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { app.thumbsUpEnabled = false }
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.turmeric).frame(width: 22)
            Text(text).font(NFont.medium(15)).foregroundStyle(Color.jasmine)
        }
    }
}

// MARK: - 5 Camera And Privacy

struct CameraPrivacyView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            OnboardingSteps(current: 2)
            DisplayText("Your camera is your mirror.", size: 38)
            Text("Natya needs your camera to see your hands and posture. Here's our promise:")
                .font(NFont.body(16)).foregroundStyle(Color.jasmine82)
            VStack(alignment: .leading, spacing: 14) {
                promise("cpu", "Seen on this Mac only", "Apple's Vision framework reads your pose right here. No video leaves your computer.")
                promise("record.circle", "Never recorded", "Nothing is saved except your progress, like which hastas you've got.")
                promise("person.crop.circle.badge.checkmark", "Dots, not faces", "The coach only sees points for your joints and fingertips.")
            }
            Divider().overlay(Color.hairline)
            status
            HStack(spacing: 12) {
                switch app.camera.status {
                case .running:
                    Button("Continue") { app.replace(.calibration) }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                case .denied:
                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    Button("Try Again") { app.camera.requestAndStart() }.buttonStyle(GhostButtonStyle())
                default:
                    Button("Turn On Camera") { app.camera.requestAndStart() }
                        .buttonStyle(PrimaryButtonStyle())
                        .keyboardShortcut(.defaultAction)
                }
                Button("Continue Without Camera") { app.finishOnboarding() }
                    .buttonStyle(GhostButtonStyle())
                    .opacity(app.camera.status == .running ? 0 : 1)
            }
        }
        .frame(width: 560, alignment: .leading)
        .glass(radius: 26, padding: 34)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { app.thumbsUpEnabled = false }
    }

    @ViewBuilder private var status: some View {
        HStack(spacing: 10) {
            Circle().fill(statusColor).frame(width: 9, height: 9)
            Text(statusText).font(NFont.medium(14)).foregroundStyle(Color.jasmine)
        }
    }

    private var statusColor: Color {
        switch app.camera.status {
        case .running: return .mangoLeaf
        case .denied, .noCamera: return .turmeric
        default: return .jasmine60
        }
    }

    private var statusText: String {
        switch app.camera.status {
        case .running: return "Camera is on. Lovely, I can see your room."
        case .denied: return "Camera access is off. You can turn it on in System Settings, under Privacy."
        case .noCamera: return "I couldn't find a camera. You can connect one, or use your iPhone with Continuity Camera."
        default: return "Camera is off."
        }
    }

    private func promise(_ icon: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Color.turmeric).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(NFont.semibold(15)).foregroundStyle(Color.jasmine)
                Text(detail).font(NFont.body(14)).foregroundStyle(Color.jasmine82).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct OnboardingSteps: View {
    let current: Int
    private let labels = ["Welcome", "About You", "Camera", "Fit"]
    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(labels.enumerated()), id: \.offset) { i, label in
                HStack(spacing: 6) {
                    Capsule().fill(i <= current ? Color.sindoor : Color.jasmine.opacity(0.2)).frame(width: i == current ? 26 : 14, height: 5)
                    if i == current { Text(label.uppercased()).font(NFont.eyebrow(10)).tracking(1.2).foregroundStyle(Color.turmeric) }
                }
            }
        }
    }
}

// MARK: - 6 Calibration, Full Body Fit

struct CalibrationView: View {
    @Environment(AppModel.self) private var app
    @State private var okSince: Date?
    @State private var done = false

    var body: some View {
        let fit = BodyChecks.fit(app.pose.frame.body)
        ZStack {
            // Framing guide.
            GeometryReader { geo in
                let h = geo.size.height * 0.82, w = h * 0.42
                RoundedRectangle(cornerRadius: w / 2, style: .continuous)
                    .stroke(fit.ok ? Color.mangoLeaf : Color.jasmine.opacity(0.55),
                            style: StrokeStyle(lineWidth: 2.5, dash: fit.ok ? [] : [10, 8]))
                    .frame(width: w, height: h)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .animation(.easeInOut, value: fit.ok)
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 16) {
                    OnboardingSteps(current: 3)
                    Text("Let's find your spot.").font(NFont.display(32)).foregroundStyle(Color.jasmine)
                    Text("Stand about two metres back, so your whole body fits inside the outline.")
                        .font(NFont.body(15)).foregroundStyle(Color.jasmine82)
                        .fixedSize(horizontal: false, vertical: true)
                    VStack(spacing: 8) {
                        ForEach(["Head", "Shoulders", "Hands", "Hips", "Knees", "Feet"], id: \.self) { part in
                            HStack {
                                Text(part).font(NFont.medium(14)).foregroundStyle(Color.jasmine)
                                Spacer()
                                Image(systemName: fit.visible[part] == true ? "checkmark.circle.fill" : "circle.dashed")
                                    .foregroundStyle(fit.visible[part] == true ? Color.mangoLeaf : Color.jasmine60)
                            }
                        }
                    }
                    HStack(spacing: 10) {
                        Button(done ? "Start Practising" : "Waiting for You…") { app.finishOnboarding() }
                            .buttonStyle(PrimaryButtonStyle(color: done ? .sindoor : .sindoor.opacity(0.45)))
                            .disabled(!done)
                            .keyboardShortcut(.defaultAction)
                        Button("Skip") { app.finishOnboarding() }.buttonStyle(GhostButtonStyle())
                    }
                }
                .frame(width: 330, alignment: .leading)
                .glass(radius: 22, padding: 26)
                Spacer()
            }
            .padding(.leading, 28)
            .padding(.top, 40)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack {
                Spacer()
                CoachBubble(face: fit.ok ? .faceHappy : .faceGentle,
                            title: fit.ok ? "Perfect, I can see all of you." : "Almost there.",
                            message: fit.ok ? "You're all set. This is your practice spot." : fit.message,
                            accent: fit.ok ? .jasmine : .jasmine)
                    .frame(width: 520)
                    .padding(.bottom, 34)
            }
        }
        .onChange(of: fit.ok) { _, ok in okSince = ok ? Date() : nil }
        .onChange(of: app.pose.frame.time) { _, _ in
            if let s = okSince, Date().timeIntervalSince(s) > 1.2, !done {
                withAnimation { done = true }
                app.coach.say("Perfect. I can see all of you.")
            }
        }
        .onAppear { app.thumbsUpEnabled = false }
    }
}

// MARK: - About You (asked right after Welcome)

struct ChoosePathView: View {
    @Environment(AppModel.self) private var app
    @State private var experience: Experience = .new

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            OnboardingSteps(current: 1)
            Text("Have you danced before?").font(NFont.display(36)).foregroundStyle(Color.jasmine)
            HStack(spacing: 12) {
                ForEach(Experience.allCases) { e in
                    Button { experience = e } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(e.title).font(NFont.heading(17)).foregroundStyle(Color.jasmine)
                            Text(e.detail).font(NFont.body(13)).foregroundStyle(Color.jasmine82)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
                        .padding(16)
                        .background(
                            ZStack {
                                if experience == e { PaisleyFill(style: .kumkum, tile: 260) }
                                else { Color.jasmine.opacity(0.05) }
                            }
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(experience == e ? Color.sindoor : Color.hairline, lineWidth: 1.5))
                    }
                    .buttonStyle(RowButtonStyle())
                }
            }
            HStack(spacing: 10) {
                Image(systemName: "heart").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.turmeric)
                Text("Whichever you choose, Natya moves at your speed. No timers, no rushing.")
                    .font(NFont.medium(15)).foregroundStyle(Color.jasmine)
            }
            // The style note: Kalakshetra only, said kindly.
            HStack(alignment: .top, spacing: 18) {
                ArchIllustration(paisley: .jasmine, inset: 6) {
                    SpriteImage(sprite: .figAramandi)
                }
                .frame(width: 64, height: 90)
                VStack(alignment: .leading, spacing: 6) {
                    Eyebrow(text: "A Note on Style")
                    Text("Natya teaches the Kalakshetra bani, or style.")
                        .font(NFont.heading(18)).foregroundStyle(Color.jasmine)
                    Text("If your class follows a different style, please don't worry. The styles differ in only a few small details, and at the beginning most people can't even tell them apart. The Namaskaram and the first hastas you learn here will carry into any class, and your teacher will happily show you their way.")
                        .font(NFont.body(14)).foregroundStyle(Color.jasmine82)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Color.jasmine.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.hairline, lineWidth: 1.5))
            HStack {
                Button("Continue") {
                    var prof = app.store.profile
                    prof.experience = experience
                    prof.path = "kalakshetra"
                    app.store.profile = prof
                    app.replace(.cameraPrivacy)
                }
                .buttonStyle(PrimaryButtonStyle())
                .keyboardShortcut(.defaultAction)
                Text("You can change this later in Settings.").font(NFont.body(13)).foregroundStyle(Color.jasmine60)
            }
        }
        .frame(width: 860, alignment: .leading)
        .glass(radius: 26, padding: 34)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { experience = app.store.profile.experience; app.thumbsUpEnabled = false }
    }
}
