import Cocoa

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {

    @IBOutlet weak var window: NSWindow!
    private var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ aNotification: Notification) {
        if let aboutItem = NSApp.mainMenu?.items.first?.submenu?.items.first {
            aboutItem.target = self
            aboutItem.action = #selector(showAbout(_:))
        }
        if let appMenu = NSApp.mainMenu?.items.first?.submenu {
            let item = NSMenuItem(title: "Address Book\u{2026}", action: #selector(showAddressBook(_:)), keyEquivalent: "a")
            item.keyEquivalentModifierMask = [.command, .shift]
            item.target = self
            appMenu.insertItem(item, at: min(1, appMenu.items.count))
        }
        window?.close()

        let vc = MainViewController()
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 640),
                         styleMask: [.titled, .closable, .miniaturizable, .resizable],
                         backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        w.contentViewController = vc
        w.title = "Chartwell"
        w.minSize = NSSize(width: 780, height: 460)
        w.center()
        w.makeKeyAndOrderFront(nil)
        mainWindow = w
    }

    @objc func showAbout(_ sender: Any?) {
        let p = BuildInfo.parts
        var build = p.build
        if !p.sha.isEmpty { build += " \u{2022} " + p.sha }
        NSApp.orderFrontStandardAboutPanel(options: [
            NSApplication.AboutPanelOptionKey.applicationVersion: p.version,
            NSApplication.AboutPanelOptionKey.version: build
        ])
    }

    @objc func showAddressBook(_ sender: Any?) {
        (mainWindow?.contentViewController as? MainViewController)?.showAddressBook()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
}
