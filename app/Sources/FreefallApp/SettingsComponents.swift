import SwiftUI

/// Neutral surfaces used only by Settings; the companion keeps its own palette.
enum SettingsAppearance {
    static let background = Color(red: 0.094, green: 0.094, blue: 0.094)
    static let sidebar = Color(red: 0.130, green: 0.134, blue: 0.130)
    static let raised = Color(red: 0.160, green: 0.160, blue: 0.156)
    static let selected = Color(white: 0.195)
    static let separator = Color(white: 0.19)
    static let secondary = Color(white: 0.65)
}

struct SettingsSidebar: View {
    @Binding var selection: SettingsView.Pane?
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    sidebarGroup("Application", items: [.general, .voice, .models, .shortcuts])
                    sidebarGroup("Data and privacy", items: [.safety, .privacy])
                }
            }
            .scrollIndicators(.hidden)
            .padding(.top, 84)
        }
        .foregroundStyle(Color(white: 0.94))
        .frame(width: 244)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(SettingsAppearance.sidebar)
        .overlay(alignment: .trailing) {
            Rectangle().fill(Color.white.opacity(0.045)).frame(width: 1)
        }
    }

    private func sidebarGroup(_ title: String, items: [SettingsView.Pane]) -> some View {
        let visible = items
        return VStack(alignment: .leading, spacing: 2) {
            if !visible.isEmpty {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(white: 0.55))
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                ForEach(visible) { item in
                        Button { selection = item } label: {
                            Label {
                                Text(item.rawValue)
                            } icon: {
                                Image(systemName: item.icon.0).frame(width: 20)
                            }
                             .font(.system(size: 14))
                             .foregroundStyle(Color(white: 0.94))
                             .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                             .padding(.horizontal, 10)
                             .background(selection == item ? SettingsAppearance.selected : .clear,
                                         in: RoundedRectangle(cornerRadius: 9))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection == item ? .isSelected : [])
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 30)
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !title.isEmpty {
                Text(title).font(.system(size: 14, weight: .medium))
                    .padding(.bottom, 18)
            }
            Rectangle().fill(SettingsAppearance.separator).frame(height: 1)
            VStack(alignment: .leading, spacing: 8) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.bottom, 52)
    }
}

struct SettingsRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder var control: Control
    var body: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) {
                    copy.frame(maxWidth: .infinity, alignment: .leading)
                    control
                }
                VStack(alignment: .leading, spacing: 16) {
                    copy
                    control.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(.vertical, 20)
            .frame(minHeight: 56)
            Rectangle().fill(SettingsAppearance.separator).frame(height: 1)
        }
    }

    private var copy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 14))
            if let detail {
                Text(detail).font(.system(size: 13)).foregroundStyle(SettingsAppearance.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Matches the shared OpenCode settings row for controls expressed as
/// LabeledContent, including existing provider and shortcut controls.
struct SettingsLabeledContentStyle: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 16) {
                    configuration.label
                        .font(.system(size: 13, weight: .medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    configuration.content
                }
                VStack(alignment: .leading, spacing: 16) {
                    configuration.label.font(.system(size: 13, weight: .medium))
                    configuration.content.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .padding(.vertical, 20)
            Rectangle().fill(SettingsAppearance.separator).frame(height: 1)
        }
    }
}

struct SettingsToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .labelsHidden()
                    .toggleStyle(.switch)
            }
            .padding(.vertical, 20)
            Rectangle().fill(SettingsAppearance.separator).frame(height: 1)
        }
    }
}

struct MenuBarRow: View {
    let title: String
    let icon: String
    var shortcut: String? = nil
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon).frame(width: 20)
                Text(title)
                Spacer()
                if let shortcut { Text(shortcut).foregroundStyle(.secondary) }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10).frame(height: 34)
            .background(hovering ? Color.primary.opacity(0.08) : .clear,
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct SettingsPickerPopover<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    @State private var open = false
    @State private var search = ""

    var body: some View {
        Button {
            search = ""
            open = true
        } label: {
            HStack(spacing: 8) {
                Text(options.first(where: { $0.value == selection })?.title ?? title).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
            }
        }
        .buttonStyle(OutlinedButton())
        .accessibilityLabel(title)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(spacing: 6) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search", text: $search).textFieldStyle(.plain)
                }.padding(10)
                Divider()
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(options.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }, id: \.value) { option in
                            MenuBarRow(title: option.title, icon: selection == option.value ? "checkmark" : "circle.fill") {
                                selection = option.value
                                open = false
                            }
                        }
                    }
                }.frame(maxHeight: 280)
            }
            .padding(8).frame(width: 300)
        }
    }
}

struct OutlinedButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.primary.opacity(configuration.isPressed ? 0.09 : 0.025),
                        in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .strokeBorder(Color.primary.opacity(0.13), lineWidth: 1))
            .opacity(isEnabled ? 1 : 0.4)
    }
}

struct SettingsTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .font(.system(size: 14))
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.primary.opacity(0.20), lineWidth: 1))
    }
}

struct SettingsSegments<Value: Hashable>: View {
    let title: String
    let options: [(value: Value, title: String)]
    @Binding var selection: Value
    var disabled: (Value) -> Bool = { _ in false }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(options, id: \.value) { option in
                Button { selection = option.value } label: {
                    Text(option.title)
                        .font(.system(size: 12, weight: selection == option.value ? .medium : .regular))
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if selection == option.value {
                                RoundedRectangle(cornerRadius: 9)
                                    .fill(Color.primary.opacity(0.12))
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .disabled(disabled(option.value))
                .accessibilityAddTraits(selection == option.value ? .isSelected : [])
            }
        }
        .padding(5)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        .accessibilityLabel(title)
    }
}

