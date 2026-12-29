import QuickLookThumbnailing
import SwiftUI

/// A small preview of a file, or its icon until there is one.
struct FileThumbnail: View {
    let file: URL
    let size: CGSize
    var fills = false
    @State private var thumbnail: NSImage?

    var body: some View {
        Image(nsImage: thumbnail ?? NSWorkspace.shared.icon(forFile: file.path))
            .resizable()
            .aspectRatio(contentMode: fills && thumbnail != nil ? .fill : .fit)
            .frame(width: size.width, height: size.height)
            .clipShape(.rect(cornerRadius: fills ? 8 : 6, style: .continuous))
            .task(id: file) {
                let request = QLThumbnailGenerator.Request(fileAt: file, size: size, scale: 2, representationTypes: .thumbnail)
                thumbnail = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).nsImage
            }
    }
}
