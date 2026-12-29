/// The order of some items and which of them are hidden, kept in the settings as text such as "home,-media,files".
public struct Arrangement<Item: RawRepresentable & CaseIterable & Hashable>: Equatable where Item.RawValue == String {
    public private(set) var items: [Item] = []
    public private(set) var hidden: Set<Item> = []

    /// Skips what this version doesn't know, and puts what is new at the end.
    public init(stored: String = "") {
        for entry in stored.split(separator: ",") {
            let isHidden = entry.hasPrefix("-")
            guard let item = Item(rawValue: String(isHidden ? entry.dropFirst() : entry)), !items.contains(item) else { continue }
            items.append(item)
            if isHidden { hidden.insert(item) }
        }
        for item in Item.allCases where !items.contains(item) { items.append(item) }
    }

    public var stored: String { items.map { (hidden.contains($0) ? "-" : "") + $0.rawValue }.joined(separator: ",") }
    public var visible: [Item] { items.filter { !hidden.contains($0) } }

    public func shows(_ item: Item) -> Bool { !hidden.contains(item) }

    public mutating func set(_ item: Item, isShown: Bool) {
        if isShown { hidden.remove(item) } else { hidden.insert(item) }
    }

    /// Moves an item up (-1) or down (1). Does nothing at the ends.
    public mutating func move(_ item: Item, by step: Int) {
        guard let index = items.firstIndex(of: item), items.indices.contains(index + step) else { return }
        items.swapAt(index, index + step)
    }
}
