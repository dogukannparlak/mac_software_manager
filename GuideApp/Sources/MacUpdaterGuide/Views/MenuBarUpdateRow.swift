import SwiftUI

/// One pending update. Selecting it opens the publisher's page - the menu
/// itself never installs anything.
struct MenuBarUpdateRow: View {
    @Environment(\.openURL) private var openURL

    let symbol: String
    let name: String
    let currentVersion: String
    let newVersion: String
    var link: URL?

    @State private var isHovering = false

    var body: some View {
        Group {
            if let link {
                Button { openURL(link) } label: { contents }
                    .buttonStyle(.plain)
                    .onHover { isHovering = $0 }
                    .help(link.absoluteString)
            } else {
                contents
                    .help(name)
            }
        }
        .padding(.horizontal, 6)
    }

    private var contents: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 16)

            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(.callout)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text("\(currentVersion)  →  \(newVersion)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if link != nil, isHovering {
                Image(systemName: "arrow.up.right")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovering ? Color.primary.opacity(0.08) : .clear)
        }
    }
}
