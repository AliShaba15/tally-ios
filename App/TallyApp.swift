import Combine
import SwiftUI

@main
struct TallyApp: App {
    @State private var store = Store()
    @Environment(\.scenePhase) private var phase

    @ViewBuilder private var start: some View {
        if store.db.isSetUp { HomeView() } else { SetupView() }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                if let screen = UserDefaults.standard.string(forKey: "screen") {
                    DemoScreen(name: screen)
                } else {
                    start
                }
                #else
                start
                #endif
            }
            .environment(store)
            .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
                .receive(on: RunLoop.main)) { _ in store.refresh() }
            .alert("Couldn't save", isPresented: $store.saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your last change wasn't stored. Check that your iPhone has free space, then try again.")
            }
        }
        .onChange(of: phase) { _, new in
            if new == .active { store.refresh() }
        }
    }
}

#if DEBUG
/// Opens one screen directly, for simulator screenshots: -demo -screen avoid
private struct DemoScreen: View {
    let name: String
    @Environment(Store.self) private var store

    var body: some View {
        switch name {
        case "weekly": NavigationStack { DetailView(id: store.db.habits[0].id) }
        case "avoid": NavigationStack { DetailView(id: store.db.habits[1].id) }
        case "edit": EditView(habit: store.db.habits[0], today: store.today)
        case "setup": SetupView()
        default: HomeView()
        }
    }
}
#endif
