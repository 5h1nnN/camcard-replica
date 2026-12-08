//
//  ContentView.swift
//  CamCardReplica
//
//  Created by Makoto Wu on 2026/10/29.
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @State private var navigation: AppNavigationModel
    @State private var importSession: CardImportSession

    init() {
        let isUITesting = ProcessInfo.processInfo.arguments.contains("-UITesting")
        _navigation = State(initialValue: AppNavigationModel(initialStage: isUITesting ? .login : .launch))
        if isUITesting {
            let fixtureRecognizer: @Sendable (Data) async -> BusinessCardRecognitionResult = { data in
                BusinessCardRecognitionResult(imageData: data, rawText: BusinessCardDraft.fixture.ocrRawText,
                                              draft: .fixture, didApplyPerspectiveCorrection: false,
                                              selectedSource: .original, originalRawText: BusinessCardDraft.fixture.ocrRawText,
                                              correctedRawText: "", issues: [], didFailRecognition: false)
            }
            _importSession = State(initialValue: CardImportSession(recognizeImage: fixtureRecognizer, recognizeConfirmedImage: fixtureRecognizer))
        } else {
            _importSession = State(initialValue: CardImportSession())
        }
    }

    var body: some View {
        @Bindable var navigation = navigation

        Group {
            switch navigation.stage {
            case .launch:
                LaunchView {
                    withAnimation(.easeInOut(duration: 0.35)) {
                        navigation.stage = .login
                    }
                }
            case .login:
                LoginView()
            case .main:
                NavigationStack(path: $navigation.path) {
                    MainTabView()
                        .navigationDestination(for: AppRoute.self) { route in
                            destination(for: route)
                        }
                }
            }
        }
        .environment(navigation)
        .environment(importSession)
        .sheet(item: $navigation.placeholderAction) { action in
            PlaceholderSheet(action: action)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .capture:
            CaptureView()
        case .review:
            CardReviewView()
        case .saveResult:
            SaveResultView()
        case let .cardDetail(id):
            CardDetailView(cardID: id)
        case .groupManagement:
            GroupManagementView()
        case let .groupAssignment(cardID):
            GroupAssignmentView(cardID: cardID)
        case let .groupCards(filter):
            GroupCardsView(filter: filter)
        }
    }
}

#Preview {
    ContentView()
        .preferredColorScheme(.light)
        .modelContainer(for: [BusinessCard.self, CardGroup.self], inMemory: true)
}
