import SwiftUI

struct CardCropFlowView: View {
    @Environment(CardImportSession.self) private var session
    let isRecropping: Bool
    let onCompleted: (CardImportOutcome) -> Void
    let onCancel: () -> Void
    var onRetake: (() -> Void)? = nil
    @State private var editor: CardCropEditorModel
    @State private var selection: CardCropSelection?
    @State private var proposal: CardCropProposal?
    @State private var showsPhotoPicker = false
    @State private var isLoadingPhoto = false
    @State private var replacementData: Data?
    @State private var replacementError: String?
    @State private var isWorking = false
    @State private var isPreparing = false
    @State private var errorMessage: String?
    @State private var work: Task<Void, Never>?

    init(input: CardCropInput, isRecropping: Bool, onCompleted: @escaping (CardImportOutcome) -> Void,
         onCancel: @escaping () -> Void, onRetake: (() -> Void)? = nil) {
        self.isRecropping = isRecropping
        self.onCompleted = onCompleted
        self.onCancel = onCancel
        self.onRetake = onRetake
        _editor = State(initialValue: CardCropEditorModel(input: input))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let selection {
                Image(uiImage: UIImage(data: selection.processedData) ?? UIImage())
                    .resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(16)
                    .accessibilityIdentifier("core.crop.preview")
                if let proposal {
                    comparison(proposal)
                } else {
                    Text("确认此图片后开始识别，不会自动切回整图。")
                        .font(.subheadline).foregroundStyle(.secondary).padding(12)
                    Button(isRecropping ? "识别并预览字段" : "确认并识别", action: recognize)
                        .buttonStyle(.borderedProminent).padding(16)
                        .accessibilityIdentifier("core.crop.confirm")
                }
            } else {
                if !editor.input.isVerifiedOriginal {
                    Text("当前为留存图片，无法确认是否原图。可重新选择原图补充。")
                        .font(.footnote).padding(12).frame(maxWidth: .infinity)
                        .background(Color.orange.opacity(0.12))
                        .accessibilityIdentifier("core.crop.legacyNotice")
                }
                canvas
                Text(editor.usesWholeImage ? "保留完整图片" : "拖动四角调整名片区域，交叉或过小的范围不会生效")
                    .font(.footnote).foregroundStyle(.secondary).padding(12)
                controls
            }
        }
        .background(AppColors.pageBackground)
        .screenIdentifier("screen.cropEditor")
        .overlay { if isBusy { ProgressView("正在处理图片…").padding(22).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
        .interactiveDismissDisabled(isBusy)
        .task {
            guard editor.displayData == nil else { return }
            // The system photo picker can briefly change presentation lifetime.
            // Keep initialization in SwiftUI's structured task so reappearance
            // retries cancelled work instead of leaving an empty editor.
            isPreparing = true
            defer { if !Task.isCancelled { isPreparing = false } }
            do { try await editor.prepare() }
            catch is CancellationError {}
            catch { errorMessage = error.localizedDescription }
        }
        .onDisappear { work?.cancel() }
        .sheet(isPresented: $showsPhotoPicker, onDismiss: finishReplacement) {
            CardSystemPhotoPicker(onLoading: { isLoadingPhoto = true }, onSelected: { result in
                guard showsPhotoPicker else { return }
                switch result {
                case let .success(data): replacementData = data
                case let .failure(error): replacementError = error.localizedDescription
                }
                showsPhotoPicker = false
            })
            .overlay { if isLoadingPhoto { ProgressView("正在读取图片…").padding(24).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
        }
        .alert("暂时无法处理", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
            Button("继续调整", role: .cancel) {}
        } message: { Text(errorMessage ?? "请重试或重新选择图片。") }
    }

    private var header: some View {
        HStack {
            Button("取消") { work?.cancel(); onCancel() }
                .accessibilityIdentifier("core.crop.cancel")
            Spacer()
            Text(selection == nil ? "调整名片边界" : "校正预览").font(.headline)
            Spacer()
            if selection == nil {
                Button("预览") { start { selection = try await editor.selection() } }
                    .disabled(isBusy || editor.displayData == nil)
                    .accessibilityIdentifier("core.crop.previewButton")
            } else {
                Button("继续调整") { selection = nil; proposal = nil }
                    .disabled(isBusy).accessibilityIdentifier("core.crop.adjustAgain")
            }
        }
        .padding(16).background(.white)
    }

    private var canvas: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.opacity(0.9)
                if let data = editor.displayData, let image = UIImage(data: data) {
                    let rect = CardCropGeometry.fittedRect(
                        imageSize: image.size,
                        canvasSize: CGSize(width: max(1, proxy.size.width - 48), height: max(1, proxy.size.height - 48))
                    ).offsetBy(dx: 24, dy: 24)
                    Image(uiImage: image).resizable().frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                    let quad = editor.quadrilateral
                    let points = [quad.topLeft, quad.topRight, quad.bottomRight, quad.bottomLeft]
                    Path { path in
                        path.move(to: CardCropGeometry.viewPoint(points[0], in: rect))
                        for point in points.dropFirst() { path.addLine(to: CardCropGeometry.viewPoint(point, in: rect)) }
                        path.closeSubpath()
                    }
                    .fill(AppColors.primary.opacity(0.15))
                    Path { path in
                        path.move(to: CardCropGeometry.viewPoint(points[0], in: rect))
                        for point in points.dropFirst() { path.addLine(to: CardCropGeometry.viewPoint(point, in: rect)) }
                        path.closeSubpath()
                    }.stroke(AppColors.primary, lineWidth: 2)
                    ForEach(0..<4, id: \.self) { index in
                        Circle().fill(.white).frame(width: 18, height: 18)
                            .overlay(Circle().stroke(AppColors.primary, lineWidth: 3))
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                            .position(CardCropGeometry.viewPoint(points[index], in: rect))
                            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("cropCanvas"))
                                .onChanged { editor.moveCorner(index, to: CardCropGeometry.imagePoint($0.location, in: rect)) })
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(["左上角", "右上角", "右下角", "左下角"][index])
                            .accessibilityHint("拖动以调整名片角点")
                            .accessibilityIdentifier("core.crop.corner.\(index)")
                    }
                }
            }
            .coordinateSpace(name: "cropCanvas")
            .clipped()
        }
        .allowsHitTesting(!isBusy)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack {
                Button("重置四角") { editor.reset() }.accessibilityIdentifier("core.crop.reset")
                Spacer()
                Button("旋转 90°") { start { try await editor.rotate() } }.accessibilityIdentifier("core.crop.rotate")
                Spacer()
                Button("保留完整图片") { editor.keepWholeImage() }.accessibilityIdentifier("core.crop.keepWhole")
            }
            HStack {
                Button {
                    replacementData = nil
                    replacementError = nil
                    isLoadingPhoto = false
                    showsPhotoPicker = true
                } label: { Label("重新选择", systemImage: "photo") }
                    .accessibilityIdentifier("core.crop.reselect")
                if let onRetake {
                    Spacer()
                    Button("重新拍摄") { work?.cancel(); onRetake() }.accessibilityIdentifier("core.crop.retake")
                }
            }
        }
        .font(.subheadline).padding(16).background(.white).disabled(isBusy)
    }

    private func comparison(_ proposal: CardCropProposal) -> some View {
        VStack(spacing: 12) {
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    Text("新识别结果（尚未替换当前字段）").font(.headline)
                    if proposal.recognition.rawText.isEmpty {
                        Text("未识别到文字，可保留当前字段或继续调整。")
                    } else {
                        let current = session.draft, updated = proposal.recognition.draft
                        comparisonRow("姓名", current.name, updated.name)
                        comparisonRow("公司", current.company, updated.company)
                        comparisonRow("职位", current.jobTitle, updated.jobTitle)
                        comparisonRow("电话", current.phones.map { $0.kind.title + " " + $0.value }.joined(separator: "\n"),
                                      updated.phones.map { $0.kind.title + " " + $0.value }.joined(separator: "\n"))
                        comparisonRow("邮箱", current.emails.map(\.value).joined(separator: "\n"), updated.emails.map(\.value).joined(separator: "\n"))
                        comparisonRow("网站", current.website, updated.website)
                        comparisonRow("地址", current.address, updated.address)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(maxHeight: 180)
            HStack {
                Button("保留当前字段") { complete(proposal, replace: false) }
                    .buttonStyle(.bordered).accessibilityIdentifier("core.crop.keepFields")
                Button("采用新识别字段") { complete(proposal, replace: true) }
                    .buttonStyle(.borderedProminent).disabled(proposal.recognition.rawText.isEmpty)
                    .accessibilityIdentifier("core.crop.replaceFields")
            }
        }
        .padding(16).background(.white).screenIdentifier("core.crop.comparison")
    }

    private func comparisonRow(_ title: String, _ before: String, _ after: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("\(title)：\(after.isEmpty ? "未识别" : after)").font(.subheadline)
            if before != after { Text("当前：\(before.isEmpty ? "未填写" : before)").font(.caption).foregroundStyle(.secondary) }
        }
        .padding(.vertical, 3)
    }

    private func recognize() {
        guard let selection else { return }
        start {
            let candidate = try await session.proposal(for: selection)
            try Task.checkCancellation()
            if isRecropping { proposal = candidate }
            else { complete(candidate, replace: true) }
        }
    }

    private func finishReplacement() {
        isLoadingPhoto = false
        if let message = replacementError { replacementError = nil; errorMessage = message; return }
        guard let data = replacementData else { return }
        replacementData = nil
        start {
            let replacement = CardCropEditorModel(input: CardCropInput(sourceData: data, isVerifiedOriginal: true))
            try await replacement.prepare()
            try Task.checkCancellation()
            editor = replacement
            selection = nil
            proposal = nil
        }
    }

    private func complete(_ proposal: CardCropProposal, replace: Bool) {
        onCompleted(session.accept(proposal, replacingFields: replace, startingNewImport: !isRecropping))
    }

    private func start(_ action: @escaping @MainActor () async throws -> Void) {
        guard !isBusy else { return }
        isWorking = true
        work = Task {
            defer { isWorking = false }
            do { try await action() }
            catch is CancellationError {}
            catch { errorMessage = error.localizedDescription }
        }
    }

    private var isBusy: Bool { isWorking || isPreparing }
}
