//
//  AppRootView.swift
//  CamCardRepl
//

import SwiftUI

@MainActor
struct AppRootView: View {
    let store: any CardStore
    let captureServices: CaptureServices

    @State private var path: [HomeRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(store: store) { route in
                path.append(route)
            }
            .navigationDestination(for: HomeRoute.self) { route in
                switch route {
                case .search:
                    SearchView(store: store) { next in
                        path.append(next)
                    }
                case .groups:
                    GroupListView(store: store) { next in
                        path.append(next)
                    }
                case .cardDetails(let id):
                    CardDetailsView(cardID: id, store: store) { next in
                        path.append(next)
                    }
                case .addToGroup(let id):
                    AddToGroupView(cardID: id, store: store, onFinish: pop)
                case .groupCards(let filter):
                    GroupCardsView(filter: filter, store: store) { next in
                        path.append(next)
                    }
                case .notes(let id):
                    NoteListView(store: store, cardID: id) { next in
                        path.append(next)
                    }
                case .noteEditor(let id, let memoID):
                    NoteEditorView(store: store, cardID: id, memoID: memoID, onFinish: pop)
                case .share(let id):
                    ShareView(cardID: id, store: store, onFinish: pop)
                case .capture:
                    CaptureView(
                        services: captureServices,
                        onFinish: pop,
                        onCardSaved: openSavedCard
                    )
                case .editCard(let id):
                    EditCardView(cardID: id, store: store, onFinish: pop)
                }
            }
        }
    }

    private func pop() {
        guard !path.isEmpty else { return }
        path.removeLast()
    }

    /// A saved new card replaces the capture route with its Card Details, so
    /// Back returns Home with the current count and date group.
    private func openSavedCard(_ cardID: UUID) {
        if let last = path.indices.last, case .capture = path[last] {
            path[last] = .cardDetails(cardID)
        } else {
            path.append(.cardDetails(cardID))
        }
    }
}
