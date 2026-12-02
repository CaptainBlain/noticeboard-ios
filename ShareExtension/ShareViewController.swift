import NoticeboardKit
import SwiftData
import SwiftUI
import UIKit

/// The share extension's entry point. It gathers what was shared, then hosts `ShareRootView`.
///
/// Extensions have a tight memory limit, so images are downscaled while still a file
/// (`SharedItemReader`), and the store is only opened when the user taps Save.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        NavigationBarStyle.apply()

        let shared = SharedProviders(all: (extensionContext?.inputItems as? [NSExtensionItem] ?? []).flatMap { $0.attachments ?? [] })
        let keyStore = KeychainAPIKeyStore.shared
        let key = (try? keyStore.readKey()) ?? nil
        let hasKey = !(key ?? "").isEmpty
        let storeURL = BoardStore.existingSharedStoreURL()

        let model = ShareModel(
            isDemo: !hasKey,
            load: {
                // Without the shared store the board has not moved yet, and saving here would hide it.
                guard storeURL != nil else { throw ShareSetupError() }
                return try await SharedItemReader.read(from: shared.all)
            },
            makeExtractor: {
                if let key, !key.isEmpty {
                    return ClaudeEventExtractor(apiKey: key)
                }
                return DemoEventExtractor()
            },
            save: { draft, source, poster in
                guard let storeURL else { throw ShareSetupError() }
                let container = try BoardStore.makeContainer(at: storeURL)
                let context = ModelContext(container)
                context.insert(draft.makeEvent(source: source, posterImage: poster))
                try context.save()
                BoardChangeSignal().markChanged()
            }
        )

        let root = ShareRootView(
            model: model,
            onFinish: { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) },
            onCancel: { [weak self] in
                self?.extensionContext?.cancelRequest(withError: CocoaError(.userCancelled))
            }
        )
        let host = UIHostingController(rootView: root)
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        host.didMove(toParent: self)
    }
}

/// The share sheet's item providers, handed to the one task that loads them. `NSItemProvider` is
/// not marked `Sendable`, but its loading methods are safe to call from any thread.
private struct SharedProviders: @unchecked Sendable {
    let all: [NSItemProvider]
}
