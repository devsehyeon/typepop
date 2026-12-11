import AppKit
import SwiftUI

/// 스타일 고르기 버튼: 그 스타일로 그린 "팡" 글자와 이름.
struct StyleCard: View {
    let title: String
    let image: NSImage
    let selected: Bool
    var pixelated = false
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(nsImage: image)
                    .interpolation(pixelated ? .none : .high)
                    .frame(height: 40)
                Text(title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.primary : Color.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.primary.opacity(selected ? 0.08 : (hovering ? 0.05 : 0.02)))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityLabel("\(title) style")
    }
}
