import IslandCore
import SwiftUI

struct ShelfView: View {
    let store: ShelfStore
    @Environment(\.islandAccent) private var tint

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Text("\(store.shelf.files.count)/\(Shelf.limit) รายการ")
                    .fixedSize()
                    .font(.detail)
                    .foregroundStyle(.description)
                Spacer()
                if !store.removed.isEmpty {
                    action("เลิกทำ", "arrow.uturn.backward", isMain: true) { store.undoRemoveAll() }
                        .help("เอาไฟล์ที่เพิ่งเอาออกกลับมา")
                }
                if !store.shelf.files.isEmpty {
                    action("เอาออกทั้งหมด", "xmark") { store.removeAll() }
                        .help("เอาออกจากที่พัก ไม่ลบไฟล์จริง")
                    action("AirDrop ทั้งหมด", "dot.radiowaves.left.and.right") { store.airDrop(store.available) }
                        .disabled(store.available.isEmpty)
                    action(store.isZipping ? "กำลังบีบอัด…" : "บีบอัด ZIP", "doc.zipper", isMain: true) { store.zip() }
                        .disabled(store.isZipping)
                        .help("สร้างไฟล์ ZIP ในโฟลเดอร์ดาวน์โหลด แล้วเพิ่มเข้าที่พัก")
                }
                // macOS doesn't tell apps which devices are near, so its own window does the choosing.
                action(store.shelf.files.isEmpty ? "เลือกไฟล์ส่ง AirDrop…" : "เลือกส่ง…", "folder") { store.chooseAndAirDrop() }
                    .help("เลือกไฟล์จากเครื่องแล้วส่งด้วย AirDrop")
            }
            .frame(height: 26)
            if let error = store.zipError {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red).accessibilityHidden(true)
                    Text(error).foregroundStyle(.signal(.red)).lineLimit(1)
                }
                .font(.detail)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(spacing: 8), GridItem()], spacing: 8) {
                    ForEach(store.shelf.files, id: \.self) { file in ShelfRow(file: file, isMissing: store.missing.contains(file)) { store.remove(file) } }
                }
                .padding(12)
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .overlay {
                if store.shelf.files.isEmpty {
                    Label("ลากไฟล์มาที่เกาะ ปล่อยฝั่งซ้ายเพื่อพักไว้ หรือฝั่งขวาเพื่อส่งด้วย AirDrop", systemImage: "tray.and.arrow.down")
                        .font(.detail)
                        .foregroundStyle(.description)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .strokeBorder(.primary.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    .allowsHitTesting(false)
            }
        }
    }

    private func action(_ title: String, _ symbol: String, isMain: Bool = false, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: symbol)
                .font(.detail)
                .fixedSize()
                .foregroundStyle(isMain ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.primary))
                .padding(.horizontal, 12)
                .frame(height: 26)
                .chosen(isMain, tint, cornerRadius: 13)
                .contentShape(.rect)
        }
        .buttonStyle(.island)
    }
}

private struct ShelfRow: View {
    let file: URL
    let isMissing: Bool
    let remove: () -> Void
    @State private var size: String?

    var body: some View {
        HStack(spacing: 8) {
            FileThumbnail(file: file, size: CGSize(width: 30, height: 30))
            VStack(alignment: .leading, spacing: 0) {
                Text(file.lastPathComponent).font(.heading).lineLimit(1).truncationMode(.middle)
                if isMissing {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
                        Text("ไม่พบไฟล์ อาจอยู่ในดิสก์ที่ถอดไป").foregroundStyle(.signal(.orange)).lineLimit(1)
                    }
                    .font(.detail)
                } else if let size { Text(size).font(.detail).foregroundStyle(.description) }
            }
            .opacity(isMissing ? 0.6 : 1)
            Spacer(minLength: 4)
            Button(action: remove) {
                Image(systemName: "trash")
                    .font(.subheadline)
                    .foregroundStyle(.description)
                    .frame(width: 24, height: 24)
                    .contentShape(.rect)
            }
            .buttonStyle(.press)
            .help("เอาออกจากที่พัก ไม่ลบไฟล์จริง")
            .accessibilityLabel("เอา \(file.lastPathComponent) ออก")
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
        .card()
        .contentShape(.rect)
        .onDrag { NSItemProvider(object: file as NSURL) }
        .help(file.lastPathComponent)
        .task(id: file) {
            // Folders have no size of their own.
            size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize.map { Int64($0).formatted(.byteCount(style: .file)) }
        }
    }
}

/// Shown while a file is dragged over the island. The half under the pointer takes it.
struct DropZones: View {
    let model: IslandModel
    @Environment(\.islandAccent) private var tint

    var body: some View {
        HStack(spacing: 12) {
            zone(.shelf, "พักไฟล์ไว้ที่นี่", "tray.and.arrow.down")
            zone(.airDrop, "ส่งด้วย AirDrop", "dot.radiowaves.left.and.right")
        }
        .padding(.horizontal, ExpandedLayout.margin)
        .padding(.top, ExpandedLayout.gap)
        .padding(.bottom, ExpandedLayout.margin)
    }

    private func zone(_ zone: DropZone, _ title: String, _ symbol: String) -> some View {
        let isOver = model.dropZone == zone
        return VStack(spacing: 8) {
            Image(systemName: symbol).font(.title)
            Text(title).font(.heading)
        }
        .foregroundStyle(isOver ? AnyShapeStyle(.signal(tint)) : AnyShapeStyle(.description))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(tint.opacity(isOver ? 0.14 : 0), in: .rect(cornerRadius: Theme.cardRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .strokeBorder(isOver ? AnyShapeStyle(tint) : AnyShapeStyle(.primary.opacity(0.25)), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
        }
    }
}
