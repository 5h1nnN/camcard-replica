import Foundation
import SwiftUI
import PhotosUI

/// 名片夹根界面：真实计数、空状态、最小内存搜索、列表行与详情导航，以及添加名片入口。
/// 列表数据全部来自 ViewModel，生产路径不内置任何演示名片。
struct CardHolderView: View {

    @State private var viewModel: CardHolderViewModel
    @State private var isPresentingAddFlow = false
    @State private var isPresentingTagManager = false

    private let captureServices: CardCaptureServices?
    private let management: CardManagementServices

    init(
        repository: CardRepository,
        captureServices: CardCaptureServices? = nil,
        management: CardManagementServices? = nil
    ) {
        let services = management ?? CardManagementServices.makePreview(repository: repository)
        _viewModel = State(initialValue: CardHolderViewModel(
            repository: repository,
            tagCatalog: services.tagCatalog
        ))
        self.captureServices = captureServices
        self.management = services
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                tagFilterBar
                countHeader
                content
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AppColor.groupedBackground)
            .navigationTitle("名片夹")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingAddFlow = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("添加名片")
                    .accessibilityIdentifier("cardholder.addButton")
                }
            }
            .sheet(isPresented: $isPresentingAddFlow) {
                AddCardFlowView(
                    holderViewModel: viewModel,
                    captureServices: captureServices
                )
            }
            .sheet(isPresented: $isPresentingTagManager) {
                TagManagementView(
                    repository: management.repository,
                    cardTags: management.cardTags,
                    onChange: { viewModel.refreshAfterMutation() }
                )
            }
            .alert("提示", isPresented: managementNoticeBinding) {
                Button("好") {
                    viewModel.dismissManagementNotice()
                }
            } message: {
                Text(viewModel.managementNotice ?? "")
            }
        }
    }

    private var managementNoticeBinding: Binding<Bool> {
        Binding(
            get: { viewModel.managementNotice != nil },
            set: { presented in
                if !presented {
                    viewModel.dismissManagementNotice()
                }
            }
        )
    }

    // MARK: - 搜索与计数

    private var searchField: some View {
        HStack(spacing: AppSpacing.row) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(AppColor.secondaryText)
            TextField("请输入姓名/公司/职位搜索", text: $viewModel.searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("cardholder.searchField")
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(AppColor.secondaryText)
                }
                .accessibilityLabel("清空搜索")
                .accessibilityIdentifier("cardholder.clearSearchField")
            }
        }
        .padding(.horizontal, AppSpacing.section)
        .frame(minHeight: AppSpacing.controlHeight)
        .background(AppColor.groupedSurface, in: RoundedRectangle(cornerRadius: AppSpacing.cornerRadius))
        .padding(.horizontal, AppSpacing.screen)
        .padding(.vertical, AppSpacing.row)
    }

    private var countHeader: some View {
        HStack(spacing: AppSpacing.row) {
            Text("名片（\(viewModel.totalCount)张）")
                .font(.headline)
                .foregroundStyle(AppColor.primaryText)
                .accessibilityIdentifier("cardholder.count")
            if viewModel.isFiltering {
                Text("结果 \(viewModel.resultCount) 张")
                    .font(.footnote)
                    .foregroundStyle(AppColor.secondaryText)
                    .accessibilityIdentifier("cardholder.resultCount")
            }
            Spacer()
        }
        .padding(.horizontal, AppSpacing.screen)
        .padding(.bottom, AppSpacing.row)
    }

    // MARK: - 标签筛选

    private var tagFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.row) {
                filterChip("全部", isSelected: viewModel.selectedTag == nil) {
                    viewModel.clearTagFilter()
                }
                .accessibilityIdentifier("cardholder.tagFilter.all")

                ForEach(viewModel.allTags, id: \.self) { tag in
                    filterChip(tag, isSelected: viewModel.selectedTag.map { TagName.matches($0, tag) } ?? false) {
                        viewModel.selectTag(tag)
                    }
                    .accessibilityIdentifier("cardholder.tagFilter.\(tag)")
                }

                Button {
                    isPresentingTagManager = true
                } label: {
                    Label("管理标签", systemImage: "tag")
                        .font(.footnote)
                        .padding(.horizontal, AppSpacing.section)
                        .frame(minHeight: 32)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("cardholder.manageTags")
            }
            .padding(.horizontal, AppSpacing.screen)
        }
        .padding(.bottom, AppSpacing.row)
    }

    private func filterChip(_ title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.footnote)
                .foregroundStyle(isSelected ? Color.white : AppColor.primaryText)
                .padding(.horizontal, AppSpacing.section)
                .frame(minHeight: 32)
                .background(
                    isSelected ? AppColor.action : AppColor.groupedSurface,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 内容分支

    @ViewBuilder
    private var content: some View {
        if viewModel.hasNoCards {
            emptyState
        } else if viewModel.hasNoSearchResults {
            noMatchState
        } else {
            cardList
        }
    }

    private var emptyState: some View {
        VStack(spacing: AppSpacing.section) {
            Spacer(minLength: 0)
            Image(systemName: "person.crop.rectangle.stack")
                .font(.system(size: 44))
                .foregroundStyle(AppColor.secondaryText)
            Text("暂无名片")
                .font(.headline)
                .foregroundStyle(AppColor.primaryText)
            Text("点击右上角加号添加第一张名片")
                .font(.footnote)
                .foregroundStyle(AppColor.secondaryText)
            Button {
                isPresentingAddFlow = true
            } label: {
                Text("添加名片")
                    .font(.body)
                    .padding(.horizontal, AppSpacing.section)
                    .frame(minHeight: AppSpacing.controlHeight)
            }
            .buttonStyle(.borderedProminent)
            .tint(AppColor.action)
            .accessibilityIdentifier("cardholder.emptyAddButton")
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var noMatchState: some View {
        VStack(spacing: AppSpacing.section) {
            Spacer(minLength: 0)
            Image(systemName: "magnifyingglass")
                .font(.system(size: 36))
                .foregroundStyle(AppColor.secondaryText)
            Text("无搜索结果")
                .font(.headline)
                .foregroundStyle(AppColor.primaryText)
            Button("清除筛选") {
                viewModel.clearAllFilters()
            }
            .accessibilityIdentifier("cardholder.clearSearch")
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var cardList: some View {
        List {
            ForEach(Array(viewModel.filteredCards.enumerated()), id: \.element.id) { index, card in
                NavigationLink {
                    CardDetailView(
                        cardID: card.id,
                        management: management,
                        onDeleted: { outcome in
                            viewModel.handleDeletionOutcome(outcome)
                        },
                        onEdited: {
                            viewModel.refreshAfterMutation()
                        }
                    )
                } label: {
                    cardRow(card)
                }
                .accessibilityIdentifier("cardholder.row.\(index)")
                .listRowBackground(AppColor.groupedSurface)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(AppColor.groupedBackground)
        .accessibilityIdentifier("cardholder.list")
    }

    private func cardRow(_ card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(card.listTitle)
                .font(.body)
                .foregroundStyle(AppColor.primaryText)
            if let subtitle = card.listSubtitle {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(AppColor.secondaryText)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 列表行的可用摘要

private extension BusinessCard {

    /// 列表行主文本：优先实际存在的姓名，其次公司、职位，回退到首条电话或邮箱。
    /// 没有可用文本时用真实创建时间，不生成“未命名”之类的字段。
    var listTitle: String {
        if let value = firstNonBlank(fields.name) { return value }
        if let value = firstNonBlank(fields.company) { return value }
        if let value = firstNonBlank(fields.jobTitle) { return value }
        if let value = firstNonBlank(fields.phones.first?.number) { return value }
        if let value = firstNonBlank(fields.emails.first?.address) { return value }
        return createdAt.formatted(date: .numeric, time: .shortened)
    }

    /// 列表行次文本：第一个与主文本不同的可用取值；没有则不显示占位。
    var listSubtitle: String? {
        let title = listTitle
        let candidates: [String?] = [
            fields.company,
            fields.jobTitle,
            fields.department,
            fields.phones.first?.number,
            fields.emails.first?.address,
            fields.website,
        ]
        for candidate in candidates {
            if let value = firstNonBlank(candidate), value != title { return value }
        }
        return nil
    }

    private func firstNonBlank(_ value: String?) -> String? {
        guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return value
    }
}

// MARK: - 添加名片流程（单一 sheet）

/// 单一 sheet 内的添加流程：拍照、相册或手动录入。
/// 采集与手动共用同一仓储；保存成功关闭整个 sheet 并刷新名片夹。
struct AddCardFlowView: View {

    let holderViewModel: CardHolderViewModel
    let captureServices: CardCaptureServices?

    @Environment(\.dismiss) private var dismiss
    @State private var path: [Route] = []
    @State private var editorViewModel: CardEditorViewModel?
    @State private var captureViewModel: CaptureFlowViewModel?
    @State private var photoSelection: PhotosPickerItem?
    @State private var photoLoadTask: Task<Void, Never>?
    @State private var photoLoadGeneration = UUID()
    @State private var photoError: String?
    @State private var isActive = true
    @State private var isPresentingCamera = false
    @State private var pendingCameraData: Data?

    private enum Route: Hashable {
        case manualEntry
        case capture
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if captureServices != nil {
                    Button {
                        invalidatePhotoLoad()
                        isPresentingCamera = true
                    } label: {
                        Label("拍照识别", systemImage: "camera")
                    }
                    .accessibilityIdentifier("addCard.camera")

                    PhotosPicker(
                        selection: $photoSelection,
                        matching: .images,
                        photoLibrary: .shared()
                    ) {
                        Label("从相册导入", systemImage: "photo.on.rectangle")
                    }
                    .accessibilityIdentifier("addCard.photoImport")
                    .onChange(of: photoSelection) { _, newValue in
                        loadPhoto(newValue)
                    }

                    if let photoError {
                        Text(photoError)
                            .font(.footnote)
                            .foregroundStyle(AppColor.destructive)
                            .accessibilityIdentifier("addCard.photoError")
                    }
                }

                Button {
                    invalidatePhotoLoad()
                    editorViewModel = holderViewModel.makeEditorViewModel()
                    path.append(.manualEntry)
                } label: {
                    Label("手动输入名片", systemImage: "square.and.pencil")
                }
                .accessibilityIdentifier("addCard.manualEntry")
            }
            .navigationTitle("添加名片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if path.isEmpty {
                        Button("取消") {
                            dismiss()
                        }
                        .accessibilityIdentifier("addCard.cancel")
                    }
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .manualEntry:
                    if let editorViewModel {
                        CardEditorView(viewModel: editorViewModel) {
                            holderViewModel.refreshAfterSave()
                            dismiss()
                        }
                    }
                case .capture:
                    if let captureViewModel {
                        CaptureFlowView(
                            viewModel: captureViewModel,
                            onSaved: {
                                holderViewModel.refreshAfterSave()
                                dismiss()
                            },
                            onCancel: {
                                Task {
                                    if await captureViewModel.cancel() {
                                        dismiss()
                                    }
                                }
                            },
                            onReselect: {
                                Task {
                                    if await captureViewModel.cancel() {
                                        self.captureViewModel = nil
                                        path = []
                                    }
                                }
                            }
                        )
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isPresentingCamera, onDismiss: {
            guard let data = pendingCameraData else { return }
            pendingCameraData = nil
            startCapture(with: data)
        }) {
            CameraCaptureView(
                onCaptured: { data in
                    pendingCameraData = data
                    isPresentingCamera = false
                },
                onCancel: {
                    pendingCameraData = nil
                    isPresentingCamera = false
                }
            )
        }
        .interactiveDismissDisabled(!path.isEmpty && (editorViewModel?.isDirty == true || captureViewModel != nil))
        .onAppear {
            isActive = true
        }
        .onChange(of: isPresentingCamera) { _, presented in
            if !presented {
                isActive = true
            }
        }
        .onDisappear {
            isActive = false
            photoLoadTask?.cancel()
        }
    }

    // MARK: - 相册导入

    /// 选择代次与页面活动状态共同保护 `loadTransferable` 的迟到回调。
    private func loadPhoto(_ item: PhotosPickerItem?) {
        photoLoadTask?.cancel()
        let generation = UUID()
        photoLoadGeneration = generation

        guard let item else {
            // 关闭选择器但未选择时，不清除已有图像与流程状态。
            return
        }

        photoError = nil

        photoLoadTask = Task { @MainActor in
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw PhotoImportError.unreadable
                }
                guard !Task.isCancelled, isActive, photoLoadGeneration == generation else { return }
                startCapture(with: data)
                photoSelection = nil
            } catch {
                guard !Task.isCancelled, isActive, photoLoadGeneration == generation else { return }
                photoError = "无法读取所选照片，请重新选择"
            }
        }
    }

    private func invalidatePhotoLoad() {
        photoLoadTask?.cancel()
        photoLoadGeneration = UUID()
    }

    private func startCapture(with data: Data) {
        guard isActive, let captureServices else { return }
        let viewModel = CaptureFlowViewModel(
            services: captureServices,
            sourceImageData: data
        )
        captureViewModel = viewModel
        path.append(.capture)
    }
}

private enum PhotoImportError: Error {
    case unreadable
}
