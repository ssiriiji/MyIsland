import SwiftUI

/// A search field that asks for the keyboard only once it is clicked.
struct SearchField: View {
    let prompt: String
    @Binding var text: String
    @Bindable var model: IslandModel
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.subheadline.weight(.medium)).foregroundStyle(.description)
            if model.isTyping {
                TextField(prompt, text: $text)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onExitCommand {
                        text = ""
                        model.isTyping = false
                    }
                    .task {
                        // The control that was here had the focus, which first moves on by itself.
                        if model.usesKeyboard { try? await Task.sleep(for: .milliseconds(60)) }
                        isFocused = true
                    }
                    // Tab moves on to the results.
                    .onChange(of: isFocused) { if !isFocused, model.usesKeyboard { model.isTyping = false } }
            } else {
                Text(text.isEmpty ? prompt : text)
                    .foregroundStyle(text.isEmpty ? AnyShapeStyle(.description) : AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .contentShape(.rect)
                    .keyboardControl { model.isTyping = true }
            }
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").opacity(0.5) }
                    .buttonStyle(.island)
                    .accessibilityLabel("ล้างคำค้นหา")
            }
        }
        .font(.heading.weight(.regular))
        .padding(.horizontal, 12)
        .frame(height: 28)
        .card(cornerRadius: 14)
        .contentShape(.rect)
        .onTapGesture { model.isTyping = true }
        .accessibilityAddTraits(.isSearchField)
        .onDisappear { model.isTyping = false }
    }
}
