/// A small pixel animal that stands for one job of an AI agent.
public enum Pet: String, CaseIterable, Sendable {
    case cat, frog, chick, robot, rabbit

    public enum Pose: Sendable { case leftStep, rightStep, asleep }

    public static let columns = 14, rows = 12

    /// One color per character, nil where nothing is drawn.
    public func pixels(_ pose: Pose) -> [[RGB?]] {
        drawing.enumerated().map { row, line in
            line.map { character in
                switch character {
                case "1" where pose == .rightStep && row == Self.rows - 1, "2" where pose == .leftStep && row == Self.rows - 1: nil
                case "1", "2": colors["l"] ?? colors["#"]
                // Closed eyes are only a line.
                case "E" where pose == .asleep: colors["c"] ?? colors["#"]
                case "E", "e": colors["e"] ?? RGB(0.1, 0.08, 0.12)
                default: colors[character]
                }
            }
        }
    }

    /// `#` body, `E` and `e` the upper and lower half of an eye, `1` and `2` the feet. The rest are the pet's own colors.
    private var drawing: [String] {
        switch self {
        case .cat: [
            "..#......#....",
            "..##....##....",
            "..########....",
            "..########..#.",
            "..#E####E#..#.",
            "..#e####e#..#.",
            "..##wppw##.##.",
            "..##########..",
            "..##o####o##..",
            "..##########..",
            "...1.2..1.2...",
            "...1.2..1.2..."]
        case .frog: [
            "..##....##....",
            ".#wE#..#wE#...",
            ".#we####we#...",
            ".##########...",
            "############..",
            "#o########o#..",
            "##oooooooo##..",
            "############..",
            ".##wwwwww##...",
            ".##wwwwww##...",
            "..11....22....",
            ".111....222..."]
        case .chick: [
            "......##......",
            "....######....",
            "...########...",
            "...#E####E#...",
            "...#e#yy#e#...",
            "...###yy###...",
            ".############.",
            ".#o########o#.",
            "..#o######o#..",
            "...########...",
            "....1....2....",
            "....1....2...."]
        case .robot: [
            "......yy......",
            "......oo......",
            "..##########..",
            "..#dddddddd#..",
            "..#dEddddEd#..",
            "..#dedddded#..",
            "..#dddddddd#..",
            "..##########..",
            ".o.########.o.",
            ".o.########.o.",
            "...11....22...",
            "...11....22..."]
        case .rabbit: [
            "...##...##....",
            "...#p...p#....",
            "...#p...p#....",
            "...##...##....",
            "..#########...",
            "..#E#####E#...",
            "..#e##p##e#...",
            "..#########...",
            "..#########.#.",
            "..###########.",
            "...1.2.1.2....",
            "...1.2.1.2...."]
        }
    }

    private var colors: [Character: RGB] {
        let white = RGB(1, 0.97, 0.92), pink = RGB(1, 0.6, 0.65)
        return switch self {
        case .cat: ["#": RGB(1, 0.66, 0.32), "o": RGB(0.88, 0.48, 0.18), "w": white, "p": pink]
        case .frog: ["#": RGB(0.45, 0.82, 0.42), "o": RGB(0.22, 0.52, 0.28), "w": white, "l": RGB(0.35, 0.7, 0.35)]
        case .chick: ["#": RGB(1, 0.86, 0.35), "o": RGB(0.93, 0.68, 0.2), "y": RGB(1, 0.52, 0.2), "l": RGB(1, 0.52, 0.2)]
        case .robot: ["#": RGB(0.6, 0.72, 0.9), "o": RGB(0.42, 0.52, 0.72), "d": RGB(0.13, 0.17, 0.28), "c": RGB(0.13, 0.17, 0.28),
                      "e": RGB(0.4, 0.95, 1), "y": RGB(1, 0.75, 0.3), "l": RGB(0.42, 0.52, 0.72)]
        case .rabbit: ["#": white, "p": pink, "l": RGB(0.86, 0.82, 0.8)]
        }
    }
}

/// Remembers which pet belongs to which job, so a pet never changes while its job lives.
public struct PetHouse: Equatable, Sendable {
    private var homes: [String: Pet] = [:]

    public init() {}

    public subscript(id: String) -> Pet { homes[id] ?? .cat }

    /// New jobs get a pet that no other job has, while there are enough.
    public mutating func update(_ ids: [String]) {
        homes = homes.filter { ids.contains($0.key) }
        for id in ids where homes[id] == nil {
            let counts = Dictionary(homes.values.map { ($0, 1) }, uniquingKeysWith: +)
            homes[id] = Pet.allCases.min { counts[$0, default: 0] < counts[$1, default: 0] }
        }
    }
}
