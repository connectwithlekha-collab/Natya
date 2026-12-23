import Foundation

// MARK: - Namaskaram

struct NamaskaramStep: Identifiable {
    let id: Int
    let move: NamaskaramMove
    let title: String
    /// The short line on the practice card.
    let note: String
    /// What the coach asks for.
    let ask: String
    let image: String
    /// Drawings that lean to one side follow the mirror, so they move like the reflection.
    /// True when the drawing needs turning over while the mirror is on, false when it
    /// needs turning over while it's off, nil when it never does.
    var flipInMirror: Bool? = nil

    func flipped(mirrored: Bool) -> Bool { flipInMirror.map { $0 == mirrored } ?? false }
}

enum Namaskaram {
    static let intro = "A thank you to God, the earth, your teacher and the audience."
    static let steps: [NamaskaramStep] = [
        NamaskaramStep(id: 1, move: .start, title: "Stand Tall",
                       note: "Both hands in Katakamukha at your chest, elbows out.",
                       ask: "Stand tall, both hands in Katakamukha at your chest.", image: "start"),
        NamaskaramStep(id: 2, move: .stampRight, title: "Stamp Right Foot",
                       note: "Lift it in front, then stamp. Hands stay at your chest.",
                       ask: "Lift your right foot and stamp.", image: "stamp-right", flipInMirror: true),
        NamaskaramStep(id: 3, move: .stampLeft, title: "Stamp Left Foot",
                       note: "The same on the other side.",
                       ask: "Now stamp your left foot.", image: "stamp-right", flipInMirror: false),
        NamaskaramStep(id: 4, move: .shoulders, title: "At Your Shoulders",
                       note: "Both hands in Shikhara, thumbs pointing down.",
                       ask: "Hands in Shikhara, thumbs down on your shoulders.", image: "shikhara-shoulders"),
        NamaskaramStep(id: 5, move: .armsSides, title: "Arms To The Sides",
                       note: "Shikhara, thumbs up. Turn your head to the right.",
                       ask: "Stretch your arms out to the sides, and turn your head to the right.",
                       image: "arms-out-shikhara", flipInMirror: false),
        NamaskaramStep(id: 6, move: .armsForward, title: "Arms Forward",
                       note: "Shikhara side by side, thumbs pointing outward.",
                       ask: "Stretch both arms forward, hands side by side.", image: "arms-forward-shikhara"),
        NamaskaramStep(id: 7, move: .touchEarth, title: "Touch The Earth",
                       note: "Sit in Muzhumandi and bow. Go as low as is comfortable.",
                       ask: "Sit down slowly, and touch the earth.", image: "touch-earth"),
        NamaskaramStep(id: 8, move: .touchEyes, title: "Touch Your Eyes",
                       note: "Stay low. Close your eyes and rest your fingers on them.",
                       ask: "Stay low, and touch your closed eyes.", image: "touch-eyes"),
        NamaskaramStep(id: 9, move: .aboveHead, title: "Above Your Head",
                       note: "Stand up, palms together. A salute to God.",
                       ask: "Stand up, and lift your joined palms above your head.", image: "anjali-above"),
        NamaskaramStep(id: 10, move: .forehead, title: "At Your Forehead",
                       note: "Palms together. A salute to your teacher.",
                       ask: "Now bring your palms to your forehead.", image: "anjali-forehead"),
        NamaskaramStep(id: 11, move: .chest, title: "At Your Chest",
                       note: "Palms together. A salute to the audience.",
                       ask: "Now bring your palms to your chest.", image: "anjali-chest"),
    ]
}

// MARK: - Adavu

struct Adavu: Identifiable {
    enum Kind { case tatadavu, natadavu }
    let id: String
    let name: String
    let number: Int
    let kind: Kind
    let meaning: String
    let syllables: [String]
    let beats: Int
    let summary: String
    /// Steps for the right side; the left side swaps the words.
    let steps: [String]
    let available: Bool

    func steps(left: Bool) -> [String] {
        guard left else { return steps }
        return steps.map {
            $0.replacingOccurrences(of: "right", with: "\u{1}")
              .replacingOccurrences(of: "left", with: "right")
              .replacingOccurrences(of: "\u{1}", with: "left")
        }
    }
}

enum Adavus {
    static let all: [Adavu] = [
        Adavu(id: "tattadavu-1", name: "Tatadavu", number: 1, kind: .tatadavu, meaning: "Striking Steps",
              syllables: ["Thai", "ya", "thai", "hi"], beats: 8,
              summary: "Sit in Aramandi with your hands on your waist. Lift one foot a little and strike the floor flat. Right, then left.",
              steps: ["Hands on your waist, elbows out.", "Sit in Aramandi.", "Lift your right foot a little off the floor.", "Strike it down flat.", "Repeat with the left foot."],
              available: true),
        Adavu(id: "nattadavu-1", name: "Natadavu", number: 1, kind: .natadavu, meaning: "Heel Strikes",
              syllables: ["Thai", "ya", "thai", "hi"], beats: 8,
              summary: "Sit in Aramandi with your arms out in Tripataka, palms down. Stretch one leg to the side, heel down and toes up, then come back. Right, then left.",
              steps: ["Sit in Aramandi.", "Arms out at shoulder height, Tripataka, palms down.", "Stretch your right leg to the side, heel on the floor, toes up, and turn your right palm up.", "Come back to Aramandi.", "Repeat on the left."],
              available: true),
    ]
}

// MARK: - Warm-up

struct WarmUpExercise: Identifiable {
    let id: String
    let name: String
    let seconds: Double
    let instruction: String
    let sides: Bool
    let coach: String
}

enum WarmUp {
    static let routine: [WarmUpExercise] = [
        WarmUpExercise(id: "neck", name: "Neck Rolls", seconds: 40,
                       instruction: "Drop your chin and roll your head slowly from shoulder to shoulder.", sides: false,
                       coach: "Slow and easy. There's no rush."),
        WarmUpExercise(id: "ankle", name: "Ankle Circles", seconds: 60,
                       instruction: "Lift one foot a little and draw slow circles with your toes.", sides: true,
                       coach: "Hold the wall if you like. Balance comes with time."),
        WarmUpExercise(id: "hips", name: "Hip Openers", seconds: 50,
                       instruction: "Feet wide, toes out. Sink gently and press your knees open.", sides: false,
                       coach: "This is what makes Aramandi feel easy later."),
        WarmUpExercise(id: "knees", name: "Gentle Knee Bends", seconds: 50,
                       instruction: "Heels together, toes out. Bend and rise, slowly.", sides: false,
                       coach: "Keep your back tall as you bend."),
        WarmUpExercise(id: "wrists", name: "Wrist And Finger Rolls", seconds: 50,
                       instruction: "Roll your wrists, then open and close your fingers one by one.", sides: false,
                       coach: "Your hastas will thank you for this."),
        WarmUpExercise(id: "eyes", name: "Eye Stretches", seconds: 50,
                       instruction: "Head still. Look up, down, left and right, then draw slow circles.", sides: false,
                       coach: "Blink between each stretch."),
    ]
    static var totalSeconds: Double { routine.reduce(0) { $0 + $1.seconds } }
}

// MARK: - Glossary

struct GlossaryTerm: Identifiable {
    var id: String { term }
    let term: String
    let category: String
    let definition: String
}

enum Glossary {
    static let categories = ["All", "Postures", "Movement", "Hands", "Rhythm", "Expression", "Tradition"]
    static let terms: [GlossaryTerm] = [
        GlossaryTerm(term: "Abhinaya", category: "Expression", definition: "The art of expression, showing feeling through face, eyes and hands."),
        GlossaryTerm(term: "Adavu", category: "Movement", definition: "A basic step. Adavus are the building blocks of every dance."),
        GlossaryTerm(term: "Aramandi", category: "Postures", definition: "The half-sitting stance, with heels together and knees turned out."),
        GlossaryTerm(term: "Asamyuta Hasta", category: "Hands", definition: "A single-hand gesture. There are 28 of them."),
        GlossaryTerm(term: "Bani", category: "Tradition", definition: "A style of dancing passed down from teacher to student over generations."),
        GlossaryTerm(term: "Bhedas", category: "Movement", definition: "Small, precise movements of the head, eyes and neck."),
        GlossaryTerm(term: "Drishti", category: "Expression", definition: "Movements of the eyes. Where the hand goes, the eyes follow."),
        GlossaryTerm(term: "Hasta", category: "Hands", definition: "A hand gesture. Some carry meaning, some simply add beauty."),
        GlossaryTerm(term: "Jati", category: "Rhythm", definition: "A rhythmic phrase of spoken syllables, danced as footwork."),
        GlossaryTerm(term: "Muzhumandi", category: "Postures", definition: "The full-sitting stance, on your toes with knees wide and low."),
        GlossaryTerm(term: "Namaskaram", category: "Tradition", definition: "The salute to the earth, guru and audience before and after dance."),
        GlossaryTerm(term: "Natyarambha", category: "Postures", definition: "The foundational opening stance of Bharatanatyam."),
        GlossaryTerm(term: "Nritta", category: "Movement", definition: "Pure dance. Rhythm and shape, with no story to tell."),
        GlossaryTerm(term: "Nritya", category: "Expression", definition: "Dance that tells a story, mixing steps with gesture and feeling."),
        GlossaryTerm(term: "Samapadam", category: "Postures", definition: "Standing straight with feet together. Where everything begins."),
        GlossaryTerm(term: "Samyuta Hasta", category: "Hands", definition: "A two-hand gesture, like Anjali. There are 23 of them."),
        GlossaryTerm(term: "Tala", category: "Rhythm", definition: "The rhythmic cycle that keeps the beat steady under your feet."),
        GlossaryTerm(term: "Tattadavu", category: "Movement", definition: "The first adavu: striking the floor with the flat of the foot."),
    ]
}

// MARK: - Experience

/// Asked once at the start, as a kind hello. It never changes pacing or content:
/// Natya always follows the dancer's own speed.
enum Experience: String, CaseIterable, Identifiable, Codable {
    case new, returning, some
    var id: String { rawValue }
    var title: String {
        switch self {
        case .new: return "I'm Completely New"
        case .returning: return "I'm Coming Back to Dance"
        case .some: return "I've Had a Few Classes"
        }
    }
    var detail: String {
        switch self {
        case .new: return "Wonderful. We'll begin right at the very start, together."
        case .returning: return "Welcome back. Your body remembers more than you think."
        case .some: return "Lovely. A lot of this will feel familiar, and that helps."
        }
    }
}
