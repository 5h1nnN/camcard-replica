import SwiftUI
import UIKit

/// 名片详情：按稳定 `id` 回读当前记录，展示实际字段、备注与标签，
/// 提供证据与档案查看、编辑、删除与系统原生联系动作。
struct CardDetailView: View {

    @State private var viewModel: CardDetailViewModel
    @State private var isEditing = false
    @State private var editorViewModel: CardEditorViewModel?
    @State private var showsDeleteConfirmation = false
    @State private var presentedExport: CardVCardExport?
    @State private var activePresentationID: UUID?

    private let management: CardManagementServices
    private let onDeleted: (CardDeletionOutcome) -> Void
    private let onEdited: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// 生产与共享依赖入口：详情始终读取仓储中的当前记录。
    init(
        cardID: UUID,
        management: CardManagementServices,
        onDeleted: @escaping (CardDeletionOutcome) -> Void,
        onEdited: @escaping () -> Void
    ) {
        _viewModel = State(initialValue: CardDetailViewModel(
            cardID: cardID,
            repository: management.repository,
            media: management.media,
            deletion: management.deletion,
            export: management.vcardExport
        ))
        self.management = management
        self.onDeleted = onDeleted
        self.onEdited = onEdited
    }

    /// 兼容既有值副本构造：只构造内存依赖，不读写磁盘。
    init(card: BusinessCard) {
        let repository = InMemoryCardRepository()
        try? repository.create(card)
        self.init(
            cardID: card.id,
            management: CardManagementServices.makePreview(repository: repository),
            onDeleted: { _ in },
            onEdited: {}
        )
    }

    var body: some View {
        Group {
            if viewModel.isMissing {
                missingState
            } else if let card = viewModel.card {
                detailForm(card)
                    .allowsHitTesting(!viewModel.isExportBlocking)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(AppColor.groupedBackground)
        .onAppear { viewModel.load() }
        .navigationTitle("名片详情")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(viewModel.isExportBlocking)
        .accessibilityIdentifier("cardDetail.view")
        .toolbar {
            if viewModel.card != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        beginEditing()
                    } label: {
                        Image(systemName: "pencil")
                    }
                    .accessibilityLabel("编辑名片")
                    .accessibilityIdentifier("cardDetail.edit")
                    .disabled(viewModel.isExportBlocking)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .destructive) {
                        showsDeleteConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("删除名片")
                    .accessibilityIdentifier("cardDetail.delete")
                    .disabled(viewModel.isExportBlocking)
                }
            }
        }
        .navigationDestination(isPresented: $isEditing) {
            if let editorViewModel {
                CardEditorView(viewModel: editorViewModel) {
                    viewModel.load()
                    onEdited()
                    isEditing = false
                }
            }
        }
        .alert("删除名片", isPresented: $showsDeleteConfirmation) {
            Button("取消", role: .cancel) {}
                .accessibilityIdentifier("cardDetail.deleteCancel")
            Button("删除", role: .destructive) {
                deleteCard()
            }
            .accessibilityIdentifier("cardDetail.deleteConfirm")
        } message: {
            Text("删除后无法恢复")
        }
        .onChange(of: viewModel.exportPhase) { _, phase in
            guard case .sharing(let export) = phase else { return }
            activePresentationID = export.id
            presentedExport = export
        }
        .sheet(item: $presentedExport, onDismiss: handleShareDismiss) { export in
            VCardShareSheet(export: export) { id in
                requestClosePresentation(id: id)
            }
        }
    }

    // MARK: - 内容

    @ViewBuilder
    private func detailForm(_ card: BusinessCard) -> some View {
        Form {
            if let name = card.fields.name {
                labeledRow("姓名", name)
            }
            if let company = card.fields.company {
                labeledRow("公司", company)
            }
            if let department = card.fields.department {
                labeledRow("部门", department)
            }
            if let jobTitle = card.fields.jobTitle {
                labeledRow("职位", jobTitle)
            }

            if !card.fields.phones.isEmpty {
                Section("电话") {
                    ForEach(Array(card.fields.phones.indices), id: \.self) { index in
                        let phone = card.fields.phones[index]
                        actionRow(
                            phone.kind.displayName,
                            phone.number,
                            url: CardContactAction.telephoneURL(for: phone.number)
                        )
                        .accessibilityIdentifier("cardDetail.phone.\(index)")
                    }
                }
            }

            if !card.fields.emails.isEmpty {
                Section("邮箱") {
                    ForEach(Array(card.fields.emails.indices), id: \.self) { index in
                        let email = card.fields.emails[index]
                        actionRow(
                            "邮箱",
                            email.address,
                            url: CardContactAction.mailtoURL(for: email.address)
                        )
                        .accessibilityIdentifier("cardDetail.email.\(index)")
                    }
                }
            }

            if let website = card.fields.website {
                actionRow(
                    "网页",
                    website,
                    url: CardContactAction.websiteURL(for: website)
                )
                .accessibilityIdentifier("cardDetail.website")
            }
            if let address = card.fields.address {
                labeledRow("地址", address)
            }
            if let postalCode = card.fields.postalCode {
                labeledRow("邮政编码", postalCode)
            }
            if !card.tags.isEmpty {
                labeledRow("标签", card.tags.joined(separator: "、"))
                    .accessibilityIdentifier("cardDetail.tags")
            }
            if let notes = card.notes {
                labeledRow("备注", notes)
                    .accessibilityIdentifier("cardDetail.notes")
            }

            exportSection

            if let recognition = card.recognition {
                evidenceSection(recognition)
                    .disabled(viewModel.isExportBlocking)
            }

            if let message = viewModel.deleteErrorMessage {
                Section {
                    Text(message)
                        .foregroundStyle(AppColor.destructive)
                        .accessibilityIdentifier("cardDetail.deleteError")
                }
            }
        }
        .accessibilityIdentifier("cardDetail.form")
    }

    @ViewBuilder
    private func evidenceSection(_ recognition: CardRecognitionEvidence) -> some View {
        Section("识别证据") {
            NavigationLink("查看原图") {
                CardDetailEvidenceImagePage(title: "原图", role: .original, viewModel: viewModel)
            }
            .accessibilityIdentifier("cardDetail.evidence.original")

            NavigationLink("查看处理图") {
                CardDetailEvidenceImagePage(title: "处理图", role: .processed, viewModel: viewModel)
            }
            .accessibilityIdentifier("cardDetail.evidence.processed")

            NavigationLink("查看 OCR 原文") {
                CaptureEvidenceTextView(text: recognition.ocrRawText)
            }
            .accessibilityIdentifier("cardDetail.evidence.ocr")

            NavigationLink("查看初始解析") {
                CaptureEvidenceFieldsView(fields: recognition.initialParsedFields)
            }
            .accessibilityIdentifier("cardDetail.evidence.initialFields")

            NavigationLink("查看识别档案") {
                CardArchiveView(viewModel: viewModel)
            }
            .accessibilityIdentifier("cardDetail.evidence.archive")
        }
    }

    private var missingState: some View {
        VStack(spacing: AppSpacing.section) {
            Image(systemName: "person.crop.rectangle.badge.xmark")
                .font(.system(size: 40))
                .foregroundStyle(AppColor.secondaryText)
            Text("名片不可用")
                .font(.headline)
                .foregroundStyle(AppColor.primaryText)
                .accessibilityIdentifier("cardDetail.missing")
            Button("返回名片夹") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("cardDetail.back")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - 导出

    @ViewBuilder
    private var exportSection: some View {
        Section {
            Button {
                Task { await viewModel.exportCurrentCard() }
            } label: {
                HStack(spacing: AppSpacing.row) {
                    Image(systemName: "square.and.arrow.up")
                    Text("导出联系人")
                    Spacer(minLength: 0)
                    if case .preparing = viewModel.exportPhase {
                        ProgressView()
                    }
                }
                .frame(minHeight: AppSpacing.controlHeight)
            }
            .disabled(viewModel.isExportBlocking)
            .accessibilityIdentifier("cardDetail.export")

            if case .failed(let message) = viewModel.exportPhase {
                VStack(alignment: .leading, spacing: AppSpacing.row) {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(AppColor.destructive)
                        .accessibilityIdentifier("cardDetail.exportError")
                    Button("重试") {
                        Task { await viewModel.exportCurrentCard() }
                    }
                    .accessibilityIdentifier("cardDetail.exportRetry")
                }
            }
        }
    }

    // MARK: - 行

    private func labeledRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.section) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(AppColor.secondaryText)
                .frame(width: 72, alignment: .leading)
            Text(value)
                .font(.body)
                .foregroundStyle(AppColor.primaryText)
            Spacer(minLength: 0)
        }
    }

    /// 只在 URL 有效时把取值呈现为可点击操作；无效值保持纯文本。
    private func actionRow(_ label: String, _ value: String, url: URL?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.section) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(AppColor.secondaryText)
                .frame(width: 72, alignment: .leading)
            if let url {
                Text(value)
                    .font(.body)
                    .foregroundStyle(AppColor.action)
                    .multilineTextAlignment(.leading)
                    .onTapGesture { openURL(url) }
                Button { openURL(url) } label: {
                    Image(systemName: "arrow.up.right.square")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("打开\(label) \(value)")
            } else {
                Text(value)
                    .font(.body)
                    .foregroundStyle(AppColor.primaryText)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: - 交互

    private func beginEditing() {
        guard let card = viewModel.card else { return }
        editorViewModel = CardEditorViewModel(
            repository: management.repository,
            existingCard: card,
            tagCatalog: management.tagCatalog
        )
        isEditing = true
    }

    private func deleteCard() {
        Task {
            if let outcome = await viewModel.delete() {
                onDeleted(outcome)
                dismiss()
            }
        }
    }

    /// 原生分享回调只请求关闭自身会话；迟到旧回调不关闭当前分享。
    private func requestClosePresentation(id: UUID) {
        guard activePresentationID == id else { return }
        presentedExport = nil
    }

    /// 外层 sheet 实际关闭后同步捕获本次标识，再等待清理完成。
    private func handleShareDismiss() {
        let finishedID = activePresentationID
        activePresentationID = nil
        guard let finishedID else { return }
        Task {
            await viewModel.finishExport(id: finishedID)
        }
    }
}

// MARK: - 证据图像页

/// 详情证据图像：异步读取，失败提供重试，不显示占位图像。
private struct CardDetailEvidenceImagePage: View {

    let title: String
    let role: CardImageReference.Role
    let viewModel: CardDetailViewModel

    var body: some View {
        Group {
            switch viewModel.imageState(for: role) {
            case .idle, .loading:
                ProgressView("正在读取图像")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded(let data):
                CaptureEvidenceImageView(title: title, data: data)
            case .failed:
                VStack(spacing: AppSpacing.section) {
                    Text("图像无法读取")
                        .font(.headline)
                        .foregroundStyle(AppColor.primaryText)
                    Button("重试") {
                        Task { await viewModel.retryImage(role: role) }
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier("cardDetail.retryImage")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(AppColor.groupedBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.loadImage(role: role)
        }
        .accessibilityIdentifier("cardDetail.evidence.image.\(role.rawValue)")
    }
}
