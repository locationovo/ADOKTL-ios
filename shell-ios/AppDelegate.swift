import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        DebugLog.log("AppDelegate didFinishLaunching start")
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.backgroundColor = .systemBackground
        let rootVC = MainViewController()
        window.rootViewController = rootVC
        window.makeKeyAndVisible()
        self.window = window

        DebugFloatingOverlay.shared.installIfNeeded(anchorWindow: window)
        DebugLog.log("Window key & visible; rootVC=\(type(of: rootVC))")
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        DebugFloatingOverlay.shared.installIfNeeded(anchorWindow: window)
        DebugLog.log("applicationDidBecomeActive")
    }
}
