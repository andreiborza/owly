import AppKit
import SentrySwift
import ServiceManagement
import SwiftUI

let pmset = "/usr/bin/pmset"
let sudoersFile = "/private/etc/sudoers.d/nosleep"

func run(_ path: String, _ args: [String]) -> (status: Int32, output: String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = args
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    do { try process.run() } catch { return (-1, "") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    return (process.terminationStatus, String(decoding: data, as: UTF8.self))
}

func sleepDisabled() -> Bool {
    run(pmset, ["-g"]).output.range(of: #"SleepDisabled\s+1"#, options: .regularExpression) != nil
}

/// Runs pmset as root without a password prompt. Fails until the sudoers rule is installed.
func sudoPmset(_ value: String) -> Bool {
    run("/usr/bin/sudo", ["-n", pmset, "disablesleep", value]).status == 0
}

/// Shows the macOS administrator prompt and installs a sudoers rule
/// that permits only `pmset disablesleep 0` and `pmset disablesleep 1`.
func installSudoersRule() {
    let rule = "\(NSUserName()) ALL=(root) NOPASSWD: \(pmset) disablesleep 0, \(pmset) disablesleep 1"
    let shell = "f=$(mktemp) && echo '\(rule)' > $f && /usr/sbin/visudo -cf $f"
        + " && /usr/bin/install -m 0440 -o root -g wheel $f \(sudoersFile); rm -f $f"
    NSAppleScript(source: "do shell script \"\(shell)\" with administrator privileges")?
        .executeAndReturnError(nil)
}

/// Shows the macOS administrator prompt, permits sleep again, and removes the sudoers rule.
/// Sleep must be permitted first, because Owly cannot change it without the rule.
func removeSudoersRule() {
    let shell = "\(pmset) disablesleep 0; rm -f \(sudoersFile)"
    NSAppleScript(source: "do shell script \"\(shell)\" with administrator privileges")?
        .executeAndReturnError(nil)
}

func setSleepDisabled(_ on: Bool) {
    let value = on ? "1" : "0"
    if sudoPmset(value) { return }
    installSudoersRule()
    if !sudoPmset(value) { SentrySDK.capture(message: "pmset disablesleep \(value) failed") }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let defaults = UserDefaults.standard
    /// The time of the last working-hours start or end that the app applied.
    var lastApplied = Date.distantPast
    var settingsWindow: NSWindow?
    /// The state that the menu bar icon shows.
    var isOn = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        SentrySDK.start { options in
            options.dsn = "https://06c23ea851d275a130af696d441529bf@o447951.ingest.us.sentry.io/4512504220352512"
            options.enableUncaughtNSExceptionReporting = true
            options.tracesSampleRate = 1.0
        }
        defaults.register(defaults: [
            "scheduleEnabled": false,
            "startMinutes": 9 * 60,
            "endMinutes": 17 * 60,
            "weekdaysOnly": true,
        ])
        let button = statusItem.button!
        button.target = self
        button.action = #selector(clicked)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        Timer.scheduledTimer(
            timeInterval: 30, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        tick()
        blinkLater()
    }

    func applicationWillTerminate(_ notification: Notification) {
        _ = sudoPmset("0")
    }

    @objc func clicked() {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true {
            showMenu()
        } else {
            setSleepDisabled(!sleepDisabled())
            refreshIcon()
        }
    }

    func showMenu() {
        let menu = NSMenu()
        // The first item shows the current icon and its meaning. It has no action, so it is not clickable.
        refreshIcon()
        menu.addItem(withTitle: statusItem.button!.toolTip!, action: nil, keyEquivalent: "")
            .image = statusItem.button!.image
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc func showSettings() {
        let service = SMAppService.mainApp
        let view = SettingsView(
            launchAtLogin: service.status == .enabled,
            setLaunchAtLogin: { on in
                do {
                    if on { try service.register() } else { try service.unregister() }
                } catch {
                    SentrySDK.capture(error: error)
                }
                return service.status == .enabled
            },
            onScheduleChange: { [self] in
                lastApplied = .distantPast
                tick()
            },
            sudoersRuleInstalled: { FileManager.default.fileExists(atPath: sudoersFile) },
            removeSudoersRule: { [self] in
                removeSudoersRule()
                refreshIcon()
            })
        // A new window each time, so that it shows the current settings.
        settingsWindow?.close()
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.title = "Owly Settings"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.setContentSize(window.contentViewController!.view.fittingSize)
        window.center()
        settingsWindow = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    /// The most recent start or end of the working hours, and the state that it sets.
    func lastBoundary(before now: Date) -> (date: Date, on: Bool)? {
        let calendar = Calendar.current
        for daysBack in 0...7 {
            let day = calendar.date(byAdding: .day, value: -daysBack, to: now)!
            if defaults.bool(forKey: "weekdaysOnly"),
                !(2...6).contains(calendar.component(.weekday, from: day)) { continue }
            let boundaries = [("startMinutes", true), ("endMinutes", false)].compactMap { key, on in
                let minutes = defaults.integer(forKey: key)
                return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
                    .map { (date: $0, on: on) }
            }
            if let last = boundaries.filter({ $0.date <= now }).max(by: { $0.date < $1.date }) {
                return last
            }
        }
        return nil
    }

    /// Applies a working-hours start or end one time. Thus a manual change stays until the next one.
    @objc func tick() {
        if defaults.bool(forKey: "scheduleEnabled"),
            let boundary = lastBoundary(before: Date()), boundary.date > lastApplied {
            lastApplied = boundary.date
            if sleepDisabled() != boundary.on { setSleepDisabled(boundary.on) }
        }
        refreshIcon()
    }

    func refreshIcon() {
        isOn = sleepDisabled()
        showIcon()
    }

    /// The owl has open eyes when sleep is disabled, and closed eyes when sleep is permitted.
    /// The blink frame applies only to the owl with open eyes.
    func showIcon(blink: Bool = false) {
        let text = isOn ? "Owly keeps your system awake" : "Owly lets your system sleep"
        let name = isOn ? (blink ? "owl-blink" : "owl-on") : "owl-off"
        let image = NSImage(contentsOf: Bundle.main.url(forResource: name, withExtension: "svg")!)
        image?.isTemplate = true
        image?.accessibilityDescription = text
        statusItem.button?.image = image
        statusItem.button?.toolTip = text
    }

    /// After a random time, the owl blinks two or three times. Then the next random time starts.
    func blinkLater() {
        Timer.scheduledTimer(withTimeInterval: .random(in: 8...40), repeats: false) { [self] _ in
            for index in 0..<Int.random(in: 2...3) {
                let start = DispatchTime.now() + Double(index) * 0.35
                DispatchQueue.main.asyncAfter(deadline: start) { self.showIcon(blink: true) }
                DispatchQueue.main.asyncAfter(deadline: start + 0.15) { self.showIcon() }
            }
            blinkLater()
        }
    }
}

// `kill` and `pkill` send SIGTERM. Quit in the usual way, so that sleep is permitted again.
signal(SIGTERM, SIG_IGN)
let sigterm = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
sigterm.setEventHandler { NSApp.terminate(nil) }
sigterm.resume()

// Create the application first. The status item needs its window server connection.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
