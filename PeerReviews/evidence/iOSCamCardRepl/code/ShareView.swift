//
//  ShareView.swift
//  CamCardRepl
//

import SwiftUI

/// The share destination: generates the vCard, presents the system share
/// sheet, and returns to the originating screen when sharing ends.
@MainActor
struct ShareView: View {
    @State private var viewModel: ShareViewModel
    private let cardID: UUID

    init(cardID: UUID, store: any CardStore, onFinish: @escaping () -> Void) {
        self.cardID = cardID
        let viewModel = ShareViewModel(cardID: cardID, store: store)
        viewModel.onFinish = onFinish
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        ZStack {
            AppColor.backgroundPrimary.color
                .ignoresSafeArea()
            ProgressView()
                .tint(AppColor.accent.color)
                .accessibilityIdentifier("share.progress")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("share.root.\(cardID.uuidString)")
        .toolbar(.hidden, for: .navigationBar)
        .overlay {
            if let message = viewModel.failureMessage {
                ExportFailureDialog(message: message, onDismiss: viewModel.dismissFailure)
            }
        }
        .sheet(
            isPresented: sheetBinding,
            onDismiss: { viewModel.sheetDismissed(completed: false) }
        ) {
            if let url = viewModel.shareFileURL {
                ActivityShareSheet(fileURL: url) { completed in
                    viewModel.sheetDismissed(completed: completed)
                }
            }
        }
        .task {
            viewModel.load()
            viewModel.share()
        }
    }

    private var sheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.shareFileURL != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.sheetDismissed(completed: false)
                }
            }
        )
    }
}
