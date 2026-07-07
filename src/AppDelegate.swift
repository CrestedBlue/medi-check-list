import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = ChecklistModel()
    private var panel: NSPanel!
    private var statusItem: NSStatusItem!
    private var loginMenuItem: NSMenuItem!
    private var shown = true
    private var pinnedOnTop = false // false = 일반 창(다른 창이 위로 올라감), true = 항상 맨 위

    private let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
    private let originKey = "panelOrigin"

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        buildPanel()
        buildStatusItem()
        bringToFront() // 기본은 앞에 떠서 바로 클릭·체크 가능

        NotificationCenter.default.addObserver(
            self, selector: #selector(dayChanged),
            name: .NSCalendarDayChanged, object: nil)
    }

    @objc private func dayChanged() { model.refreshToday() }

    // MARK: Panel

    private func buildPanel() {
        let hosting = NSHostingController(rootView: ContentView(model: model))
        hosting.sizingOptions = .preferredContentSize

        let p = KeyablePanel(contentRect: NSRect(x: 0, y: 0, width: 328, height: 520),
                             styleMask: [.borderless, .nonactivatingPanel],
                             backing: .buffered, defer: false)
        p.contentViewController = hosting
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isMovableByWindowBackground = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        p.delegate = self
        panel = p

        if let origin = savedOrigin() {
            p.setFrameOrigin(origin)
        } else if let screen = NSScreen.main {
            let v = screen.visibleFrame
            p.setFrameTopLeftPoint(NSPoint(x: v.maxX - p.frame.width - 20, y: v.maxY - 12))
        }
    }

    func windowDidMove(_ notification: Notification) {
        guard let panel else { return }
        UserDefaults.standard.set(NSStringFromPoint(panel.frame.origin), forKey: originKey)
    }

    private func savedOrigin() -> NSPoint? {
        guard let s = UserDefaults.standard.string(forKey: originKey) else { return nil }
        let p = NSPointFromString(s)
        return (p == .zero) ? nil : p
    }

    // MARK: Show / hide / send-to-back

    /// 앞으로 가져오기. 일단 맨 앞으로 확실히 띄운 뒤, 고정이 아니면 일반 레벨로 낮춰
    /// 이후 다른 창을 누르면 그 창이 위로 올라가도록 한다.
    private func bringToFront() {
        model.refreshToday()
        ensureOnScreen()
        panel.level = .floating
        panel.orderFrontRegardless()
        if !pinnedOnTop {
            // 다음 런루프에 일반 레벨로 낮춤 → 지금은 맨 앞, 이후엔 가려질 수 있음
            DispatchQueue.main.async { [weak self] in
                guard let self, self.shown, !self.pinnedOnTop else { return }
                self.panel.level = .normal
            }
        }
        shown = true
    }

    /// 저장된 위치가 현재 화면 밖이면 우측 상단 기본 위치로 되돌린다.
    private func ensureOnScreen() {
        let onSomeScreen = NSScreen.screens.contains { $0.frame.intersects(panel.frame) }
        if !onSomeScreen, let screen = NSScreen.main {
            let v = screen.visibleFrame
            panel.setFrameTopLeftPoint(NSPoint(x: v.maxX - panel.frame.width - 20, y: v.maxY - 12))
        }
    }

    /// 항상 맨 위 고정 토글
    @objc private func togglePin() {
        pinnedOnTop.toggle()
        bringToFront()
    }

    /// 배경화면 레벨(디스플레이 전용 — 클릭은 안 됨)
    private func sendToBack() {
        panel.level = desktopLevel
        panel.orderBack(nil)
        shown = true
    }

    /// 완전히 감추기 / 다시 보이기 (메뉴바 좌클릭)
    @objc private func toggleVisibility() {
        if shown && panel.isVisible {
            panel.orderOut(nil)
            shown = false
        } else {
            bringToFront()
        }
    }

    // MARK: Status bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.title = "💊"
            button.target = self
            button.action = #selector(statusClicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusClicked() {
        let rightClick = NSApp.currentEvent?.type == .rightMouseUp
        if rightClick {
            showMenu()
        } else {
            toggleVisibility()
        }
    }

    private func showMenu() {
        let menu = NSMenu()

        let front = NSMenuItem(title: "앞으로 가져오기", action: #selector(bringToFrontAction), keyEquivalent: "")
        front.target = self
        menu.addItem(front)

        let pin = NSMenuItem(title: "항상 맨 위 고정", action: #selector(togglePin), keyEquivalent: "")
        pin.target = self
        pin.state = pinnedOnTop ? .on : .off
        menu.addItem(pin)

        let back = NSMenuItem(title: "배경으로 (보기 전용)", action: #selector(sendToBackAction), keyEquivalent: "")
        back.target = self
        menu.addItem(back)

        menu.addItem(.separator())

        let reset = NSMenuItem(title: "오늘 초기화", action: #selector(resetAction), keyEquivalent: "")
        reset.target = self
        menu.addItem(reset)

        menu.addItem(.separator())

        loginMenuItem = NSMenuItem(title: "로그인 시 자동 시작", action: #selector(toggleLogin), keyEquivalent: "")
        loginMenuItem.target = self
        loginMenuItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginMenuItem)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "종료", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quit)

        if let button = statusItem.button {
            let point = NSPoint(x: 0, y: button.bounds.height + 4)
            menu.popUp(positioning: nil, at: point, in: button)
        }
    }

    @objc private func bringToFrontAction() { bringToFront() }
    @objc private func sendToBackAction() { sendToBack() }
    @objc private func resetAction() { model.resetToday() }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
        loginMenuItem?.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
    }
}

/// borderless + nonactivating 패널이 키 입력(텍스트 편집)을 받을 수 있게 한다.
/// 편집 모드에서 TextField 로 항목 이름을 고칠 때 필요.
final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}
