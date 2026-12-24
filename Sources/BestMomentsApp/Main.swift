import AppKit
import MomentsCore
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    static let desk = Desk()
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.activate(ignoringOtherApps: true)
        if let path = CommandLine.arguments.dropFirst().first(where: { $0.hasPrefix("/") }),
            FileManager.default.fileExists(atPath: path)
        {
            Self.desk.open(URL(fileURLWithPath: path))
        }
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first(where: \.isFileURL) { Self.desk.open(url) }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { Self.desk.shutDown() }
}

@main struct MomentsApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var desk = AppDelegate.desk
    var body: some Scene {
        Window("best moments", id: "review") {
            Workspace(desk: desk)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1210, height: 748)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("open video…") { desk.openDialog() }.keyboardShortcut("o").disabled(desk.busy)
                if let example = desk.example {
                    Button("try sample") { desk.open(example) }.disabled(desk.busy)
                }
            }
            CommandGroup(replacing: .saveItem) {
                Button("keep clip") { desk.keep() }.keyboardShortcut("s").disabled(!desk.canExport)
                Button("export clip") { desk.export() }.keyboardShortcut("e").disabled(!desk.canExport)
                Button("open export folder") { desk.revealExports() }.keyboardShortcut(
                    "e", modifiers: [.command, .shift])
            }
            CommandMenu("moments") {
                Button("set the vibe") { desk.setup() }.disabled(desk.busy)
                Button("find my moments") { desk.find() }.keyboardShortcut(.return, modifiers: .command)
                    .disabled(!desk.canFind || desk.panel != .setup)
                Button("next moment") { desk.next() }.keyboardShortcut("]", modifiers: .command)
                    .disabled(desk.panel != .picks || desk.busy)
                Button("saved clips") { desk.showSaved() }.disabled(desk.busy)
            }
            CommandGroup(replacing: .help) {
                Button("how to use best moments") {
                    let alert = NSAlert()
                    alert.messageText = "best moments"
                    alert.informativeText = """
                        open a video and press find my moments. you can leave the request blank. chatgpt receives preview images and your request. use on this mac to keep everything local.

                        press 1–4 to play a moment. the star marks the top choice. space plays or pauses. arrow keys step by one frame. click or drag a clip’s line to jump anywhere in it, or hold shift with the arrow keys to move one second.

                        keep clip saves a bookmark. keep the original available for bookmarks. export clip writes an mp4 in movies / best moments with the original sound, even if the preview is muted.
                        """
                    alert.addButton(withTitle: "done")
                    alert.runModal()
                }
            }
        }
    }
}
