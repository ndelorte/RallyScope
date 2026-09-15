import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            MatchesListView()
                .tabItem { Label("Partidos", systemImage: "sportscourt.fill") }

            PlayersListView()
                .tabItem { Label("Jugadores", systemImage: "person.2.fill") }
        }
        .tint(Theme.accent)
    }
}

#Preview {
    RootView()
}
