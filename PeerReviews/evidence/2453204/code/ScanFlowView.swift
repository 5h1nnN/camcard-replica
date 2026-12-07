//
//  ScanFlowView.swift
//  BusinessCardScanner
//
//  Full-screen host for the scan state machine. Each stage maps to a view; the
//  transitions are driven entirely by ScanFlowModel so the same state machine
//  can be exercised headlessly in tests.
//

import SwiftUI

struct ScanFlowView: View {
    @EnvironmentObject private var flow: ScanFlowModel
    @Environment(\.dismiss) private var dismiss

    var startsWithImport: Bool = false
    var onSaved: (BusinessCard) -> Void

    @State private var showPhotoPicker = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            stageContent
        }
        .animation(.easeInOut(duration: 0.22), value: flow.stage)
        .task { await start() }
        .sheet(isPresented: $showPhotoPicker) {
            PhotoLibraryPicker(
                onPicked: { image in
                    showPhotoPicker = false
                    Task { await flow.handleCaptured(image) }
                },
                onCancel: { showPhotoPicker = false }
            )
            .ignoresSafeArea()
        }
        .alert("保存失败", isPresented: Binding(
            get: { flow.errorMessage != nil },
            set: { if !$0 { flow.errorMessage = nil } }
        )) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(flow.errorMessage ?? "")
        }
    }

    @ViewBuilder
    private var stageContent: some View {
        switch flow.stage {
        case .sourceSelection:
            ProgressView().tint(.white)

        case .camera:
            CameraStageView(flow: flow, onClose: close, onImport: importFromLibrary)
                .transition(.opacity)

        case .cameraDenied(let access):
            CameraDeniedView(
                access: access,
                onOpenSettings: { SystemSettings.open() },
                onImport: importFromLibrary,
                onUseSample: useSampleCard,
                onClose: close
            )

        case .photoDenied(let access):
            PhotoDeniedView(
                access: access,
                onOpenSettings: { SystemSettings.open() },
                onClose: close
            )

        case .crop:
            if let image = flow.originalImage {
                CropView(
                    image: image,
                    autoDetected: flow.detectedQuad != nil,
                    quad: Binding(
                        get: { flow.quad },
                        set: { flow.updateQuad($0) }
                    ),
                    onRetake: { flow.retake() },
                    onConfirm: { Task { await flow.confirmCrop() } },
                    onReset: { flow.resetQuadToDetection() },
                    onCancel: close
                )
            }

        case .processing(let step):
            ProcessingView(step: step, image: flow.processedImage ?? flow.originalImage)

        case .review:
            ReviewView(
                flow: flow,
                onSaved: { card in
                    onSaved(card)
                    dismiss()
                },
                onRetake: { flow.retake() },
                onCancel: close
            )

        case .unrecognized(let message):
            UnrecognizedView(
                message: message,
                onRetake: { flow.retake() },
                onManualEntry: { flow.enterManualEntry() },
                onCancel: close
            )

        case .saved:
            Color.black.ignoresSafeArea()
        }
    }

    private func start() async {
        flow.cancel()
        if startsWithImport {
            let allowed = await flow.requestPhotoAccess()
            if allowed { showPhotoPicker = true }
        } else {
            await flow.beginScan()
        }
    }

    private func useSampleCard() {
        #if DEBUG
        Task { await flow.useSampleCard() }
        #endif
    }

    private func importFromLibrary() {
        Task {
            let allowed = await flow.requestPhotoAccess()
            if allowed { showPhotoPicker = true }
        }
    }

    private func close() {
        flow.cancel()
        dismiss()
    }
}
