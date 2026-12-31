import UIKit

enum DebugLog {
    private static let queue = DispatchQueue(label: "com.locationovo.adoktl.debuglog")
    private static var lines: [String] = []
    static var onUpdate: (([String]) -> Void)?

    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    static func log(_ message: String) {
        let stamp = formatter.string(from: Date())
        let line = "[\(stamp)] \(message)"
        NSLog("%@", line)

        queue.async {
            lines.append(line)
            if lines.count > 400 {
                lines.removeFirst(lines.count - 400)
            }
            let snapshot = lines
            DispatchQueue.main.async {
                onUpdate?(snapshot)
            }
        }
    }

    static func clear() {
        queue.async {
            lines.removeAll()
            DispatchQueue.main.async {
                onUpdate?([])
            }
        }
    }

    static func dumpText() -> String {
        var result = ""
        queue.sync {
            result = lines.joined(separator: "\n")
        }
        return result
    }
}

final class DebugFloatingOverlay {
    static let shared = DebugFloatingOverlay()

    private var overlayWindow: UIWindow?
    private var containerView: UIView?
    private var textView: UITextView?
    private var panStartCenter: CGPoint = .zero
    private var installed = false

    func installIfNeeded(anchorWindow: UIWindow?) {
        #if DEBUG_OVERLAY
        guard !installed else {
            attach(to: anchorWindow)
            return
        }
        installed = true
        attach(to: anchorWindow)
        DebugLog.log("DebugOverlay installed (debug=1)")
        #endif
    }

    private func attach(to anchorWindow: UIWindow?) {
        #if DEBUG_OVERLAY
        let bounds = anchorWindow?.bounds ?? UIScreen.main.bounds
        if overlayWindow == nil {
            let win: UIWindow
            if #available(iOS 13.0, *), let scene = anchorWindow?.windowScene {
                win = PassthroughWindow(windowScene: scene)
            } else {
                win = PassthroughWindow(frame: bounds)
            }
            win.backgroundColor = .clear
            win.windowLevel = UIWindow.Level.alert + 100
            win.isHidden = false

            let passthroughVC = PassthroughViewController()
            win.rootViewController = passthroughVC
            buildPanel(in: passthroughVC.view, screenBounds: bounds)

            DebugLog.onUpdate = { [weak self] lines in
                guard let self, let tv = self.textView else { return }
                tv.text = lines.joined(separator: "\n")
                let len = (tv.text as NSString).length
                if len > 0 {
                    tv.scrollRangeToVisible(NSRange(location: max(0, len - 1), length: 1))
                }
            }
            let existing = DebugLog.dumpText()
            if !existing.isEmpty {
                textView?.text = existing
            }
            overlayWindow = win
        } else {
            overlayWindow?.frame = bounds
            overlayWindow?.isHidden = false
        }
        #endif
    }

    private func buildPanel(in rootView: UIView, screenBounds: CGRect) {
        #if DEBUG_OVERLAY
        let width = min(max(screenBounds.width - 24, 240), 360)
        let height: CGFloat = 190
        let panel = UIView(frame: CGRect(x: 12, y: 54, width: width, height: height))
        panel.backgroundColor = UIColor.black.withAlphaComponent(0.84)
        panel.layer.cornerRadius = 8
        panel.layer.borderWidth = 0.5
        panel.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
        panel.clipsToBounds = true
        rootView.addSubview(panel)
        containerView = panel

        // 细顶栏（高度 24pt）
        let barHeight: CGFloat = 24
        let bar = UIView(frame: CGRect(x: 0, y: 0, width: width, height: barHeight))
        bar.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        panel.addSubview(bar)

        let titleLabel = UILabel(frame: CGRect(x: 8, y: 0, width: width - 104, height: barHeight))
        titleLabel.text = "DBG"
        titleLabel.textColor = UIColor.white.withAlphaComponent(0.85)
        titleLabel.font = .monospacedSystemFont(ofSize: 10, weight: .bold)
        bar.addSubview(titleLabel)

        let copyBtn = makeMiniButton(title: "Copy", x: width - 88, width: 40, height: barHeight)
        copyBtn.addTarget(self, action: #selector(handleCopy), for: .touchUpInside)
        bar.addSubview(copyBtn)

        let clearBtn = makeMiniButton(title: "Clear", x: width - 44, width: 40, height: barHeight)
        clearBtn.addTarget(self, action: #selector(handleClear), for: .touchUpInside)
        bar.addSubview(clearBtn)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        bar.addGestureRecognizer(pan)

        let tv = UITextView(frame: CGRect(x: 4, y: barHeight + 2, width: width - 8, height: height - barHeight - 4))
        tv.backgroundColor = .clear
        tv.textColor = UIColor(red: 0.68, green: 0.96, blue: 0.72, alpha: 1.0)
        tv.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        tv.isEditable = false
        tv.isSelectable = true
        tv.alwaysBounceVertical = true
        tv.textContainerInset = UIEdgeInsets(top: 2, left: 2, bottom: 2, right: 2)
        panel.addSubview(tv)
        textView = tv
        #endif
    }

    private func makeMiniButton(title: String, x: CGFloat, width: CGFloat, height: CGFloat) -> UIButton {
        let btn = UIButton(type: .system)
        btn.frame = CGRect(x: x, y: 2, width: width, height: height - 4)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = .monospacedSystemFont(ofSize: 10, weight: .semibold)
        btn.backgroundColor = UIColor.white.withAlphaComponent(0.14)
        btn.layer.cornerRadius = 4
        return btn
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let panel = containerView, let superview = panel.superview else { return }
        switch gesture.state {
        case .began:
            panStartCenter = panel.center
        case .changed:
            let translation = gesture.translation(in: superview)
            let halfW = panel.bounds.width * 0.5
            let halfH = panel.bounds.height * 0.5
            let minX = halfW + 4
            let maxX = max(minX, superview.bounds.width - halfW - 4)
            let minY = halfH + 4
            let maxY = max(minY, superview.bounds.height - halfH - 4)
            let nextX = min(max(panStartCenter.x + translation.x, minX), maxX)
            let nextY = min(max(panStartCenter.y + translation.y, minY), maxY)
            panel.center = CGPoint(x: nextX, y: nextY)
        default:
            break
        }
    }

    @objc private func handleCopy() {
        UIPasteboard.general.string = DebugLog.dumpText()
        DebugLog.log("Copied logs to clipboard")
    }

    @objc private func handleClear() {
        DebugLog.clear()
        DebugLog.log("Cleared logs")
    }
}

private final class PassthroughView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}

private final class PassthroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if hit === self || hit === rootViewController?.view {
            return nil
        }
        return hit
    }
}

private final class PassthroughViewController: UIViewController {
    override func loadView() {
        view = PassthroughView(frame: UIScreen.main.bounds)
    }
}
