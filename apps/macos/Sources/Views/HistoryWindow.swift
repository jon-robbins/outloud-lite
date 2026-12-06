import OutloudKit
import OutloudUI
import SwiftUI

/// The history window (`docs/DESIGN.md` §"Screens": macOS history window).
struct HistoryWindow: View {
    let app: AppModel
    @State private var query = ""
    @State private var selection: HistoryEntry.ID?

    var body: some View {
        NavigationSplitView {
            HistoryList(
                history: app.history, period: app.settings.retentionPeriod, selection: $selection
            )
            .safeAreaInset(edge: .bottom) {
                if app.history.hasMore {
                    Button("Load More") { Task { await app.history.loadMore() } }
                        .padding()
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
        } detail: {
            if let entry = app.history.entries.first(where: { $0.id == selection }) {
                HistoryEntryDetail(entry: entry, history: app.history)
            } else {
                ContentUnavailableView("Select a result", systemImage: "text.quote")
            }
        }
        .searchable(text: $query)
        .task(id: query) {
            app.history.isVisible = true
            app.history.query = query
            await app.history.refresh()
        }
        .overlay(alignment: .bottom) {
            if let error = app.history.error { Text(error).padding() }
        }
        .onDisappear { app.history.close() }
    }
}
