import SwiftUI

@main
struct MemoryMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        WindowGroup {
            // This window group is for the main app window
            // but our main UI is in the menu bar via AppDelegate
            EmptyView()
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About Memory Monitor") {
                    NSApplication.shared.orderFrontStandardAboutPanel(nil)
                }
            }
            CommandGroup(replacing: .appTermination) {
                Button("Quit Memory Monitor") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}

// MARK: - App Delegate

class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem?
    var popover: NSPopover?
    var memoryMonitor: MemoryMonitor?
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Create menu bar icon
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        
        if let button = statusItem?.button {
            button.image = createMenuBarIcon()
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        
        // Initialize memory monitor
        memoryMonitor = MemoryMonitor()
        
        // Create popover
        popover = NSPopover()
        popover?.contentViewController = NSHostingController(
            rootView: MenuBarView(memoryMonitor: memoryMonitor!)
        )
        popover?.behavior = .transient
        
        // Hide the main window
        NSApplication.shared.windows.forEach { window in
            if window.isVisible && !window.isSheet && !window.isModal {
                window.orderOut(nil)
            }
        }
        
        // Start memory monitoring
        memoryMonitor?.startMonitoring()
    }
    
    @objc func togglePopover(_ sender: AnyObject?) {
        if let popover = popover {
            if popover.isShown {
                popover.performClose(sender)
            } else {
                if let button = statusItem?.button {
                    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
                }
            }
        }
    }
    
    func createMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size)
        
        image.lockFocus()
        NSColor.controlTextColor.setFill()
        NSBezierPath(ovalIn: NSRect(origin: .zero, size: size)).fill()
        image.unlockFocus()
        
        image.isTemplate = true
        return image
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }
}
