import SafariServices
import SwiftUI

/// The in-app browser used by manual checks. Only accepts http(s) URLs, which
/// `ProviderSpec.referenceURL` guarantees.
struct SafariView: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
