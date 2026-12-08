import SwiftUI

@main
struct PhotoCleanerApp: App {
    @StateObject private var library = PhotoLibrary()
    @StateObject private var trash = TrashStore()
    @StateObject private var keep = KeepStore()
    @StateObject private var notifications = NotificationManager()
    @StateObject private var themeManager = ThemeManager()
    @StateObject private var sources = SourceManager()
    @StateObject private var pro = ProStore()
    @StateObject private var sizes = SizeStore()

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(library)
                .environmentObject(trash)
                .environmentObject(keep)
                .environmentObject(notifications)
                .environmentObject(themeManager)
                .environmentObject(sources)
                .environmentObject(pro)
                .environmentObject(sizes)
                .preferredColorScheme(themeManager.theme.colorScheme)
                .task { await notifications.sync() }
                .task { await pro.refresh() }
                .task {
                    // Discarded items record their size, also when PhotoKit only knows it lazily.
                    trash.sizeLookup = { [sizes] asset in sizes.size(of: asset) }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await pro.refresh() }
            }
            if phase == .background {
                sources.iphone.flushCaches()
                sources.smb.flushCaches()
            }
        }
    }
}
