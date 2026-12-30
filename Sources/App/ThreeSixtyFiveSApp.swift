import SwiftUI

@main
struct ThreeSixtyFiveSApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        ZStack(alignment: .top) {
            if !store.prefs.hasCompletedOnboarding || store.activeProject == nil {
                OnboardingView()
            } else {
                MainTabView()
            }

            if let message = store.toastMessage {
                Text(message)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(Tokens.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Tokens.surfaceRaised)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Tokens.border, lineWidth: 1)
                    )
                    .cornerRadius(12)
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(999)
            }
        }
        .background(Tokens.bg.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: store.toastMessage)
    }
}

struct MainTabView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            CaptureView()
                .tabItem {
                    Label(AppStore.AppTab.capture.title, systemImage: AppStore.AppTab.capture.icon)
                }
                .tag(AppStore.AppTab.capture)

            JournalView()
                .tabItem {
                    Label(AppStore.AppTab.journal.title, systemImage: AppStore.AppTab.journal.icon)
                }
                .tag(AppStore.AppTab.journal)

            StudioView()
                .tabItem {
                    Label(AppStore.AppTab.studio.title, systemImage: AppStore.AppTab.studio.icon)
                }
                .tag(AppStore.AppTab.studio)

            SettingsView()
                .tabItem {
                    Label(AppStore.AppTab.settings.title, systemImage: AppStore.AppTab.settings.icon)
                }
                .tag(AppStore.AppTab.settings)
        }
        .tint(Tokens.accent)
    }
}
