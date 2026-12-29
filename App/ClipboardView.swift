import IslandCore
import SwiftUI

struct ClipboardView: View {
    let model: IslandModel
    @Environment(\.islandAccent) private var tint
    @State private var search = ""
    @State private var filter = ClipboardHistory.Filter.all
    @State private var copied: ClipboardItem.ID?

    private var store: ClipboardStore { model.clipboard }

    var body: some View {
        let items = store.history.matching(search, filter)
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                SearchField(prompt: "ค้นหาคลิปบอร์ด…", text: $search, model: model)
                chip("ทั้งหมด", isOn: filter == .all) { filter = .all }
                chip("ปักหมุด", isOn: filter == .pinned) { filter = .pinned }
                chip("รูปภาพ", isOn: filter == .images) { filter = .images }
                Button { store.isPaused.toggle() } label: {
                    HStack(spacing: 4) {
                        SwitchMark(symbol: "pause.fill", isOn: store.isPaused, size: 20, font: .subheadline)
                        Text("หยุดจำ").font(.detail).fixedSize()
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 28)
                    .contentShape(.capsule)
                }
                .buttonStyle(.island)
                .help("ไม่จำสิ่งที่คัดลอกจนกว่าจะปิด")
                .accessibilityAddTraits(store.isPaused ? .isSelected : [])
                if !store.cleared.isEmpty {
                    chip("เลิกทำ", symbol: "arrow.uturn.backward", isOn: true) { store.undoClear() }.help("เอารายการที่เพิ่งล้างกลับมา")
                }
                chip("ล้าง", symbol: "trash", isOn: false) { store.clear() }.help("ล้างทุกรายการที่ไม่ได้ปักหมุด")
            }
            if store.access == .needsPermission { permission }
            ScrollView {
                LazyVStack(spacing: 8) { ForEach(items) { row($0) } }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .overlay {
                if items.isEmpty {
                    Text(search.isEmpty ? "สิ่งที่คัดลอกจะขึ้นที่นี่" : "ไม่พบรายการ")
                        .font(.detail)
                        .foregroundStyle(.description)
                }
            }
        }
        .onAppear { store.checkAccess() }
    }

    private var permission: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text("ตั้งให้ MyIsland วางจากแอปอื่นได้เสมอ เพื่อให้จำสิ่งที่คัดลอก").lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            Button("เปิด System Settings") {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard")!)
            }
            .buttonStyle(.island)
            .foregroundStyle(.signal(tint)).underline()
        }
        .font(.detail)
        .padding(.horizontal, 12)
        .frame(height: 30)
        .card(cornerRadius: 10)
    }

    private func chip(_ title: String, symbol: String? = nil, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).font(.subheadline) }
                Text(title).fixedSize()
            }
            .font(.detail)
            .foregroundStyle(isOn ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description))
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(tint.opacity(isOn ? Theme.chosenFill : 0), in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.island)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private func row(_ item: ClipboardItem) -> some View {
        HStack(spacing: 8) {
            Button {
                store.copy(item)
                copied = item.id
            } label: {
                HStack(spacing: 8) {
                    if case .image(let data) = item.content { ClipboardPicture(id: item.id, data: data) }
                    if case .files = item.content { Image(systemName: "doc").font(.headline.weight(.regular)).opacity(0.6) }
                    Text(item.title).font(.heading.weight(.regular)).lineLimit(1)
                    Spacer(minLength: 6)
                    Text(copied == item.id ? "คัดลอกแล้ว" : Self.age(item.date))
                        .font(.detail)
                        .foregroundStyle(copied == item.id ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description))
                }
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.island)
            .help("คลิกเพื่อคัดลอกอีกครั้ง")
            Button { store.togglePin(item) } label: {
                Image(systemName: item.isPinned ? "pin.fill" : "pin")
                    .font(.subheadline)
                    .foregroundStyle(item.isPinned ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description))
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.press)
            .accessibilityLabel(item.isPinned ? "เลิกปักหมุด" : "ปักหมุด")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .frame(height: 36)
        .card(cornerRadius: 10)
        .contextMenu { Button("ลบรายการนี้") { store.remove(item) } }
    }

    private static func age(_ date: Date) -> String {
        let minutes = Int(Date.now.timeIntervalSince(date) / 60)
        switch minutes {
        case ..<1: return "เมื่อกี้"
        case ..<60: return "\(minutes) นาที"
        case ..<1440: return "\(minutes / 60) ชม."
        default: return "\(minutes / 1440) วัน"
        }
    }
}

/// Decoded once and small, not each time the list is drawn.
private struct ClipboardPicture: View {
    let id: UUID
    let data: Data
    @State private var image: NSImage?

    var body: some View {
        Color.primary.opacity(0.08)
            .overlay { if let image { Image(nsImage: image).resizable().scaledToFill() } }
            .frame(width: 42, height: 26)
            .clipShape(.rect(cornerRadius: 5))
            .task(id: id) {
                let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 120] as CFDictionary
                guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                      let small = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return }
                image = NSImage(cgImage: small, size: .zero)
            }
    }
}
