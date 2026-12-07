import SwiftUI

/// 采集流程容器：处理、预览校正、识别与人工确认共用同一尝试状态。
struct CaptureFlowView: View {

    @State private var viewModel: CaptureFlowViewModel

    private let onSaved: () -> Void
    private let onCancel: () -> Void
    private let onReselect: () -> Void

    init(
        viewModel: CaptureFlowViewModel,
        onSaved: @escaping () -> Void,
        onCancel: @escaping () -> Void,
        onReselect: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onSaved = onSaved
        self.onCancel = onCancel
        self.onReselect = onReselect
    }

    var body: some View {
        Group {
            switch viewModel.phase {
            case .processing:
                progressState("正在处理图像")
            case .preview:
                CapturePreviewView(viewModel: viewModel)
            case .recognizing:
                progressState("正在识别文字")
            case .failed(let message):
                failureState(message)
            case .review:
                if let editor = viewModel.reviewEditor {
                    CardEditorView(viewModel: editor, onSaved: onSaved) {
                        onCancel()
                    }
                } else {
                    progressState("正在准备确认")
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            if viewModel.phase != .review {
                ToolbarItem(placement: .topBarLeading) {
                    Button("取消") {
                        guard !viewModel.isSaving else { return }
                        onCancel()
                    }
                    .disabled(viewModel.isSaving)
                    .accessibilityIdentifier("capture.cancel")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("重新选择") { onReselect() }
                        .accessibilityIdentifier("capture.reselect")
                }
            }
        }
        .interactiveDismissDisabled(viewModel.isSaving)
        .onAppear {
            viewModel.start()
        }
    }

    private var title: String {
        switch viewModel.phase {
        case .processing: "处理中"
        case .preview: "校正名片"
        case .recognizing: "识别中"
        case .failed: "处理失败"
        case .review: "确认名片"
        }
    }

    private func progressState(_ message: String) -> some View {
        VStack(spacing: AppSpacing.section) {
            ProgressView()
            Text(message)
                .foregroundStyle(AppColor.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.groupedBackground)
        .accessibilityIdentifier("capture.progress")
    }

    private func failureState(_ message: String) -> some View {
        VStack(spacing: AppSpacing.section) {
            Spacer(minLength: 0)
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 36))
                .foregroundStyle(AppColor.secondaryText)
            Text(message)
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(AppColor.primaryText)
                .accessibilityIdentifier("capture.error")
            if viewModel.cancelCleanupPending {
                Button("重试取消") {
                    onCancel()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.action)
                .accessibilityIdentifier("capture.retryCancel")
            } else {
                Button("重试") {
                    viewModel.retry()
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColor.action)
                .accessibilityIdentifier("capture.retry")
            }
            Button("重新选择") {
                onReselect()
            }
            .accessibilityIdentifier("capture.reselect")
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.section)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.groupedBackground)
    }
}
