import AppKit
import SwiftUI

final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, symbol: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(invoke), keyEquivalent: "")
        target = self
        image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func invoke() { handler() }
}

/// Menu-style row button, matching the look of macOS menu items.
struct MenuActionButton: View {
    let title: String
    let symbol: String
    var isProminent: Bool = false
    /// Set for a row that opens another screen rather than acting directly -
    /// the ">" macOS uses for "there's more over here", e.g. System Settings.
    var showsDisclosure: Bool = false
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .frame(width: 16)
                Text(title)
                    .fontWeight(isProminent ? .semibold : .regular)
                Spacer(minLength: 0)
                if showsDisclosure {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(background)
            }
            .foregroundStyle(isProminent && isHovering ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }

    private var background: Color {
        if isHovering {
            return isProminent ? Color.accentColor : Color.primary.opacity(0.08)
        }
        return isProminent ? Color.accentColor.opacity(0.12) : .clear
    }
}
