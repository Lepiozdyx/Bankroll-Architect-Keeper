import SwiftUI
import UIKit

enum AppTheme {
    static let deepBlue = Color(red: 0.02, green: 0.12, blue: 0.28)
    static let sapphire = Color(red: 0.16, green: 0.38, blue: 1)
    static let cyan = Color(red: 0.12, green: 0.70, blue: 0.93)
    static let emerald = Color(red: 0, green: 0.78, blue: 0.33)
    static let coral = Color(red: 0.94, green: 0.33, blue: 0.32)
    static let gold = Color(red: 0.83, green: 0.69, blue: 0.22)
    static let secondaryText = Color.white.opacity(0.66)
    static let panelFill = Color.blue.opacity(0.28)
}

enum AssetScaleMode {
    case cover
    case contain
    case fill
}

struct AssetArtwork: View {
    let name: String
    var mode: AssetScaleMode = .contain

    var body: some View {
        Group {
            if let image = UIImage(named: name) {
                if mode == .fill {
                    Image(uiImage: image)
                        .resizable()
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: mode == .cover ? .fill : .fit)
                }
            } else {
                ZStack {
                    LinearGradient(
                        colors: [AppTheme.deepBlue, Color(red: 0, green: 0.35, blue: 0.48)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [6]))
                        .foregroundStyle(.white.opacity(0.28))
                        .padding(6)
                    Text(name)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.white.opacity(0.48))
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                        .multilineTextAlignment(.center)
                        .padding(12)
                }
                .accessibilityLabel("Missing image asset \(name)")
            }
        }
        .clipped()
    }
}

struct OceanBackground: View {
    var body: some View {
        AssetArtwork(name: "app_underwater_background", mode: .cover)
            .ignoresSafeArea()
            .overlay {
                LinearGradient(
                    colors: [.black.opacity(0.12), AppTheme.deepBlue.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }
    }
}

struct OceanScreen<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .background {
                OceanBackground()
            }
        .foregroundStyle(.white)
        .preferredColorScheme(.dark)
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = 20
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.panelFill, in: RoundedRectangle(cornerRadius: 24))
            .overlay {
                RoundedRectangle(cornerRadius: 24)
                    .stroke(.white.opacity(0.08))
            }
            .shadow(color: .black.opacity(0.22), radius: 12, y: 8)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.black)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .background(AppTheme.cyan.opacity(configuration.isPressed ? 0.75 : 1))
            .clipShape(Capsule())
            .shadow(color: AppTheme.cyan.opacity(0.35), radius: 10)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct OceanTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(.white.opacity(0.1))
            }
    }
}

struct MetricTile: View {
    let title: String
    let value: String
    let symbol: String
    var tint: Color = AppTheme.cyan

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(AppTheme.secondaryText)
            Text(value)
                .font(.title2.monospacedDigit())
                .foregroundStyle(tint)
                .minimumScaleFactor(0.75)
        }
        .padding()
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 20))
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 42))
                .foregroundStyle(AppTheme.cyan)
            Text(title).font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(AppTheme.secondaryText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}

extension View {
    func glassListRow() -> some View {
        listRowBackground(AppTheme.panelFill)
    }

    func keyboardDismissToolbar() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder),
                        to: nil,
                        from: nil,
                        for: nil
                    )
                }
            }
        }
    }
}
