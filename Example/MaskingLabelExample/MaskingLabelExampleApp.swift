import SwiftUI
import MaskingLabel

@main
struct MaskingLabelExampleApp: App {
    var body: some Scene {
        WindowGroup {
            TabView {
                SwiftUIExampleView()
                    .tabItem {
                        Label("SwiftUI", systemImage: "swift")
                    }
                UIKitExampleView()
                    .tabItem {
                        Label("UIKit", systemImage: "uiwindow.split.2x1")
                    }
            }
        }
    }
}

// MARK: - SwiftUI Example

struct SwiftUIExampleView: View {
    @State private var isMasked = true

    var body: some View {
        VStack(spacing: 40) {
            Text("SwiftUI")
                .font(.title2.bold())

            MaskingText(
                "Tap to reveal the hidden message\nwith a bubble explosion! ✨\n\nEnjoy the surprise!",
                isMasked: $isMasked,
                textColor: .label,
                font: .systemFont(ofSize: 20, weight: .medium)
            )
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)

            Button("Re-mask") {
                isMasked = true
            }
            .font(.headline)
        }
        .padding()
    }
}

// MARK: - UIKit Example (wrapped)

struct UIKitExampleView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIKitExampleViewController {
        UIKitExampleViewController()
    }
    func updateUIViewController(_ vc: UIKitExampleViewController, context: Context) {}
}

final class UIKitExampleViewController: UIViewController {

    private let maskingLabel = MaskingLabel(textColor: .label)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground

        maskingLabel.numberOfLines = 0
        maskingLabel.font = .systemFont(ofSize: 20, weight: .medium)
        maskingLabel.text = "Tap to reveal the hidden message\nwith a bubble explosion! 🎉\n\nEnjoy the surprise!"
        maskingLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(maskingLabel)

        let button = UIButton(type: .system)
        button.setTitle("Re-mask", for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        button.addTarget(self, action: #selector(didTapReset), for: .touchUpInside)
        button.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(button)

        NSLayoutConstraint.activate([
            maskingLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            maskingLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            maskingLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -30),
            button.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            button.topAnchor.constraint(equalTo: maskingLabel.bottomAnchor, constant: 40)
        ])
    }

    @objc private func didTapReset() {
        maskingLabel.mask()
    }
}
