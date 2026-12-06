import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = BrowserController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

final class BrowserController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private var web: WKWebView!
    private var menu: UIButton!
    private let home = URL(string: "https://movieboxhd.net")!
    private let adDomains = ["doubleclick.net", "googlesyndication.com", "googleadservices.com", "adnxs.com", "popads.net", "popcash.net", "propellerads.com", "adsterra.com", "exoclick.com", "adservice.google.com"]
    private var enabled = true
    private var generation = 0
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        enabled = UserDefaults.standard.object(forKey: "adBlockEnabled") as? Bool ?? true
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = [.audio, .video]
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        menu = UIButton(type: .system)
        menu.setImage(UIImage(systemName: "ellipsis.circle.fill"), for: .normal)
        menu.tintColor = .white
        menu.backgroundColor = UIColor.black.withAlphaComponent(0.65)
        menu.layer.cornerRadius = 20
        menu.translatesAutoresizingMaskIntoConstraints = false
        menu.showsMenuAsPrimaryAction = true
        menu.accessibilityLabel = "Movienox"
        view.addSubview(menu)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor), web.bottomAnchor.constraint(equalTo: view.bottomAnchor), web.leadingAnchor.constraint(equalTo: view.leadingAnchor), web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menu.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12), menu.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12), menu.widthAnchor.constraint(equalToConstant: 40), menu.heightAnchor.constraint(equalToConstant: 40)
        ])
        updateMenu()
        applyRules(initial: true)
    }
    private func updateMenu() {
        menu.menu = UIMenu(children: [
            UIAction(title: "رجوع", image: UIImage(systemName: "chevron.backward")) { [weak self] _ in self?.web.goBack() },
            UIAction(title: "تقدم", image: UIImage(systemName: "chevron.forward")) { [weak self] _ in self?.web.goForward() },
            UIAction(title: "تحديث", image: UIImage(systemName: "arrow.clockwise")) { [weak self] _ in self?.web.reload() },
            UIAction(title: "الرئيسية", image: UIImage(systemName: "house")) { [weak self] _ in guard let self = self else { return }; self.web.load(URLRequest(url: self.home)) },
            UIAction(title: "مانع الإعلانات", image: UIImage(systemName: "shield"), state: enabled ? .on : .off) { [weak self] _ in
                guard let self = self else { return }
                self.enabled.toggle()
                UserDefaults.standard.set(self.enabled, forKey: "adBlockEnabled")
                self.updateMenu()
                self.applyRules(initial: false)
            }
        ])
    }
    private func applyRules(initial: Bool) {
        generation += 1
        let current = generation
        let controller = web.configuration.userContentController
        controller.removeAllContentRuleLists()
        func load() { if initial || web.url == nil { web.load(URLRequest(url: home)) } else { web.reload() } }
        guard enabled else { load(); return }
        let rules: [[String: Any]] = adDomains.map { domain in
            let escaped = domain.replacingOccurrences(of: ".", with: "\\.")
            return ["trigger": ["url-filter": "^https?://([^/]*\\.)?" + escaped + "[:/]"], "action": ["type": "block"]]
        } + [["trigger": ["url-filter": ".*"], "action": ["type": "css-display-none", "selector": "ins.adsbygoogle, [id^='google_ads_'], iframe[src*='doubleclick.net']"]]]
        guard let data = try? JSONSerialization.data(withJSONObject: rules), let json = String(data: data, encoding: .utf8) else { load(); return }
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "MovienoxAdsV1", encodedContentRuleList: json) { [weak self] list, error in
            DispatchQueue.main.async {
                guard let self = self, self.generation == current else { return }
                if let list = list { controller.add(list) }
                load()
                if error != nil { print("Ad rules compilation failed: \(String(describing: error))") }
            }
        }
    }
    private func isAd(_ url: URL?) -> Bool {
        guard let host = url?.host?.lowercased() else { return false }
        return adDomains.contains { host == $0 || host.hasSuffix("." + $0) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if enabled && (isAd(navigationAction.request.url) || navigationAction.targetFrame == nil) { decisionHandler(.cancel); return }
        decisionHandler(.allow)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if !enabled && navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
    override var prefersStatusBarHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .allButUpsideDown }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled, presentedViewController == nil else { return }
        let alert = UIAlertController(title: "Movienox", message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "إعادة المحاولة", style: .default) { [weak self] _ in guard let self = self else { return }; self.web.load(URLRequest(url: self.home)) })
        alert.addAction(UIAlertAction(title: "إغلاق", style: .cancel))
        present(alert, animated: true)
    }
}
