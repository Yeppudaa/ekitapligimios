import SwiftUI
import EkitapligimCore

/// Six equally sized destinations spanning the available safe-area width.
@MainActor
struct PrimaryTabBar: View {
    @Binding var selection: AppTab
    var profileBadgeCount: Int = 0

    var body: some View {
        GeometryReader { proxy in
            let tabWidth = proxy.size.width / CGFloat(AppTab.allCases.count)
            HStack(spacing: 0) {
                ForEach(AppTab.allCases) { tab in
                    tabButton(tab)
                        .frame(width: tabWidth, height: 60)
                }
            }
        }
        .frame(height: 60)
        .background {
            Rectangle()
                .fill(Color(red: 251 / 255, green: 254 / 255, blue: 254 / 255))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color(red: 226 / 255, green: 232 / 255, blue: 234 / 255))
                        .frame(height: 1)
                }
                .ignoresSafeArea(.container, edges: .bottom)
        }
    }

    private func tabButton(_ tab: AppTab) -> some View {
        let isSelected = selection == tab
        let accessibilityTitle = tab == .profile && profileBadgeCount > 0
            ? "\(tab.title), \(L10n.unreadCountAccessibility(profileBadgeCount))"
            : tab.title
        return Button {
            selection = tab
        } label: {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.systemImage)
                        .font(.system(size: 18, weight: isSelected ? .semibold : .regular))
                        .accessibilityHidden(true)
                    if tab == .profile, profileBadgeCount > 0 {
                        Text(profileBadgeCount > 9 ? "9+" : "\(profileBadgeCount)")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 2)
                            .background(EKitapligimPalette.amber, in: Capsule())
                            .offset(x: 8, y: -6)
                    }
                }
                Text(tab.title)
                    .font(.system(size: 10, weight: isSelected ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(isSelected ? EKitapligimPalette.teal : EKitapligimPalette.muted)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, 4)
            .background(
                isSelected ? EKitapligimPalette.tealSoft.opacity(0.65) : Color.clear,
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .frame(maxWidth: .infinity, minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(tab.accessibilityIdentifier)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

extension AppTab: Identifiable {
    var id: Self { self }
}
