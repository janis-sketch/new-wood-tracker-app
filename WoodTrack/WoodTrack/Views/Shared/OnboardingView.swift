import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = 0

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            icon: "flame.fill",
            iconGradient: [.orange, .red],
            title: "Welcome to WoodTrack",
            subtitle: "Track your firewood inventory, burn rate, and heating costs — all in one place.",
            detail: nil
        ),
        OnboardingPage(
            icon: "camera.fill",
            iconGradient: [.blue, .cyan],
            title: "Photograph your pile",
            subtitle: "Just take a photo of your stacked logs.",
            detail: "Our AI (GPT-4o Vision) counts the individual logs automatically — including partially visible ones. You can always adjust the count before saving."
        ),
        OnboardingPage(
            icon: "chart.bar.fill",
            iconGradient: [.purple, .indigo],
            title: "Unlock WoodTrack Pro",
            subtitle: "Get the most out of your heating season.",
            detail: "Multiple piles · Cost tracking · Insights & CO₂ · Home widgets · Weather alerts\n\nOne-time purchase, no subscription."
        ),
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $currentPage) {
                ForEach(Array(pages.enumerated()), id: \.offset) { idx, page in
                    OnboardingPageView(page: page)
                        .tag(idx)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .ignoresSafeArea()

            // Navigation buttons
            VStack(spacing: 12) {
                if currentPage < pages.count - 1 {
                    Button(action: { withAnimation { currentPage += 1 } }) {
                        Text("Next")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 24)

                    Button("Skip") { onComplete() }
                        .foregroundColor(.secondary)
                        .font(.subheadline)
                } else {
                    Button(action: onComplete) {
                        Text("Get Started")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                LinearGradient(colors: [.purple, .indigo], startPoint: .leading, endPoint: .trailing),
                                in: RoundedRectangle(cornerRadius: 14)
                            )
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 24)
                }
            }
            .padding(.bottom, 60)
        }
    }
}

private struct OnboardingPage {
    let icon: String
    let iconGradient: [Color]
    let title: String
    let subtitle: String
    let detail: String?
}

private struct OnboardingPageView: View {
    let page: OnboardingPage

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: page.iconGradient.map { $0.opacity(0.15) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 130, height: 130)
                Image(systemName: page.icon)
                    .font(.system(size: 56))
                    .foregroundStyle(
                        LinearGradient(
                            colors: page.iconGradient,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            VStack(spacing: 12) {
                Text(page.title)
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)

                Text(page.subtitle)
                    .font(.title3)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 24)

                if let detail = page.detail {
                    Text(detail)
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 32)
                }
            }

            Spacer()
            Spacer()
        }
        .padding()
    }
}
