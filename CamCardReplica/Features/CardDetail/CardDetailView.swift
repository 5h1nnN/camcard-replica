import SwiftUI
import SwiftData

struct CardDetailView: View {
    let cardID: UUID
    @Environment(AppNavigationModel.self) private var navigation
    @Environment(CardImportSession.self) private var importSession
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL
    @Query private var cards: [BusinessCard]
    @Query(sort: \CardGroup.sortOrder) private var groups: [CardGroup]
    @State private var demoIsFavorite = false
    @State private var showsDeleteConfirmation = false
    @State private var operationError: String?
    @State private var isExportingContact = false
    @State private var contactExportNotice: ContactExportNotice?
    @State private var showsImages = false
    @State private var showsPhoneChoice = false
    @State private var contactActionFailure: CardContactActionFailure?
    @State private var isOpeningContactAction = false
    @State private var editsAfterDismissal = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                AppColors.primaryDark
                    .frame(height: detailHeroHeight)
                VStack(spacing: 0) {
                    detailHeader
                    identityCard
                        .padding(.horizontal, 12)
                        .padding(.top, 18)
                }
            }

            ScrollView {
                LazyVStack(spacing: 12) {
                    quickActions
                    imagePreviewButton
                    metadataSection
                    contactSection
                }
                .padding(.bottom, 18)
            }

            bottomActions
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .background(.white)
                .overlay(alignment: .top) { Divider() }
        }
        .background(AppColors.pageBackground)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
        .screenIdentifier("screen.detail")
        .contactExportAlert(notice: $contactExportNotice)
        .fullScreenCover(isPresented: $showsImages, onDismiss: editAfterDismissal) {
            CardImageGalleryView(references: storedCard.map(CardDetailImageReference.references(for:)) ?? []) {
                editsAfterDismissal = true
                showsImages = false
            }
        }
        .sheet(item: $contactActionFailure, onDismiss: editAfterDismissal) { failure in
            CardContactActionFailureView(failure: failure) {
                editsAfterDismissal = true
                contactActionFailure = nil
            }
        }
        .confirmationDialog("选择电话号码", isPresented: $showsPhoneChoice, titleVisibility: .visible) {
            ForEach(availablePhones) { phone in
                Button("\(phone.kind.title)：\(phone.value)") { perform(.init(kind: .phone, value: phone.value)) }
            }
            Button("取消", role: .cancel) {}
        }
        .confirmationDialog(
            "删除这张名片？",
            isPresented: $showsDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("删除名片", role: .destructive) {
                deleteCard()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("名片信息和本地原图都会被删除，此操作无法撤销。")
        }
        .alert("操作失败", isPresented: Binding(
            get: { operationError != nil },
            set: { if !$0 { operationError = nil } }
        )) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text(operationError ?? "请稍后重试。")
        }
    }

    private var detailHeader: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.title3.weight(.semibold))
                    .frame(width: 44, height: 44)
            }
            .accessibilityIdentifier("core.detail.back")

            Text("名片详情")
                .font(.title3.weight(.semibold))
            Spacer()
            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "star.fill" : "star")
                    .font(.title3)
                    .foregroundStyle(isFavorite ? .yellow : .white)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(isFavorite ? "取消收藏" : "收藏")
            .accessibilityIdentifier("core.detail.favorite")
            Button {
                if storedCard != nil {
                    showsDeleteConfirmation = true
                } else {
                    placeholder("moreMenu", "更多操作", "ellipsis")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
                    .frame(width: 44, height: 44)
            }
            .accessibilityIdentifier(storedCard == nil ? "placeholder.detail.moreMenu" : "core.detail.moreMenu")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 4)
        .frame(height: 56)
    }

    private var identityCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            identityHeader

            VStack(alignment: .leading, spacing: 10) {
                Label(display(availablePhones.first?.value ?? "", fallback: "未填写电话"), systemImage: "phone.fill")
                Label(display(currentDraft.address, fallback: "未填写地址"), systemImage: "mappin.and.ellipse")
                    .lineLimit(2)
            }
            .font(.subheadline)
            .foregroundStyle(AppColors.textSecondary)
        }
        .appCard(padding: 16)
    }

    @ViewBuilder
    private var identityHeader: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 14) {
                    DemoAvatar(initials: initials, size: 68, color: .purple)
                    identityText
                }
                recognitionBadge
            }
        } else {
            HStack(alignment: .top, spacing: 14) {
                DemoAvatar(initials: initials, size: 68, color: .purple)
                identityText
                Spacer()
                recognitionBadge
            }
        }
    }

    private var identityText: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(display(currentDraft.name, fallback: "未填写姓名"))
                .font(.title2.weight(.semibold))
                .lineLimit(2)
            Text(display(currentDraft.jobTitle, fallback: "未填写职位"))
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
                .lineLimit(2)
            Text(display(currentDraft.company, fallback: "未填写公司"))
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .lineLimit(2)
        }
    }

    private var recognitionBadge: some View {
        Label("识别完成", systemImage: "checkmark.circle.fill")
            .font(.caption.weight(.medium))
            .foregroundStyle(AppColors.success)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(AppColors.success.opacity(0.1), in: Capsule())
    }

    private var quickActions: some View {
        HStack(spacing: 0) {
            FeatureIconButton(title: "电话", symbol: "phone.fill", color: .blue, action: callContact)
                .disabled(availablePhones.isEmpty || isOpeningContactAction)
                .accessibilityIdentifier("core.detail.call")
            FeatureIconButton(title: "地址", symbol: "mappin", color: .orange) {
                perform(.init(kind: .address, value: currentDraft.address))
            }
            .disabled(currentDraft.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isOpeningContactAction)
            .accessibilityIdentifier("core.detail.address")
            FeatureIconButton(title: "备注", symbol: "note.text", color: .green) {
                beginEditing()
            }
            .accessibilityIdentifier("core.detail.note")
            FeatureIconButton(title: "编辑", symbol: "pencil", color: .teal) {
                beginEditing()
            }
            .accessibilityIdentifier("core.detail.edit")
        }
        .padding(.vertical, 14)
        .background(.white)
    }

    private var imagePreviewButton: some View {
        Button { showsImages = true } label: {
            HStack(spacing: 16) {
                Image(systemName: "photo.on.rectangle.angled").frame(width: 28).foregroundStyle(AppColors.primary)
                Text("查看名片图片").foregroundStyle(AppColors.textPrimary)
                Spacer()
                Image(systemName: "arrow.up.left.and.arrow.down.right").foregroundStyle(.secondary)
            }
            .font(.subheadline).padding(16).contentShape(Rectangle())
        }
        .buttonStyle(.plain).background(.white)
        .accessibilityIdentifier("core.detail.imagePreview")
    }

    private var metadataSection: some View {
        VStack(spacing: 0) {
            groupMetadataButton
            Divider().padding(.leading, 48)
            Button(action: beginEditing) {
                HStack(spacing: 16) {
                    Image(systemName: "note.text")
                        .foregroundStyle(.secondary)
                        .frame(width: 28)
                    Text(currentDraft.notes.isEmpty ? "备注：未填写" : "备注：\(currentDraft.notes)")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textPrimary)
                        .lineLimit(2)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(16)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("core.detail.noteMetadata")
        }
        .background(.white)
    }

    private var groupMetadataButton: some View {
        Button {
            guard let card = storedCard else {
                placeholder("group", "分组", "person.2.fill")
                return
            }
            navigation.push(.groupAssignment(card.id))
        } label: {
            HStack(spacing: 16) {
                Image(systemName: "person.2.fill")
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
                Text(groupSummary)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(2)
                Spacer()
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(storedCard == nil ? "placeholder.detail.group" : "core.detail.group")
    }

    private var contactSection: some View {
        VStack(spacing: 0) {
            ForEach(currentDraft.phones.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { phone in
                contactRow(phone.value, phone.kind == .fax ? "printer.fill" : "phone.fill", id: "phone.\(phone.id)", kind: .phone)
                    .accessibilityHint(phone.kind.title)
                Divider().padding(.leading, 52)
            }
            ForEach(currentDraft.emails.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) { email in
                contactRow(email.value, "envelope.fill", id: "email.\(email.id)", kind: .email)
                    .accessibilityHint(email.kind.title)
                Divider().padding(.leading, 52)
            }
            Divider().padding(.leading, 52)
            contactRow(currentDraft.website, "globe", id: "website", kind: .website, fallback: "未填写网站")
            Divider().padding(.leading, 52)
            contactRow(currentDraft.address, "mappin.and.ellipse", id: "addressField", kind: .address, fallback: "未填写地址")
            if !currentDraft.ocrRawText.isEmpty {
                Divider().padding(.leading, 52)
                DisclosureGroup {
                    Text(currentDraft.ocrRawText)
                        .font(.footnote.monospaced())
                        .foregroundStyle(AppColors.textSecondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 10)
                } label: {
                    Label("OCR 原始文本", systemImage: "doc.text.magnifyingglass")
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textPrimary)
                }
                .padding(16)
                .accessibilityIdentifier("core.detail.rawText")
            }
        }
        .background(.white)
    }

    private func contactRow(_ value: String, _ symbol: String, id: String, kind: CardContactAction.Kind, fallback: String = "") -> some View {
        Button {
            perform(.init(kind: kind, value: value))
        } label: {
            HStack(spacing: 16) {
                Image(systemName: symbol)
                    .foregroundStyle(.secondary)
                    .frame(width: 28)
                Text(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallback : value)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isOpeningContactAction)
        .accessibilityIdentifier("core.detail.\(id)")
    }

    private var bottomActions: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 8) {
                    contactsButton
                    exchangeButton
                    shareButton
                }
            } else {
                HStack(spacing: 8) {
                    contactsButton
                    exchangeButton
                    shareButton
                }
            }
        }
    }

    private var contactsButton: some View {
        Button {
            exportToContacts()
        } label: {
            if dynamicTypeSize.isAccessibilitySize {
                Label(contactActionTitle, systemImage: "person.crop.rectangle")
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            } else {
                VStack(spacing: 3) {
                    Image(systemName: "person.crop.rectangle")
                    Text(contactActionTitle)
                        .font(.caption2)
                }
                .frame(width: 74, height: 50)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(AppColors.primary)
        .disabled(isExportingContact)
        .accessibilityIdentifier(storedCard == nil ? "placeholder.detail.contacts" : "core.detail.contacts")
    }

    private var exchangeButton: some View {
        Button {
            placeholder("exchange", "向对方递名片", "rectangle.on.rectangle.angled")
        } label: {
            Text("向对方递名片")
                .frame(maxWidth: .infinity)
                .frame(height: 46)
        }
        .buttonStyle(.bordered)
        .tint(AppColors.primary)
        .accessibilityIdentifier("placeholder.detail.exchange")
    }

    private var shareButton: some View {
        Button {
            placeholder("share", "分享名片", "bubble.left.and.bubble.right.fill")
        } label: {
            Label("分享名片", systemImage: "bubble.left.and.bubble.right.fill")
                .frame(maxWidth: .infinity)
                .frame(height: 46)
        }
        .buttonStyle(.borderedProminent)
        .tint(.green)
        .accessibilityIdentifier("placeholder.detail.share")
    }

    private var detailHeroHeight: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 350 : 214
    }

    private func placeholder(_ id: String, _ title: String, _ symbol: String) {
        navigation.showPlaceholder(
            id: "detail.\(id)",
            title: title,
            message: "该操作入口已保留，演示版本暂未开放。",
            source: "名片详情",
            symbol: symbol
        )
    }

    private var initials: String {
        currentDraft.name.first.map(String.init) ?? "名"
    }

    private var storedCard: BusinessCard? {
        cards.first(where: { $0.id == cardID })
    }

    private var currentDraft: BusinessCardDraft {
        storedCard?.draft ?? .fixture
    }

    private var groupSummary: String {
        guard let card = storedCard else { return "未分组" }
        let names = CardGroupStore.groupNames(for: card, groups: groups)
        return names.isEmpty ? "未分组" : names.joined(separator: "、")
    }

    private var isFavorite: Bool {
        storedCard?.isFavorite ?? demoIsFavorite
    }

    private var contactActionTitle: String {
        if isExportingContact { return "正在保存" }
        return storedCard?.systemContactIdentifier == nil ? "存入通讯录" : "更新通讯录"
    }

    private func display(_ value: String, fallback: String) -> String {
        value.isEmpty ? fallback : value
    }

    private func beginEditing() {
        guard let card = storedCard else {
            importSession.loadFixture()
            navigation.push(.review)
            return
        }

        let imageData = try? CardImageStore.live.load(relativePath: card.originalImagePath)
        let processed = try? CardImageStore.live.load(relativePath: card.processedImagePath)
        let legacy = try? CardImageStore.live.load(relativePath: card.legacyImagePath)
        importSession.prepareForEditing(card, imageData: imageData, processedImageData: processed, legacyImageData: legacy)
        navigation.push(.review)
    }

    private var availablePhones: [CardPhone] {
        currentDraft.phones.filter { !$0.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private func callContact() {
        guard let phone = availablePhones.first else { return }
        if availablePhones.count == 1 { perform(.init(kind: .phone, value: phone.value)) }
        else { showsPhoneChoice = true }
    }

    private func perform(_ action: CardContactAction) {
        guard !isOpeningContactAction else { return }
        isOpeningContactAction = true
        Task {
            defer { isOpeningContactAction = false }
            #if targetEnvironment(simulator)
            let isSimulator = true
            #else
            let isSimulator = false
            #endif
            contactActionFailure = await CardContactActionDispatcher.perform(action, isSimulator: isSimulator) { url in
                let arguments = ProcessInfo.processInfo.arguments
                if arguments.contains("-UITesting") && arguments.contains("-UITestingContactActionsUnavailable") { return false }
                return await withCheckedContinuation { continuation in
                    openURL(url) { accepted in continuation.resume(returning: accepted) }
                }
            }
        }
    }

    private func editAfterDismissal() {
        guard editsAfterDismissal else { return }
        editsAfterDismissal = false
        beginEditing()
    }

    private func toggleFavorite() {
        guard let card = storedCard else {
            demoIsFavorite.toggle()
            return
        }
        card.isFavorite.toggle()
        card.updatedAt = .now
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            operationError = "无法保存收藏状态，请稍后重试。"
        }
    }

    private func exportToContacts() {
        guard !isExportingContact else { return }
        guard let card = storedCard else {
            placeholder("contacts", "存入通讯录", "person.crop.rectangle")
            return
        }
        Task {
            isExportingContact = true
            defer { isExportingContact = false }
            do {
                let outcome = try await SystemContactExporter.export(
                    draft: card.draft,
                    existingIdentifier: card.systemContactIdentifier
                )
                card.systemContactIdentifier = outcome.identifier
                try? modelContext.save()
                contactExportNotice = .success(created: outcome.createdNewContact)
            } catch ContactExportError.permissionDenied {
                contactExportNotice = .permissionDenied
            } catch ContactExportError.restricted {
                contactExportNotice = .restricted
            } catch {
                contactExportNotice = .failure(error.localizedDescription)
            }
        }
    }

    private func deleteCard() {
        guard let card = storedCard else { return }
        do {
            try BusinessCardPersistence.delete(card, in: modelContext)
            navigation.returnToCards()
        } catch {
            operationError = "删除未完成，请检查设备存储后重试。"
        }
    }
}

#Preview {
    NavigationStack {
        CardDetailView(cardID: FixtureCatalog.demoID)
    }
    .environment(AppNavigationModel(initialStage: .main))
    .environment(CardImportSession())
    .modelContainer(for: [BusinessCard.self, CardGroup.self], inMemory: true)
}

#Preview("超大动态字体") {
    NavigationStack {
        CardDetailView(cardID: FixtureCatalog.demoID)
    }
    .environment(AppNavigationModel(initialStage: .main))
    .environment(CardImportSession())
    .environment(\.dynamicTypeSize, .accessibility2)
    .modelContainer(for: [BusinessCard.self, CardGroup.self], inMemory: true)
}
