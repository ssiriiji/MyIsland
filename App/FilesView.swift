import IslandCore
import SwiftUI

/// Downloads on the left, screenshots and recordings on the right. Everything can be dragged out.
struct FilesView: View {
    let model: IslandModel
    @State private var search = ""

    var body: some View {
        let downloads = RecentFile.search(search, in: model.files.downloads)
        let captures = RecentFile.search(search, in: model.files.captures)
        VStack(spacing: 12) {
            SearchField(prompt: "ค้นหาไฟล์…", text: $search, model: model)
            HStack(alignment: .top, spacing: 12) {
                VStack(spacing: 8) {
                    header("ดาวน์โหลดล่าสุด", downloads.count)
                    list(isEmpty: downloads.isEmpty, model.files.isDenied ? "ให้สิทธิ์โฟลเดอร์ดาวน์โหลดใน System Settings > Privacy & Security > Files & Folders" : "ไม่มีไฟล์") {
                        LazyVStack(spacing: 8) { ForEach(downloads) { row($0) } }
                    }
                }
                VStack(spacing: 8) {
                    header("ภาพแคปและวิดีโอจอ", captures.count)
                    list(isEmpty: captures.isEmpty, "ไม่มีภาพแคป") {
                        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 3), spacing: 8) {
                            ForEach(captures) { capture($0) }
                        }
                    }
                }
            }
        }
        .task { await model.files.follow() }
    }

    private func header(_ title: String, _ count: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(count)").monospacedDigit()
        }
        .font(.detail)
        .foregroundStyle(.description)
    }

    private func list(isEmpty: Bool, _ message: String, @ViewBuilder content: () -> some View) -> some View {
        ScrollView(content: content)
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .overlay {
                if isEmpty {
                    Text(message).font(.detail).multilineTextAlignment(.center).foregroundStyle(.description)
                }
            }
    }

    private func row(_ file: RecentFile) -> some View {
        HStack(spacing: 8) {
            FileThumbnail(file: file.url, size: CGSize(width: 26, height: 26))
            VStack(alignment: .leading, spacing: 0) {
                Text(file.name).font(.heading).lineLimit(1).truncationMode(.middle)
                Text([file.bytes.map { Int64($0).formatted(.byteCount(style: .file)) }, Self.day(file.date)].compactMap(\.self).joined(separator: " · "))
                    .font(.detail).foregroundStyle(.description).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .frame(height: 42)
        .card()
        .contentShape(.rect)
        .modifier(FileActions(file: file, shelf: model.isShelfOn ? model.shelf : nil))
    }

    private func capture(_ file: RecentFile) -> some View {
        // As wide as its column, so the picture needs no box around it.
        FileThumbnail(file: file.url, size: CGSize(width: 98, height: 64), fills: true)
            .contentShape(.rect)
            .modifier(FileActions(file: file, shelf: model.isShelfOn ? model.shelf : nil))
    }

    private static func day(_ date: Date) -> String {
        let locale = Locale(identifier: "th_TH")
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(locale))
        if Calendar.current.isDateInToday(date) { return "วันนี้ \(time)" }
        if Calendar.current.isDateInYesterday(date) { return "เมื่อวาน \(time)" }
        return date.formatted(.dateTime.day().month(.abbreviated).locale(locale))
    }
}

/// Drag out, click to open, right-click for more.
private struct FileActions: ViewModifier {
    let file: RecentFile
    let shelf: ShelfStore?

    func body(content: Content) -> some View {
        content
            .onTapGesture { NSWorkspace.shared.open(file.url) }
            .keyboardControl { NSWorkspace.shared.open(file.url) }
            .onDrag { NSItemProvider(object: file.url as NSURL) }
            .contextMenu {
                Button("แสดงใน Finder") { NSWorkspace.shared.activateFileViewerSelecting([file.url]) }
                Button("คัดลอกตำแหน่งไฟล์") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(file.url.path, forType: .string)
                }
                if let shelf { Button("เพิ่มเข้าที่พักไฟล์") { shelf.add([file.url]) } }
            }
            .help(file.name)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(file.name)
            .accessibilityAddTraits(.isButton)
    }
}
