import SwiftUI

/// The Settings window: a sidebar with the panes, and the selected pane next to it.
struct SettingsView: View {
    enum Pane: String, CaseIterable, Identifiable {
        case general = "General"
        case about = "About"

        var id: Self { self }
        var symbol: String { self == .general ? "gearshape.fill" : "info" }
        var color: Color { self == .general ? .gray : .blue }
    }

    @State var pane = Pane.general
    @State var launchAtLogin: Bool
    /// Turns Launch at Login on or off, and returns the state that results.
    let setLaunchAtLogin: (Bool) -> Bool
    /// The app applies the working hours again after each change.
    let onScheduleChange: () -> Void
    /// Tells if the sudoers rule is installed.
    let sudoersRuleInstalled: () -> Bool
    /// Shows the administrator prompt and removes the sudoers rule.
    let removeSudoersRule: () -> Void
    @State private var ruleInstalled = false

    @AppStorage("scheduleEnabled") private var scheduleEnabled = false
    @AppStorage("startMinutes") private var startMinutes = 9 * 60
    @AppStorage("endMinutes") private var endMinutes = 17 * 60
    @AppStorage("weekdaysOnly") private var weekdaysOnly = true

    var body: some View {
        HStack(spacing: 0) {
            List(Pane.allCases, selection: Binding(get: { pane }, set: { pane = $0 ?? pane })) { pane in
                Label {
                    Text(pane.rawValue)
                } icon: {
                    // A white symbol on a colored tile, as in System Settings.
                    Image(systemName: pane.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(pane.color.gradient, in: RoundedRectangle(cornerRadius: 5))
                }
            }
            .listStyle(.sidebar)
            .padding(.top, 36)
            .frame(width: 190)
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                Text(pane.rawValue)
                    .font(.headline)
                    .padding(.horizontal, 20)
                    .frame(height: 52)
                if pane == .general { general } else { about }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        // The content fills the window, also below the title bar.
        .frame(minWidth: 660, maxWidth: 660, minHeight: 560, maxHeight: .infinity)
        .ignoresSafeArea()
    }

    /// The app icon and the app name, as a centered heading.
    private func appHeading(iconSize: CGFloat) -> some View {
        VStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: iconSize, height: iconSize)
            Text("Owly")
                .font(.title.bold())
        }
        .frame(maxWidth: .infinity)
    }

    private var general: some View {
        VStack(spacing: 0) {
            appHeading(iconSize: 64)
            generalForm
        }
    }

    private var generalForm: some View {
        Form {
            Section("Startup") {
                Toggle(isOn: Binding(get: { launchAtLogin }, set: { launchAtLogin = setLaunchAtLogin($0) })) {
                    Text("Launch at Login")
                    Text("Start Owly when you log in to your Mac.")
                }
            }
            Section("Working Hours") {
                Toggle(isOn: $scheduleEnabled) {
                    Text("Stay Awake During Working Hours")
                    Text("Owly turns on at the start time and off at the end time.")
                }
                Group {
                    DatePicker("Start", selection: time($startMinutes), displayedComponents: .hourAndMinute)
                    DatePicker("End", selection: time($endMinutes), displayedComponents: .hourAndMinute)
                    Toggle(isOn: $weekdaysOnly) {
                        Text("Weekdays Only")
                        Text("Monday to Friday.")
                    }
                }
                .disabled(!scheduleEnabled)
            }
        }
        .formStyle(.grouped)
        .onChange(of: [scheduleEnabled ? 1 : 0, startMinutes, endMinutes, weekdaysOnly ? 1 : 0]) { _ in
            onScheduleChange()
        }
    }

    private var about: some View {
        VStack(spacing: 6) {
            appHeading(iconSize: 72)
            Text("Version \(Bundle.main.infoDictionary!["CFBundleShortVersionString"] as! String)")
                .foregroundStyle(.secondary)
            Text(
                "Owly keeps your system awake."
                    + "\n\nYou can lock the screen or close the lid, and your tasks continue to run."
                    + " The screen saver and the automatic lock work as usual."
                    + "\n\nClick the owl in the menu bar to turn this on or off."
                    + " Owly can also do this at the start and the end of your working hours."
            )
            .multilineTextAlignment(.center)
            .padding(.top, 12)
            sudoersNote
                .padding(.top, 14)
            Text("[Owl image by lluccia](https://openclipart.org/detail/270662/owl), Openclipart (CC0 1.0)")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.top, 12)
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { ruleInstalled = sudoersRuleInstalled() }
    }

    /// The warning about the sudoers rule, and the two ways to remove the rule.
    private var sudoersNote: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label {
                        Text("Sudoers Rule")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.yellow)
                    }
                    .font(.headline)
                    Text(ruleInstalled ? "Installed" : "Not installed")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Remove…") {
                        removeSudoersRule()
                        ruleInstalled = sudoersRuleInstalled()
                    }
                    .disabled(!ruleInstalled)
                }
                Text(
                    "The first time that you turn Owly on, it installs a sudoers rule with your administrator"
                        + " password. With this rule, each program of your user account can turn system sleep off"
                        + " or on without a password. The rule permits no other commands."
                )
                Text(
                    "To remove the rule, click Remove or run this command in Terminal."
                        + " Owly installs the rule again the next time that you turn it on."
                )
                Text("sudo rm /etc/sudoers.d/nosleep")
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
            }
            .font(.callout)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
        }
    }

    /// The settings store a time as minutes after midnight. The date picker needs a date.
    private func time(_ minutes: Binding<Int>) -> Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: minutes.wrappedValue / 60, minute: minutes.wrappedValue % 60, second: 0,
                    of: Date())!
            },
            set: {
                let parts = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minutes.wrappedValue = parts.hour! * 60 + parts.minute!
            })
    }
}
