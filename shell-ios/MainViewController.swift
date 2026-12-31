import UIKit

final class MainViewController: UIViewController {
    private let titleLabel = UILabel()
    private let statusLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let reinitButton = UIButton(type: .system)
    private let toggleButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        DebugLog.log("MainViewController viewDidLoad")

        setupUI()
        runBridgeStart()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        DebugFloatingOverlay.shared.installIfNeeded(anchorWindow: view.window)
        DebugLog.log("MainViewController viewDidAppear bounds=\(view.bounds.size)")
    }

    private func setupUI() {
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = "ADOKTL"
        titleLabel.font = .systemFont(ofSize: 28, weight: .bold)
        titleLabel.textAlignment = .center
        view.addSubview(titleLabel)

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.numberOfLines = 0
        statusLabel.textAlignment = .center
        statusLabel.font = .systemFont(ofSize: 14, weight: .regular)
        statusLabel.textColor = .secondaryLabel
        statusLabel.text = "Initializing ADOKTL..."
        view.addSubview(statusLabel)

        playButton.translatesAutoresizingMaskIntoConstraints = false
        playButton.setTitle("Play Demo Beat", for: .normal)
        playButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        playButton.addTarget(self, action: #selector(handlePlayDemo), for: .touchUpInside)
        view.addSubview(playButton)

        reinitButton.translatesAutoresizingMaskIntoConstraints = false
        reinitButton.setTitle("Re-check", for: .normal)
        reinitButton.addTarget(self, action: #selector(handleReinit), for: .touchUpInside)
        view.addSubview(reinitButton)

        toggleButton.translatesAutoresizingMaskIntoConstraints = false
        toggleButton.setTitle("Toggle Hitsound", for: .normal)
        toggleButton.addTarget(self, action: #selector(handleToggle), for: .touchUpInside)
        view.addSubview(toggleButton)

        NSLayoutConstraint.activate([
            titleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -64),

            statusLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            statusLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            statusLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),

            playButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            playButton.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 20),

            reinitButton.trailingAnchor.constraint(equalTo: view.centerXAnchor, constant: -14),
            reinitButton.topAnchor.constraint(equalTo: playButton.bottomAnchor, constant: 12),

            toggleButton.leadingAnchor.constraint(equalTo: view.centerXAnchor, constant: 14),
            toggleButton.topAnchor.constraint(equalTo: playButton.bottomAnchor, constant: 12)
        ])
    }

    @objc private func handlePlayDemo() {
        DebugLog.log("UI: Play Demo Beat tapped")
        statusLabel.text = "Synthesizing & playing..."
        ADOKTLEngineBridge.shared.synthesizeAndPlayDemo { [weak self] msg in
            self?.statusLabel.text = msg
        }
    }

    @objc private func handleReinit() {
        DebugLog.log("UI: Re-check tapped")
        runBridgeStart()
    }

    @objc private func handleToggle() {
        DebugLog.log("UI: Toggle Hitsound tapped")
        let enabled = ADOKTLEngineBridge.shared.toggleHitsoundEnabled()
        statusLabel.text = "Hitsound enabled: \(enabled)"
    }

    private func runBridgeStart() {
        statusLabel.text = "Starting ADOKTL engine..."
        ADOKTLEngineBridge.shared.startCoreModules { [weak self] summary in
            self?.statusLabel.text = summary
        }
    }
}
