import SwiftUI

enum AppTheme {

    // MARK: - Adaptive Colors

    static let background = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.10, alpha: 1)
            : UIColor(red: 0.98, green: 0.98, blue: 0.97, alpha: 1)
    })

    static let cardBackground = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.18, green: 0.18, blue: 0.17, alpha: 1)
            : UIColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1)
    })

    static let text = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.92, green: 0.92, blue: 0.90, alpha: 1)
            : UIColor(red: 0.15, green: 0.15, blue: 0.15, alpha: 1)
    })

    static let secondaryText = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor(red: 0.60, green: 0.60, blue: 0.58, alpha: 1)
            : UIColor(red: 0.45, green: 0.45, blue: 0.45, alpha: 1)
    })

    static let accent = Color(red: 0.44, green: 0.51, blue: 0.42)

    static let border = Color(uiColor: UIColor { t in
        t.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.12)
            : UIColor.black.withAlphaComponent(0.10)
    })

    // MARK: - Typography

    static func serifTitle(_ size: CGFloat = 28) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }

    static func body(_ size: CGFloat = 17) -> Font {
        .system(size: size, weight: .regular)
    }

    static func caption(_ size: CGFloat = 14) -> Font {
        .system(size: size, weight: .light)
    }

    // MARK: - Layout

    static let cornerRadius: CGFloat = 8
    static let padding: CGFloat      = 24
    static let lineSpacing: CGFloat  = 8
}

// MARK: - View Modifiers

struct ChefCanvasBackground: ViewModifier {
    func body(content: Content) -> some View {
        content.background(AppTheme.background.ignoresSafeArea())
    }
}

extension View {
    func chefCanvasBackground() -> some View {
        self.modifier(ChefCanvasBackground())
    }
}
