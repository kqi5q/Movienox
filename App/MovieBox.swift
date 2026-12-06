import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = BrowserController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

final class BrowserController: UIViewController, WKNavigationDelegate {

    private var web: WKWebView!
    private let home = URL(string: "https://movieboxhd.net")!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = [.audio, .video]

        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)

        let menu = UIButton(type: .system)
        menu.setImage(UIImage(systemName: "ellipsis.circle.fill"), for: .normal)
        menu.tintColor = .white
        menu.backgroundColor = UIColor.black.withAlphaComponent(0.65)
        menu.layer.cornerRadius = 20
        menu.translatesAutoresizingMaskIntoConstraints = false
        menu.accessibilityLabel = "Movienox"

        menu.menu = UIMenu(children: [
            UIAction(title: "Back", image: UIImage(systemName: "chevron.backward")) { [weak self] _ in
                self?.web.goBack()
            },
            UIAction(title: "Forward", image: UIImage(systemName: "chevron.forward")) { [weak self] _ in
                self?.web.goForward()
            },
            UIAction(title: "Reload", image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in
                self?.web.reload()
            },
            UIAction(title: "Home", image: UIImage(systemName: "house")) { [weak self] _ in
                guard let self = self else { return }
                self.web.load(URLRequest(url: self.home))
            }
        ])

        menu.showsMenuAsPrimaryAction = true
        view.addSubview(menu)

        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menu.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            menu.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            menu.widthAnchor.constraint(equalToConstant: 40),
            menu.heightAnchor.constraint(equalToConstant: 40)
        ])

        web.load(URLRequest(url: home))
    }

    override var prefersStatusBarHidden: Bool {
        true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .allButUpsideDown
    }

    func webView(
        _ webView: WKWebView,
        didFailProvisionalNavigation navigation: WKNavigation!,
        withError error: Error
    ) {
        guard (error as NSError).code != NSURLErrorCancelled,
              presentedViewController == nil else { return }

        let alert = UIAlertController(
            title: "Movienox",
            message: error.localizedDescription,
            preferredStyle: .alert
        )

        alert.addAction(UIAlertAction(title: "Retry", style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.web.load(URLRequest(url: self.home))
        })

        alert.addAction(UIAlertAction(title: "Close", style: .cancel))
        present(alert, animated: true)
    }
}
