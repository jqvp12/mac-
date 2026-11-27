import Cocoa
import ApplicationServices

// Paster 的 macOS 原生实现。
// 原程序：https://github.com/wed0n/Paster (MIT, Copyright (c) 2023 Wed0n)
// 功能：读取剪贴板文本，按“基本延迟 + 随机浮动”逐字符模拟键盘输入，绕过禁止粘贴的输入框。

private let defaultHint = "单击按钮后, 将在3S后开始, 延迟(ms)范围为[基本延迟, 基本延迟+浮动值]"

private enum PasteError: Error {
    case clipboardUnavailable
    case emptyClipboard

    var message: String {
        switch self {
        case .clipboardUnavailable: return "获取剪贴板数据错误"
        case .emptyClipboard: return "剪贴板中没有文本内容"
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSTextFieldDelegate {

    private var window: NSWindow!
    private let hintLabel = NSTextField(labelWithString: defaultHint)
    private let standField = NSTextField()
    private let floatField = NSTextField()
    private let pasteButton = NSButton(title: "粘贴", target: nil, action: nil)
    private let spinner = NSProgressIndicator()

    private var lastStand = "10"
    private var lastFloat = "5"
    private var isWorking = false
    private var countdown = -1
    private var countdownTimer: Timer?

    // MARK: - App lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    // MARK: - UI

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 Paster",
                        action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
                        keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "隐藏 Paster", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 Paster", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let editMenuItem = NSMenuItem()
        mainMenu.addItem(editMenuItem)
        let editMenu = NSMenu(title: "编辑")
        editMenuItem.submenu = editMenu
        editMenu.addItem(withTitle: "撤销", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "重做", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "剪切", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "复制", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "粘贴", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全选", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        NSApp.mainMenu = mainMenu
    }

    private func buildWindow() {
        let contentRect = NSRect(x: 0, y: 0, width: 300, height: 200)
        window = NSWindow(contentRect: contentRect,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered,
                          defer: false)
        window.title = "Paster By: Wed0n"
        window.minSize = NSSize(width: 300, height: 200)
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.center()

        guard let content = window.contentView else { return }

        // 提示 / 错误文字
        hintLabel.font = .boldSystemFont(ofSize: 13)
        hintLabel.textColor = .labelColor
        hintLabel.alignment = .center
        hintLabel.lineBreakMode = .byWordWrapping
        hintLabel.maximumNumberOfLines = 0
        hintLabel.preferredMaxLayoutWidth = 270
        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        hintLabel.widthAnchor.constraint(equalToConstant: 270).isActive = true

        // 输入框
        configureNumberField(standField, value: lastStand, tag: 0)
        configureNumberField(floatField, value: lastFloat, tag: 1)

        let grid = NSGridView(views: [[makeLabel("基本延迟:"), standField],
                                      [makeLabel("浮动值:"), floatField]])
        grid.columnSpacing = 8
        grid.rowSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .leading
        grid.row(at: 0).yPlacement = .center
        grid.row(at: 1).yPlacement = .center
        grid.translatesAutoresizingMaskIntoConstraints = false

        // 与 Windows 版一致：输入区整体右对齐到内容列右边缘
        let gridContainer = NSView()
        gridContainer.translatesAutoresizingMaskIntoConstraints = false
        gridContainer.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: gridContainer.topAnchor),
            grid.bottomAnchor.constraint(equalTo: gridContainer.bottomAnchor),
            grid.trailingAnchor.constraint(equalTo: gridContainer.trailingAnchor),
            grid.leadingAnchor.constraint(greaterThanOrEqualTo: gridContainer.leadingAnchor)
        ])

        // 粘贴按钮
        pasteButton.target = self
        pasteButton.action = #selector(pasteClicked)
        pasteButton.bezelStyle = .rounded
        pasteButton.controlSize = .regular
        pasteButton.font = .systemFont(ofSize: 13, weight: .semibold)
        pasteButton.bezelColor = .controlAccentColor
        pasteButton.contentTintColor = .white
        pasteButton.keyEquivalent = "\r"
        pasteButton.translatesAutoresizingMaskIntoConstraints = false
        pasteButton.widthAnchor.constraint(equalToConstant: 88).isActive = true
        pasteButton.heightAnchor.constraint(equalToConstant: 26).isActive = true

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.isHidden = true

        let root = NSStackView(views: [hintLabel, gridContainer, pasteButton])
        root.orientation = .vertical
        root.alignment = .centerX
        root.spacing = 0
        root.setCustomSpacing(20, after: hintLabel)
        root.setCustomSpacing(20, after: gridContainer)
        root.translatesAutoresizingMaskIntoConstraints = false

        content.addSubview(root)
        content.addSubview(spinner)

        NSLayoutConstraint.activate([
            root.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            root.centerYAnchor.constraint(equalTo: content.centerYAnchor),
            root.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor, constant: 15),
            root.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -15),
            spinner.centerXAnchor.constraint(equalTo: pasteButton.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: pasteButton.centerYAnchor)
        ])
    }

    private func configureNumberField(_ field: NSTextField, value: String, tag: Int) {
        field.stringValue = value
        field.tag = tag
        field.font = .systemFont(ofSize: 13)
        field.isEditable = true
        field.isSelectable = true
        field.isBezeled = true
        field.bezelStyle = .roundedBezel
        field.drawsBackground = true
        field.controlSize = .small
        field.alignment = .left
        field.delegate = self
        field.translatesAutoresizingMaskIntoConstraints = false
        field.widthAnchor.constraint(equalToConstant: 64).isActive = true
        field.heightAnchor.constraint(equalToConstant: 22).isActive = true
    }

    private func makeLabel(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .labelColor
        return label
    }

    // MARK: - Input validation

    func controlTextDidEndEditing(_ obj: Notification) {
        guard let field = obj.object as? NSTextField else { return }
        if field === standField {
            validated(field, last: &lastStand)
        } else if field === floatField {
            validated(field, last: &lastFloat)
        }
    }

    private func validated(_ field: NSTextField, last: inout String) {
        let value = field.stringValue
        if value.range(of: "^[1-9]\\d{0,5}$", options: .regularExpression) != nil {
            last = value
        } else {
            field.stringValue = last
        }
    }

    private func commitFields() {
        validated(standField, last: &lastStand)
        validated(floatField, last: &lastFloat)
    }

    // MARK: - Paste flow

    @objc private func pasteClicked() {
        guard !isWorking else { return }
        commitFields()

        guard let stand = Int(lastStand), let floatValue = Int(lastFloat) else { return }

        guard ensureAccessibilityPermission() else {
            showMessage("请在 系统设置 → 隐私与安全性 → 辅助功能 中允许 Paster 控制键盘", isError: true)
            return
        }

        isWorking = true
        showMessage(defaultHint, isError: false)
        pasteButton.isEnabled = false
        startCountdown { [weak self] in
            self?.beginPasting(stand: stand, floatValue: floatValue)
        }
    }

    private func startCountdown(completion: @escaping () -> Void) {
        countdown = 3
        pasteButton.title = "3"
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
            guard let self else { return }
            self.countdown -= 1
            if self.countdown <= 0 {
                timer.invalidate()
                self.countdownTimer = nil
                self.pasteButton.title = ""
                self.spinner.isHidden = false
                self.spinner.startAnimation(nil)
                completion()
            } else {
                self.pasteButton.title = "\(self.countdown)"
            }
        }
    }

    private func beginPasting(stand: Int, floatValue: Int) {
        // 与 Windows 版一致：倒计时结束后才读取剪贴板
        guard let text = NSPasteboard.general.string(forType: .string) else {
            finishPasting(error: PasteError.clipboardUnavailable.message)
            return
        }
        if text.isEmpty {
            finishPasting(error: PasteError.emptyClipboard.message)
            return
        }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try typeText(text, stand: stand, floatValue: floatValue)
                DispatchQueue.main.async { [weak self] in
                    self?.finishPasting(error: nil)
                }
            } catch {
                DispatchQueue.main.async { [weak self] in
                    self?.finishPasting(error: (error as? PasteError)?.message ?? "模拟键盘输入失败")
                }
            }
        }
    }

    private func finishPasting(error: String?) {
        spinner.stopAnimation(nil)
        spinner.isHidden = true
        pasteButton.title = "粘贴"
        pasteButton.isEnabled = true
        isWorking = false
        if let error {
            showMessage(error, isError: true)
        } else {
            showMessage(defaultHint, isError: false)
        }
    }

    private func showMessage(_ text: String, isError: Bool) {
        hintLabel.stringValue = text
        hintLabel.textColor = isError ? .systemRed : .labelColor
    }

    // MARK: - Accessibility permission

    private func ensureAccessibilityPermission() -> Bool {
        if AXIsProcessTrusted() { return true }

        // 首次调用会弹出系统授权提示，并把 Paster 加入“辅助功能”列表
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        return false
    }
}

// MARK: - Entry point

let application = NSApplication.shared
application.setActivationPolicy(.regular)
let delegate = AppDelegate()
application.delegate = delegate
application.run()
