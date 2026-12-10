import SwiftUI
import UIKit

/// Listens for the Apple Pencil double-tap and reports it with the person's chosen setting.
/// Install exactly one per screen: every installed interaction can hear the same tap.
struct PencilDoubleTapReader: UIViewRepresentable {
    var onDoubleTap: (PencilTapPreference) -> Void
    /// A Pencil Pro squeeze, with where the Pencil is hovering in this view's coordinates, if known.
    var onSqueeze: (CGPoint?) -> Void = { _ in }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let interaction = UIPencilInteraction()
        interaction.delegate = context.coordinator
        view.addInteraction(interaction)
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        context.coordinator.onDoubleTap = onDoubleTap
        context.coordinator.onSqueeze = onSqueeze
    }

    func makeCoordinator() -> Coordinator { Coordinator(onDoubleTap: onDoubleTap) }

    final class Coordinator: NSObject, UIPencilInteractionDelegate {
        var onDoubleTap: (PencilTapPreference) -> Void
        var onSqueeze: (CGPoint?) -> Void = { _ in }
        init(onDoubleTap: @escaping (PencilTapPreference) -> Void) { self.onDoubleTap = onDoubleTap }

        static var preference: PencilTapPreference {
            switch UIPencilInteraction.preferredTapAction {
            case .ignore: return .ignore
            case .switchEraser: return .switchEraser
            case .switchPrevious: return .switchPrevious
            default: return .other
            }
        }

        // iOS 17.5 and later.
        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
            onDoubleTap(Self.preference)
        }

        @available(iOS 17.5, *)
        func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
            guard squeeze.phase == .ended else { return }
            onSqueeze(squeeze.hoverPose?.location)
        }

        // iOS 17.0–17.4. Stands down on 17.5+ so one tap can never toggle twice.
        func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
            if #available(iOS 17.5, *) { return }
            onDoubleTap(Self.preference)
        }
    }
}
