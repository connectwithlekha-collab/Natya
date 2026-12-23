import Foundation

enum Finger: Int, CaseIterable, Hashable {
    case thumb, index, middle, ring, little

    var name: String {
        switch self {
        case .thumb: return "thumb"
        case .index: return "index finger"
        case .middle: return "middle finger"
        case .ring: return "ring finger"
        case .little: return "little finger"
        }
    }
}

/// How a finger should look.
enum FingerState: Equatable {
    case straight      // fully extended
    case curved        // softly bent, cupped
    case folded        // bent down: either curved hard or curled
    case curled        // folded into the palm
    case open          // straight or softly curved, just not folded
    case bent          // any visible bend, even a small one
    case any
}

enum ThumbState: Equatable {
    case alongside     // bent in against the side of the palm (Pataka)
    case out           // stretched away from the fingers (Ardhachandra)
    case across        // folded across the palm or over the fingers (Mushti)
    case up            // straight up, rest of the hand closed (Shikhara)
    case any
}

/// Geometric description of a single-hand hasta. Used by the live
/// classifier and by the dot-and-line diagram.
struct HastaShape {
    var thumb: ThumbState = .any
    var index: FingerState = .any
    var middle: FingerState = .any
    var ring: FingerState = .any
    var little: FingerState = .any
    /// Pairs of fingertips that touch.
    var touches: [(Finger, Finger)] = []
    /// Pairs of fingertips held clearly apart.
    var apart: [(Finger, Finger)] = []
    /// Straight fingers held close together.
    var together = false
    /// All four fingertips gathered near the thumb tip, measured loosely.
    var gathered = false
    /// The opposite: fingertips clearly away from the thumb tip.
    var spread = false
    /// Fingers fanned apart, measured as a whole. Soft bends and any thumb are fine.
    var fanned = false

    func state(_ f: Finger) -> FingerState {
        switch f {
        case .thumb: return .any
        case .index: return index
        case .middle: return middle
        case .ring: return ring
        case .little: return little
        }
    }

    func touches(_ f: Finger) -> Bool { touches.contains { $0.0 == f || $0.1 == f } }
}

enum Tracking: String {
    /// Tracked and checked live.
    case live
    /// Tracked, but the camera can confuse it with neighbours; encouragement is gentler.
    case experimental
    /// Movement-based: shown with guidance, no automatic check.
    case guided
}

struct HastaStage {
    let label: String
    let hastaID: String
    /// What the coach says when this stage comes up.
    let cue: String
    /// A looser shape to check instead of the borrowed hasta's own rule.
    var shape: HastaShape? = nil
}

struct Hasta: Identifiable, Hashable {
    let id: String
    var number: Int
    var name: String
    let meaning: String
    var shape: HastaShape
    let tracking: Tracking
    let steps: [String]
    let uses: [String]
    let tip: String
    var sprite: Sprite? = nil
    /// Other accepted forms of the hasta (for example the Katakamukha variants).
    var altShapes: [HastaShape] = []
    /// For a hasta that moves: the poses to show in turn, each borrowed from
    /// another hasta (its shape and drawing). Empty for a held hasta.
    var stages: [HastaStage] = []
    /// How many times to go through all the stages.
    var rounds = 3
    /// For a double-hand (samyuta) hasta: how the two hands sit together.
    var pair: PairRelation? = nil

    var isDouble: Bool { pair != nil }

    static func == (a: Hasta, b: Hasta) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// How the two hands of a double-hand hasta relate. Each case is one
/// loose camera check, on top of "both hands seen".
enum PairRelation {
    case palmsTogether   // Anjali
    case handsDown       // Dola
    case wristsCrossed   // Utsanga
    case fistOnPalm      // Shivalinga

    /// What the coach says while the camera looks for both hands.
    var cue: String {
        switch self {
        case .palmsTogether: return "Raise both hands in front of your chest, palms facing each other."
        case .handsDown: return "Step back so the camera sees both hands down by your sides."
        case .wristsCrossed: return "Raise both hands in front of your chest and cross them at the wrists."
        case .fistOnPalm: return "Hold both hands in front of your chest, one above the other."
        }
    }
}

/// The hastas in the app: a beginner's set, single-hand then double-hand,
/// numbered 1 to 9. The full single-hand list stays below as `everything`
/// (Shikhara's rule is also the thumbs-up gesture).
enum HastaLibrary {
    static let beginnerSingleIDs = ["pataka", "tripataka", "shikhara", "katakamukha", "alapadma"]

    static let all: [Hasta] = {
        var list = beginnerSingleIDs.compactMap { id in everything.first { $0.id == id } } + doubles
        for i in list.indices { list[i].number = i + 1 }
        if let k = list.firstIndex(where: { $0.id == "katakamukha" }) { list[k].name = "Katakamukha" }
        return list
    }()

    static var single: [Hasta] { all.filter { !$0.isDouble } }
    static var double: [Hasta] { all.filter(\.isDouble) }

    static func isInSet(_ id: String) -> Bool { all.contains { $0.id == id } }

    static let doubles: [Hasta] = [
        Hasta(id: "anjali", number: 0, name: "Anjali", meaning: "Salutation",
              shape: HastaShape(), tracking: .experimental,
              steps: ["Hold both hands flat, fingers together and pointing up.", "Bring your palms together and press them flat.", "Hold them in front of your chest."],
              uses: ["Prayer", "Greeting", "Namaskaram"],
              tip: "Press the palms flat, so no gap shows between them.",
              pair: .palmsTogether),
        Hasta(id: "dola", number: 0, name: "Dola", meaning: "Swing",
              shape: HastaShape(), tracking: .experimental,
              steps: ["Stand with your arms relaxed by your sides.", "Let both hands hang down in Pataka, fingers pointing to the floor.", "Keep the fingers long and together."],
              uses: ["Beginning a dance", "Rest", "Sorrow"],
              tip: "Step back so the camera can see your hands by your thighs.",
              pair: .handsDown),
        Hasta(id: "utsanga", number: 0, name: "Utsanga", meaning: "Embrace",
              shape: HastaShape(), tracking: .experimental,
              steps: ["With both hands, lift your thumb and little finger, and bend the middle three.", "Cross your wrists in front of your chest.", "Lift both hands up."],
              uses: ["An embrace", "Shyness", "Armlets"],
              tip: "Cross at the wrists, not the forearms.",
              pair: .wristsCrossed),
        Hasta(id: "shivalinga", number: 0, name: "Shivalinga", meaning: "Shiva's Emblem",
              shape: HastaShape(), tracking: .experimental,
              steps: ["Make Shikhara with one hand: a fist with the thumb up.", "Hold the other hand flat, palm facing up.", "Rest the fist on the open palm."],
              uses: ["Lord Shiva", "Prayer"],
              tip: "The thumb stands tall, like the linga.",
              pair: .fistOnPalm),
    ]

    /// Every single-hand hasta, in the traditional order, with Katakamukha's
    /// three versions as their own entries. Only some are in the app's set.
    static let everything: [Hasta] = [
        Hasta(id: "pataka", number: 1, name: "Pataka", meaning: "The Flag",
              shape: HastaShape(thumb: .alongside, index: .straight, middle: .straight, ring: .straight, little: .straight, together: true),
              tracking: .live,
              steps: ["Hold all four fingers straight and close together.", "Bend your thumb in so it rests against the side of your palm.", "Keep your palm flat, facing forward."],
              uses: ["Beginning a dance", "Clouds", "A forest", "Night", "A river"],
              tip: "Think of a flag held still in the wind: long fingers, no gaps.",
              sprite: .handPataka),
        Hasta(id: "tripataka", number: 2, name: "Tripataka", meaning: "Three Parts of the Flag",
              shape: HastaShape(thumb: .alongside, index: .straight, middle: .straight, ring: .folded, little: .straight),
              tracking: .live,
              steps: ["Start from Pataka.", "Bend only your ring finger down.", "Keep the other three fingers tall."],
              uses: ["A crown", "A tree", "A lamp's flame", "Lord Indra's vajra"],
              tip: "Only the ring finger moves. The little finger stays up beside it.",
              sprite: .handTripataka),
        Hasta(id: "ardhapataka", number: 3, name: "Ardhapataka", meaning: "Half Flag",
              shape: HastaShape(thumb: .alongside, index: .straight, middle: .straight, ring: .folded, little: .folded),
              tracking: .live,
              steps: ["Start from Tripataka.", "Bend your little finger down as well.", "Index and middle stay straight together."],
              uses: ["Tender leaves", "A knife", "A flag on a tower", "The number two"],
              tip: "Ring and little finger fold together, like a half-closed flag."),
        Hasta(id: "kartarimukha", number: 4, name: "Kartarimukha", meaning: "Scissors Face",
              shape: HastaShape(thumb: .across, index: .straight, middle: .straight, ring: .folded, little: .folded,
                                touches: [(.thumb, .ring)], apart: [(.index, .middle)]),
              tracking: .live,
              steps: ["Start from Ardhapataka.", "Open your index and middle fingers into a V.", "Rest your thumb on the folded ring finger."],
              uses: ["Separation", "Lightning", "Opposition", "The corner of an eye"],
              tip: "Open the V wide enough that someone at the back of the hall sees it.",
              sprite: .handKartarimukha),
        Hasta(id: "mayura", number: 5, name: "Mayura", meaning: "Peacock",
              shape: HastaShape(thumb: .any, index: .straight, middle: .straight, ring: .folded, little: .straight,
                                touches: [(.thumb, .ring)]),
              tracking: .live,
              steps: ["Bend your ring finger towards your thumb.", "Touch the tips of the ring finger and thumb.", "Keep the other fingers straight and a little apart."],
              uses: ["A peacock's neck", "A creeper", "Applying a tilak", "A bird"],
              tip: "The other three fingers make the peacock's crest. Let them lift."),
        Hasta(id: "ardhachandra", number: 6, name: "Ardhachandra", meaning: "Half Moon",
              shape: HastaShape(thumb: .out, index: .straight, middle: .straight, ring: .straight, little: .straight, together: true),
              tracking: .live,
              steps: ["Start from Pataka.", "Stretch your thumb out, away from the fingers.", "The curve from thumb to index is the half moon."],
              uses: ["The eighth-day moon", "Holding someone by the neck", "Meditation", "A spear"],
              tip: "Open the thumb fully. A wide crescent reads beautifully."),
        Hasta(id: "arala", number: 7, name: "Arala", meaning: "Bent",
              shape: HastaShape(thumb: .out, index: .curved, middle: .straight, ring: .straight, little: .straight),
              tracking: .experimental,
              steps: ["Start from Pataka.", "Curve your index finger forward, like a bow.", "Stretch your thumb out to the side.", "The other fingers stay straight."],
              uses: ["Drinking poison or nectar", "A strong wind", "Blessing"],
              tip: "A soft curve in the index finger, not a full fold."),
        Hasta(id: "shukatunda", number: 8, name: "Shukatunda", meaning: "Parrot's Beak",
              shape: HastaShape(thumb: .alongside, index: .folded, middle: .straight, ring: .folded, little: .straight),
              tracking: .experimental,
              steps: ["Start from Arala.", "Bend your ring finger down to match your index.", "Bring your thumb in beside your palm."],
              uses: ["Shooting an arrow", "A spear", "Remembering the past", "Something mystic"],
              tip: "Index and ring fold together. They make the parrot's beak."),
        Hasta(id: "mushti", number: 9, name: "Mushti", meaning: "Fist",
              shape: HastaShape(thumb: .across, index: .curled, middle: .curled, ring: .curled, little: .curled),
              tracking: .live,
              steps: ["Curl all four fingers into your palm.", "Fold your thumb over them."],
              uses: ["Steadiness", "Holding hair", "Grasping", "Wrestling"],
              tip: "A firm fist with the thumb outside, never tucked inside."),
        Hasta(id: "shikhara", number: 10, name: "Shikhara", meaning: "Peak",
              shape: HastaShape(thumb: .up, index: .curled, middle: .curled, ring: .curled, little: .curled),
              tracking: .live,
              steps: ["Curl all four fingers into a fist.", "Raise your thumb straight up."],
              uses: ["Manmatha, god of love", "A bow", "A pillar", "Silence", "A husband"],
              tip: "Lift the thumb tall, like the peak of a temple tower.",
              sprite: .handShikhara),
        Hasta(id: "kapitta", number: 11, name: "Kapitha", meaning: "Wood Apple",
              shape: HastaShape(thumb: .across, index: .curled, middle: .curled, ring: .curled, little: .curled,
                                touches: [(.thumb, .index)]),
              tracking: .experimental,
              steps: ["Start from Shikhara.", "Fold your index finger over the tip of your thumb."],
              uses: ["Lakshmi", "Saraswati", "Holding cymbals", "Milking a cow"],
              tip: "The index finger presses gently on the thumb tip."),
        Hasta(id: "katakamukha", number: 12, name: "Katakamukha 1", meaning: "Opening in a Bracelet",
              shape: HastaShape(thumb: .any, index: .folded, middle: .folded, ring: .straight, little: .straight,
                                touches: [(.thumb, .index), (.thumb, .middle)]),
              tracking: .live,
              steps: ["Bring your index and middle fingertips to meet your thumb.", "Lift your ring and little fingers."],
              uses: ["Picking flowers", "Holding a garland", "Drawing a bow", "Speaking"],
              tip: "The three fingertips form a small opening, like a bracelet.",
              sprite: .handPinch),
        Hasta(id: "katakamukha2", number: 13, name: "Katakamukha 2", meaning: "Opening in a Bracelet",
              shape: HastaShape(thumb: .any, index: .folded, middle: .folded, ring: .straight, little: .straight,
                                touches: [(.thumb, .index), (.thumb, .middle)]),
              tracking: .live,
              steps: ["Bring your index and middle fingertips to meet your thumb.", "Stretch your ring and little fingers out."],
              uses: ["Picking flowers", "Holding a garland", "Drawing a bow", "Speaking"],
              tip: "The three fingertips form a small opening, like a bracelet."),
        Hasta(id: "katakamukha3", number: 14, name: "Katakamukha 3", meaning: "Opening in a Bracelet",
              shape: HastaShape(thumb: .any, index: .folded, middle: .folded, ring: .curled, little: .curled,
                                touches: [(.thumb, .index), (.thumb, .middle)]),
              tracking: .experimental,
              steps: ["Bring your index and middle fingertips to meet your thumb.", "Curl your ring and little fingers into your palm."],
              uses: ["Picking flowers", "Holding a garland", "Drawing a bow", "Speaking"],
              tip: "The three fingertips form a small opening, like a bracelet."),
        Hasta(id: "suchi", number: 15, name: "Suchi", meaning: "Needle",
              shape: HastaShape(thumb: .across, index: .straight, middle: .curled, ring: .curled, little: .curled),
              tracking: .live,
              steps: ["Make a fist.", "Raise your index finger straight."],
              uses: ["The number one", "The world", "Brahman", "Pointing", "A circle when moved"],
              tip: "One clear, straight index finger. The rest stay tucked.",
              sprite: .handSuchi),
        Hasta(id: "chandrakala", number: 16, name: "Chandrakala", meaning: "Digit of the Moon",
              shape: HastaShape(thumb: .out, index: .straight, middle: .curled, ring: .curled, little: .curled),
              tracking: .live,
              steps: ["Start from Suchi.", "Release your thumb out, away from the index finger."],
              uses: ["The crescent moon", "Lord Shiva's crown", "A face"],
              tip: "Thumb and index make a wide L, the thin crescent moon."),
        Hasta(id: "padmakosha", number: 17, name: "Padmakosha", meaning: "Lotus Bud",
              shape: HastaShape(spread: true),
              tracking: .experimental,
              steps: ["Spread your fingers apart.", "Curve every finger, as if holding a ball.", "Keep the palm hollow."],
              uses: ["A lotus bud", "A fruit", "A ball", "A bell"],
              tip: "Imagine holding a round fruit from below."),
        Hasta(id: "sarpashirsha", number: 18, name: "Sarpashirsha", meaning: "Snake's Head",
              shape: HastaShape(thumb: .alongside, index: .curved, middle: .curved, ring: .curved, little: .curved, together: true),
              tracking: .experimental,
              steps: ["Start from Pataka.", "Bend the fingertips forward slightly, keeping them together."],
              uses: ["A snake", "Sprinkling water", "Patting an elephant"],
              tip: "A gentle hood, not a fist. The fingers stay joined."),
        Hasta(id: "mrigashirsha", number: 19, name: "Mrigashirsha", meaning: "Deer's Head",
              shape: HastaShape(thumb: .out, index: .folded, middle: .folded, ring: .folded, little: .straight),
              tracking: .live,
              steps: ["Fold your index, middle and ring fingers.", "Raise your thumb and little finger."],
              uses: ["A deer", "A forest", "Women", "The cheek"],
              tip: "Thumb and little finger point up like a deer's ears."),
        Hasta(id: "simhamukha", number: 20, name: "Simhamukha", meaning: "Lion's Face",
              shape: HastaShape(thumb: .any, index: .straight, middle: .folded, ring: .folded, little: .straight,
                                touches: [(.thumb, .middle), (.thumb, .ring)]),
              tracking: .live,
              steps: ["Touch your middle and ring fingertips to your thumb.", "Keep your index and little fingers straight."],
              uses: ["A lion", "An elephant", "A lotus garland", "A hare"],
              tip: "The lion's face looks straight ahead. Keep the two outer fingers tall.",
              sprite: .handSimhamukha),
        Hasta(id: "kangula", number: 21, name: "Kangula", meaning: "Bell",
              shape: HastaShape(thumb: .any, index: .bent, middle: .open, ring: .open, little: .open),
              tracking: .experimental,
              steps: ["Bend your index finger in, as far as is comfortable.", "Let the other fingers open out, relaxed."],
              uses: ["A bell", "A coconut", "A small fruit", "A lily"],
              tip: "Only the index finger curls. The others stay easy and open."),
        Hasta(id: "alapadma", number: 22, name: "Alapadma", meaning: "Full-Blown Lotus",
              shape: HastaShape(fanned: true),
              tracking: .live,
              steps: ["Spread all five fingers wide.", "Turn them slightly, like opening petals."],
              uses: ["A full-blown lotus", "The full moon", "Beauty", "A village"],
              tip: "Let every finger have its own space, like petals in full bloom."),
        Hasta(id: "chatura", number: 23, name: "Chatura", meaning: "Four",
              shape: HastaShape(thumb: .across, index: .straight, middle: .straight, ring: .straight, little: .straight,
                                apart: [(.ring, .little)]),
              tracking: .experimental,
              steps: ["Hold four fingers straight.", "Bring your thumb to the base of your middle finger.", "Let the little finger stand a little apart."],
              uses: ["Musk", "A little", "Gold", "Cleverness"],
              tip: "Thumb tucked to the middle finger's base. Little finger free."),
        Hasta(id: "bhramara", number: 24, name: "Bhramara", meaning: "Bee",
              shape: HastaShape(thumb: .any, index: .curled, middle: .folded, ring: .straight, little: .straight,
                                touches: [(.thumb, .middle)]),
              tracking: .live,
              steps: ["Touch your middle fingertip to your thumb.", "Curl your index finger down.", "Keep ring and little fingers up."],
              uses: ["A bee", "A parrot", "Yoga", "Silence"],
              tip: "The index finger tucks in like a bee's folded wing."),
        Hasta(id: "hamsasya", number: 25, name: "Hamsasya", meaning: "Swan's Beak",
              shape: HastaShape(thumb: .any, index: .folded, middle: .straight, ring: .straight, little: .straight,
                                touches: [(.thumb, .index)]),
              tracking: .live,
              steps: ["Touch your index fingertip to your thumb tip.", "Spread the other three fingers up."],
              uses: ["Tying the sacred thread", "Certainty", "Painting", "Pearls"],
              tip: "A light, round touch between index and thumb. Keep it soft.",
              sprite: .handHamsasya),
        Hasta(id: "hamsapaksha", number: 26, name: "Hamsapaksha", meaning: "Swan's Wing",
              shape: HastaShape(thumb: .alongside, index: .straight, middle: .straight, ring: .straight, little: .straight,
                                apart: [(.ring, .little)]),
              tracking: .experimental,
              steps: ["Start from Sarpashirsha.", "Stretch your little finger out, away from the others."],
              uses: ["The number six", "Building a bridge", "Nail marks", "Covering"],
              tip: "The little finger opens like the tip of a wing."),
        Hasta(id: "sandamsha", number: 27, name: "Sandamsha", meaning: "Tongs",
              shape: HastaShape(thumb: .any, index: .open, middle: .open, ring: .open, little: .open,
                                apart: [(.thumb, .index)], together: true),
              tracking: .experimental,
              steps: ["Open your fingers wide.", "Close the fingertips onto your thumb, like tongs picking something up.", "Open and close, three rounds."],
              uses: ["Tongs", "Offering", "Fear", "Worship"],
              tip: "Open wide, then close softly. Three rounds.",
              stages: [HastaStage(label: "Open", hastaID: "padmakosha", cue: "Open your fingers wide.",
                                  shape: HastaShape(spread: true)),
                       HastaStage(label: "Close", hastaID: "mukula", cue: "Now close. Bring all your fingertips together onto your thumb.",
                                  shape: HastaShape(gathered: true))]),
        Hasta(id: "mukula", number: 28, name: "Mukula", meaning: "Bud",
              shape: HastaShape(gathered: true),
              tracking: .live,
              steps: ["Bring all five fingertips together to one point."],
              uses: ["A water lily", "Eating", "The navel", "A plantain flower"],
              tip: "All five tips meet, like a closed bud."),
        Hasta(id: "tamrachuda", number: 29, name: "Tamrachuda", meaning: "Rooster",
              shape: HastaShape(thumb: .any, index: .curved, middle: .curled, ring: .curled, little: .curled,
                                touches: [(.thumb, .middle)]),
              tracking: .experimental,
              steps: ["Start from Mukula.", "Raise your index finger and bend it like a hook."],
              uses: ["A rooster", "A crane", "A camel", "Writing"],
              tip: "The hooked index finger is the rooster's comb."),
        Hasta(id: "trishula", number: 30, name: "Trishula", meaning: "Trident",
              shape: HastaShape(thumb: .any, index: .straight, middle: .straight, ring: .straight, little: .folded,
                                touches: [(.thumb, .little)]),
              tracking: .live,
              steps: ["Touch your little fingertip to your thumb.", "Raise the other three fingers, a little apart."],
              uses: ["Lord Shiva's trident", "The number three", "The bilva leaf"],
              tip: "Three tall prongs. Let them stand evenly."),
    ]

    static func byID(_ id: String) -> Hasta? { all.first { $0.id == id } ?? everything.first { $0.id == id } }
    static var pataka: Hasta { all[0] }
}
