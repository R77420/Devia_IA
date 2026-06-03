import SwiftUI
import UIKit

// Enveloppe Identifiable pour piloter .sheet(item:) avec des données [Any].
struct PartagePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

// Wrapper UIViewControllerRepresentable pour UIActivityViewController.
// Gère automatiquement le popover iPad (sourceView = bouton toolbar).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    // Ancre optionnelle pour le popover iPad (fournie par le bouton)
    var sourceRect: CGRect = .zero
    var sourceView: UIView? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)

        // Sur iPad : UIActivityViewController s'affiche en popover.
        // Sans ancre, iOS lève une exception au runtime.
        if let popover = vc.popoverPresentationController {
            if let view = sourceView {
                popover.sourceView = view
                popover.sourceRect = sourceRect
            } else {
                // Fallback : coin supérieur droit de la fenêtre
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = scene.windows.first {
                    popover.sourceView = window
                    popover.sourceRect = CGRect(
                        x: window.bounds.maxX - 48,
                        y: window.safeAreaInsets.top + 44,
                        width: 1, height: 1
                    )
                }
            }
        }
        return vc
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
