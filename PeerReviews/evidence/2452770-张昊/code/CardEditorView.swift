import SwiftUI

/// 编辑名片表单：课程字段录入、多值电话与邮箱行、分组展开、取消确认与显式保存。
/// 表单状态由 `CardEditorViewModel` 承载；本视图只渲染状态并转发操作。
struct CardEditorView: View {

    @State private var viewModel: CardEditorViewModel

    private let onSaved: () -> Void

    /// 采集确认页的取消由采集流程统一放弃草稿并关闭；手动路径保持既有 dismiss。
    private let onCaptureCancel: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    /// 当前获得键盘焦点的字段；供原生键盘工具栏“完成”收起键盘。
    @FocusState private var focusedField: Field?

    /// 表单字段焦点标识：标量字段，以及按行 UUID 区分的多值电话与邮箱字段。
    private enum Field: Hashable {
        case name
        case company
        case department
        case jobTitle
        case website
        case address
        case postalCode
        case notes
        case phone(UUID)
        case email(UUID)
    }

    /// 电话类别选项：手机、工作电话、传真。
    private let phoneKinds: [PhoneKind] = [.mobile, .office, .fax]

    init(
        viewModel: CardEditorViewModel,
        onSaved: @escaping () -> Void,
        onCaptureCancel: (() -> Void)? = nil
    ) {
        _viewModel = State(initialValue: viewModel)
        self.onSaved = onSaved
        self.onCaptureCancel = onCaptureCancel
    }

    var body: some View {
        @Bindable var viewModel = viewModel

        Form {
            if let evidence = viewModel.evidenceSummary {
                evidenceSection(evidence)
            }

            Section {
                TextField("姓名", text: $viewModel.name)
                    .focused($focusedField, equals: .name)
                    .accessibilityIdentifier("cardEditor.name")
            }

            Section("电话") {
                ForEach($viewModel.phoneRows) { $row in
                    phoneRow(row: $row)
                }
                Button("添加电话") {
                    viewModel.addPhoneRow()
                }
                .accessibilityIdentifier("cardEditor.addPhone")
            }

            Section("邮箱") {
                ForEach($viewModel.emailRows) { $row in
                    emailRow(row: $row)
                }
                Button("添加邮箱") {
                    viewModel.addEmailRow()
                }
                .accessibilityIdentifier("cardEditor.addEmail")
            }

            companySection
            moreSection

            if viewModel.isEditMode {
                notesSection
                tagsSection
            }

            if viewModel.isSaving {
                Section {
                    HStack(spacing: AppSpacing.row) {
                        ProgressView()
                        Text("正在保存")
                            .foregroundStyle(AppColor.secondaryText)
                    }
                    .accessibilityIdentifier("cardEditor.saving")
                }
            }

            if let message = viewModel.saveErrorMessage {
                Section {
                    Text(message)
                        .foregroundStyle(AppColor.destructive)
                        .accessibilityIdentifier("cardEditor.saveError")
                }
            }
        }
        .disabled(viewModel.isSaving)
        .accessibilityIdentifier("cardEditor.form")
        .autocorrectionDisabled()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(viewModel.isCaptureMode ? "确认名片" : "编辑名片")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("取消") {
                    handleCancel()
                }
                .accessibilityIdentifier("cardEditor.cancel")
                .disabled(viewModel.isSaving)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("保存") {
                    handleSave()
                }
                .accessibilityIdentifier("cardEditor.save")
                .disabled(viewModel.isSaving || viewModel.isCompleted || viewModel.isDiscarded)
            }
            if focusedField != nil {
                ToolbarItem(placement: .keyboard) {
                    Button("完成") {
                        focusedField = nil
                    }
                    .accessibilityIdentifier("cardEditor.dismissKeyboard")
                }
            }
        }
        .alert("警告", isPresented: $viewModel.showsDiscardConfirmation) {
            Button("放弃编辑", role: .destructive) {
                viewModel.discardChanges()
                finishCancel()
            }
            .accessibilityIdentifier("cardEditor.discard")
            Button("继续校对", role: .cancel) {
                viewModel.continueEditing()
            }
            .accessibilityIdentifier("cardEditor.continueEditing")
        } message: {
            Text("您要放弃编辑吗?")
        }
        .interactiveDismissDisabled(viewModel.isSaving)
    }

    // MARK: - 识别证据

    @ViewBuilder
    private func evidenceSection(_ evidence: CaptureEvidenceSummary) -> some View {
        Section("识别证据") {
            NavigationLink("查看原图") {
                CaptureEvidenceImageView(title: "原图", data: evidence.originalImageData)
            }
            .accessibilityIdentifier("cardEditor.evidence.original")

            NavigationLink("查看处理图") {
                CaptureEvidenceImageView(title: "处理图", data: evidence.processedImageData)
            }
            .accessibilityIdentifier("cardEditor.evidence.processed")

            NavigationLink("查看 OCR 原文") {
                CaptureEvidenceTextView(text: evidence.ocrRawText)
            }
            .accessibilityIdentifier("cardEditor.evidence.ocr")

            NavigationLink("查看初始解析") {
                CaptureEvidenceFieldsView(fields: evidence.initialFields)
            }
            .accessibilityIdentifier("cardEditor.evidence.initialFields")

            NavigationLink("查看解析来源") {
                CaptureEvidenceSourcesView(
                    unclassifiedLines: evidence.unclassifiedLines,
                    sources: evidence.sources
                )
            }
            .accessibilityIdentifier("cardEditor.evidence.sources")
        }
    }

    // MARK: - 分组

    @ViewBuilder
    private var companySection: some View {
        if viewModel.showsCompanyInfo {
            Section("公司信息") {
                TextField("公司", text: $viewModel.company)
                    .focused($focusedField, equals: .company)
                    .accessibilityIdentifier("cardEditor.company")
                TextField("部门", text: $viewModel.department)
                    .focused($focusedField, equals: .department)
                    .accessibilityIdentifier("cardEditor.department")
                TextField("职位", text: $viewModel.jobTitle)
                    .focused($focusedField, equals: .jobTitle)
                    .accessibilityIdentifier("cardEditor.jobTitle")
            }
        } else {
            Section {
                Button("添加公司信息") {
                    viewModel.expandCompanyInfo()
                }
                .accessibilityIdentifier("cardEditor.addCompanyInfo")
            }
        }
    }

    @ViewBuilder
    private var moreSection: some View {
        if viewModel.showsMoreInfo {
            Section("更多信息") {
                TextField("网页", text: $viewModel.website)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .website)
                    .accessibilityIdentifier("cardEditor.website")
                TextField("地址", text: $viewModel.address)
                    .focused($focusedField, equals: .address)
                    .accessibilityIdentifier("cardEditor.address")
                TextField("邮政编码", text: $viewModel.postalCode)
                    .keyboardType(.numbersAndPunctuation)
                    .focused($focusedField, equals: .postalCode)
                    .accessibilityIdentifier("cardEditor.postalCode")
            }
        } else {
            Section {
                Button("添加更多信息") {
                    viewModel.expandMoreInfo()
                }
                .accessibilityIdentifier("cardEditor.addMoreInfo")
            }
        }
    }

    // MARK: - 行

    /// 编辑模式的备注：空内容保存为 `nil`。
    private var notesSection: some View {
        Section("备注") {
            TextField("备注", text: $viewModel.notes, axis: .vertical)
                .lineLimit(3...6)
                .focused($focusedField, equals: .notes)
                .accessibilityIdentifier("cardEditor.notes")
        }
    }

    /// 编辑模式的标签：目录标签与记录现有标签的并集，可逐项切换。
    private var tagsSection: some View {
        Section("标签") {
            if viewModel.availableTags.isEmpty {
                Text("暂无标签，可在名片夹创建")
                    .foregroundStyle(AppColor.secondaryText)
                    .accessibilityIdentifier("cardEditor.tagsEmpty")
            } else {
                ForEach(viewModel.availableTags, id: \.self) { tag in
                    Toggle(isOn: Binding(
                        get: { viewModel.isTagSelected(tag) },
                        set: { selected in
                            if selected != viewModel.isTagSelected(tag) {
                                viewModel.toggleTag(tag)
                            }
                        }
                    )) {
                        Text(tag)
                    }
                    .accessibilityIdentifier("cardEditor.tag.\(tag)")
                }
            }
        }
    }

    private func phoneRow(row: Binding<PhoneInputRow>) -> some View {
        HStack(spacing: AppSpacing.row) {
            Picker(
                "类别",
                selection: Binding(
                    get: { row.wrappedValue.kind },
                    set: { viewModel.setPhoneKind($0, forRow: row.wrappedValue.id) }
                )
            ) {
                ForEach(phoneKinds, id: \.self) { kind in
                    Text(kind.displayName).tag(kind)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .accessibilityIdentifier("cardEditor.phoneKind.\(row.wrappedValue.id)")

            TextField("电话号码", text: row.number)
                .keyboardType(.phonePad)
                .focused($focusedField, equals: .phone(row.wrappedValue.id))
                .accessibilityIdentifier("cardEditor.phoneNumber.\(row.wrappedValue.id)")

            Button {
                viewModel.removePhoneRow(id: row.wrappedValue.id)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(AppColor.destructive)
                    .frame(minWidth: AppSpacing.controlHeight, minHeight: AppSpacing.controlHeight)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("删除电话")
            .accessibilityIdentifier("cardEditor.removePhone.\(row.wrappedValue.id)")
        }
    }

    private func emailRow(row: Binding<EmailInputRow>) -> some View {
        HStack(spacing: AppSpacing.row) {
            TextField("邮箱地址", text: row.address)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focusedField, equals: .email(row.wrappedValue.id))
                .accessibilityIdentifier("cardEditor.email.\(row.wrappedValue.id)")

            Button {
                viewModel.removeEmailRow(id: row.wrappedValue.id)
            } label: {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(AppColor.destructive)
                    .frame(minWidth: AppSpacing.controlHeight, minHeight: AppSpacing.controlHeight)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("删除邮箱")
            .accessibilityIdentifier("cardEditor.removeEmail.\(row.wrappedValue.id)")
        }
    }

    // MARK: - 交互

    /// 取消：未修改时直接返回；已修改时由 ViewModel 置确认标志。
    private func handleCancel() {
        if viewModel.requestCancel() {
            finishCancel()
        }
    }

    /// 采集模式交回流程统一放弃草稿并关闭；手动模式保持既有返回。
    private func finishCancel() {
        if let onCaptureCancel {
            onCaptureCancel()
        } else {
            dismiss()
        }
    }

    /// 显式保存：手动模式同步创建；采集模式异步 stage → commit，成功后关闭整个流程。
    private func handleSave() {
        if viewModel.isCaptureMode {
            guard !viewModel.isSaving else { return }
            Task {
                await viewModel.saveCapture()
                if viewModel.isCompleted {
                    onSaved()
                }
            }
        } else {
            viewModel.save()
            if viewModel.isCompleted {
                onSaved()
            }
        }
    }
}
