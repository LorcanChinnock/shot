import ShotCore
import SwiftUI

struct SettingsSidebar: View {
    let navigation: SettingsNavigation
    let matching: Set<SettingsSection>?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            BackToLibraryRow()
                .padding(.bottom, 6)
            Spacer().frame(height: 6)
            ForEach(SettingsSection.allCases.filter { $0 != .about }) { section in
                row(section)
            }
            Spacer(minLength: 12)
            row(.about)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
        .focusSection()
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Settings sections"))
    }

    private func row(_ section: SettingsSection) -> some View {
        SettingsSidebarRow(
            section: section,
            selected: !navigation.isSearching && section == navigation.section,
            faded: matching.map { !$0.contains(section) } ?? false
        ) {
            navigation.open(section)
        }
    }
}

struct SettingsSearchField: View {
    let navigation: SettingsNavigation
    var focus: FocusState<Bool>.Binding
    let prompt: LocalizedStringResource
    var tip: LocalizedStringResource = "Search every setting by name or description (⌘F)"

    var body: some View {
        ThemeSearchField(prompt: prompt, text: Bindable(navigation).query, focus: focus, tip: tip)
            .onExitCommand {
                navigation.query = ""
                navigation.searchBlurRequest += 1
            }
    }
}

struct SettingsSectionTile: View {
    let section: SettingsSection
    let selected: Bool

    var body: some View {
        Image(systemName: section.symbol)
            .font(.scaled(13, weight: .medium))
            .foregroundStyle(selected ? AnyShapeStyle(Theme.ink) : AnyShapeStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink)))
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
    }
}

private struct SettingsSidebarRow: View {
    let section: SettingsSection
    let selected: Bool
    let faded: Bool
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                SettingsSectionTile(section: section, selected: selected)
                Text(section.title)
                    .font(.scaled(13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .modifier(SidebarRowBackground(selected: selected, hovering: hovering))
        }
        .buttonStyle(.halo)
        .opacity(faded ? (contrast == .increased ? 0.75 : 0.4) : 1)
        .onHover { hovering = $0 }
        .accessibilityLabel(Text(section.title))
        .accessibilityValue(faded ? Text("No matches") : Text(verbatim: ""))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct BackToLibraryRow: View {
    @State private var hovering = false

    var body: some View {
        Button {
            MainWindowNavigation.shared.openLibrary()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left")
                    .font(.scaled(12, weight: .semibold))
                    .accessibilityHidden(true)
                Text("Library")
                    .font(.scaled(13))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(ContrastAware(standard: Theme.secondaryText, increased: Theme.ink))
            .padding(.vertical, 5)
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .modifier(SidebarRowBackground(selected: false, hovering: hovering))
        }
        .buttonStyle(.halo)
        .onHover { hovering = $0 }
        .accessibilityLabel(Text("Back to Library"))
    }
}
