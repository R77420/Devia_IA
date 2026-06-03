import SwiftUI

// ══════════════════════════════════════════════════════════════════════
// MARK: - SwipeDirection
// ══════════════════════════════════════════════════════════════════════

enum SwipeDirection {
    case leading, trailing

    var alignment: Alignment {
        switch self {
        case .leading:  return .leading
        case .trailing: return .trailing
        }
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Action
// ══════════════════════════════════════════════════════════════════════

struct Action: Identifiable {
    private(set) var id:    UUID  = .init()
    var tint:      Color
    var icon:      String
    var label:     String         = ""
    var iconFont:  Font           = .title
    var iconTint:  Color          = .white
    var isEnabled: Bool           = true
    var action:    () -> Void
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - ActionBuilder
// ══════════════════════════════════════════════════════════════════════

@resultBuilder
struct ActionBuilder {
    // buildExpression transforme chaque expression en [Action].
    // buildBlock reçoit donc [Action]... (tableaux) et les aplatit.
    static func buildExpression(_ e: Action)    -> [Action] { [e] }
    static func buildExpression(_ e: [Action])  -> [Action] { e }

    static func buildBlock(_ c: [Action]...)    -> [Action] { c.flatMap { $0 } }
    static func buildOptional(_ c: [Action]?)   -> [Action] { c ?? [] }
    static func buildEither(first  c: [Action]) -> [Action] { c }
    static func buildEither(second c: [Action]) -> [Action] { c }
    static func buildArray(_ c: [[Action]])     -> [Action] { c.flatMap { $0 } }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - SwipeAction<Content>
// ══════════════════════════════════════════════════════════════════════
//
// Technique iOS 17 : ScrollView(.horizontal) + LazyHStack +
// .scrollTargetBehavior(.viewAligned). Aucun gesture recognizer
// personnalisé — les scroll physics d'iOS gèrent tout.
//
// Architecture :
//   [Content (containerRelativeFrame = largeur visible)]
//   [Boutons d'action (largeur fixe × nombre d'actions)]
//
//   Snap 1 : offset = 0              → content visible, actions cachées
//   Snap 2 : offset = max scrollable → content partiellement visible,
//                                       tous les boutons visibles
//
// Pour direction .leading, l'ordre est inversé et le scroll démarre
// à l'extrémité trailing (defaultScrollAnchor: .trailing).

struct SwipeAction<Content: View>: View {

    var cornerRadius: CGFloat        = 0
    var direction:    SwipeDirection = .trailing
    var content:      Content
    var actions:      [Action]

    /// Largeur de chaque bouton d'action (pt)
    var actionWidth:  CGFloat = 80

    // ─── Initialiseur principal (@ActionBuilder) ───────────────────

    init(
        cornerRadius: CGFloat = 0,
        direction:    SwipeDirection = .trailing,
        actionWidth:  CGFloat = 80,
        @ViewBuilder content: () -> Content,
        @ActionBuilder actions: () -> [Action]
    ) {
        self.cornerRadius = cornerRadius
        self.direction    = direction
        self.actionWidth  = actionWidth
        self.content      = content()
        self.actions      = actions()
    }

    // ─── Body ─────────────────────────────────────────────────────

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {

                    if direction == .leading {
                        actionButtons(proxy: proxy)
                    }

                    content
                        .containerRelativeFrame(.horizontal)
                        .id("CONTENT")

                    if direction == .trailing {
                        actionButtons(proxy: proxy)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .clipShape(.rect(cornerRadius: cornerRadius))
            // Pour .leading : démarrer avec le contenu visible (position maximale)
            .defaultScrollAnchor(direction == .leading ? .trailing : .leading)
        }
    }

    // ─── Boutons d'action ─────────────────────────────────────────

    @ViewBuilder
    private func actionButtons(proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 0) {
            ForEach(actions) { action in
                Button {
                    // 1. Refermer le swipe en animant vers le contenu
                    withAnimation(.snappy(duration: 0.3)) {
                        proxy.scrollTo("CONTENT", anchor: .leading)
                    }
                    // 2. Déclencher l'action après la fermeture
                    guard action.isEnabled else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                        action.action()
                    }
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: action.icon)
                            .font(action.iconFont)
                        if !action.label.isEmpty {
                            Text(action.label)
                                .font(.caption2.bold())
                        }
                    }
                    .foregroundStyle(action.iconTint)
                    .frame(width: actionWidth)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .background(action.tint)
                .disabled(!action.isEnabled)
            }
        }
        .id("ACTIONS")
    }
}

// ══════════════════════════════════════════════════════════════════════
// MARK: - Preview
// ══════════════════════════════════════════════════════════════════════

#Preview {
    VStack(spacing: 12) {
        // Trailing (swipe gauche)
        SwipeAction(cornerRadius: 12, direction: .trailing) {
            HStack {
                Text("Swipe moi vers la gauche")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding()
            .frame(height: 60)
            .background(Color(hex: "#181C24"))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } actions: {
            Action(tint: .blue,  icon: "paperplane.fill", label: "Envoyer") { print("send") }
            Action(tint: .red,   icon: "trash.fill",      label: "Supprimer") { print("delete") }
        }

        // Leading (swipe droite)
        SwipeAction(cornerRadius: 12, direction: .leading) {
            HStack {
                Text("Swipe moi vers la droite")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding()
            .frame(height: 60)
            .background(Color(hex: "#181C24"))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        } actions: {
            Action(tint: .green, icon: "checkmark.circle.fill", label: "OK") { print("ok") }
        }
    }
    .padding()
    .background(Color(hex: "#0F1117"))
    .preferredColorScheme(.dark)
}
