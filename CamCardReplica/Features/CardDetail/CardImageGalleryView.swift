import SwiftUI
import UIKit

struct CardImageGalleryView: View {
    let references: [CardDetailImageReference]
    let onEdit: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var images: [CardDetailImage] = []
    @State private var selectedID: String = ""
    @State private var isLoading = true
    @State private var zoomCommand = CardImageZoomCommand()

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if images.count > 1 {
                    Picker("图片版本", selection: $selectedID) {
                        ForEach(images) { image in Text(image.reference.title).tag(image.id) }
                    }
                    .pickerStyle(.segmented).padding(.horizontal)
                    .accessibilityIdentifier("core.image.versions")
                }
                if isLoading {
                    Spacer()
                    ProgressView("正在读取图片…")
                    Spacer()
                } else if let selected = images.first(where: { $0.id == selectedID }), let data = selected.data,
                          let image = UIImage(data: data) {
                    Text([.retained, .additionalRetained].contains(selected.reference.role) ? "留存图片，无法确认是否为原始版本" : selected.reference.title)
                        .font(.subheadline).foregroundStyle(.secondary)
                        .accessibilityIdentifier("core.image.provenance")
                    ZoomableCardImage(image: image, command: zoomCommand)
                        .id(selected.id)
                        .background(.black.opacity(0.94))
                    Text("双指缩放，拖动查看；双击放大或还原")
                        .font(.footnote).foregroundStyle(.secondary)
                    HStack(spacing: 28) {
                        Button { zoomCommand = CardImageZoomCommand(operation: .out) } label: { Label("缩小", systemImage: "minus.magnifyingglass") }
                            .accessibilityIdentifier("core.image.zoomOut")
                        Button("还原") { zoomCommand = CardImageZoomCommand(operation: .reset) }
                            .accessibilityIdentifier("core.image.reset")
                        Button { zoomCommand = CardImageZoomCommand(operation: .in) } label: { Label("放大", systemImage: "plus.magnifyingglass") }
                            .accessibilityIdentifier("core.image.zoomIn")
                    }.font(.subheadline).padding(.bottom)
                } else {
                    ContentUnavailableView {
                        Label("图片暂不可用", systemImage: "photo.badge.exclamationmark")
                    } description: {
                        Text("图片可能已丢失或无法读取。名片字段仍可查看和编辑。")
                    } actions: {
                        Button("编辑名片", action: onEdit).accessibilityIdentifier("core.image.edit")
                    }
                    .screenIdentifier("core.image.unavailable")
                }
            }
            .background(AppColors.pageBackground)
            .navigationTitle("名片图片").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }.accessibilityIdentifier("core.image.close")
                }
            }
            .screenIdentifier("screen.imageGallery")
            .task {
                images = await CardDetailImages.load(references)
                guard !Task.isCancelled else { return }
                selectedID = images.first(where: { $0.data != nil })?.id ?? images.first?.id ?? ""
                isLoading = false
            }
        }
    }
}

struct CardImageZoomCommand {
    enum Operation { case `in`, out, reset }
    let id = UUID()
    var operation: Operation = .reset
}

private struct ZoomableCardImage: UIViewRepresentable {
    let image: UIImage
    let command: CardImageZoomCommand

    func makeUIView(context: Context) -> CardImageZoomScrollView {
        let view = CardImageZoomScrollView()
        view.imageView.image = image
        // A new image starts fitted. Commands issued for the previous image
        // must not replay when SwiftUI creates the replacement scroll view.
        view.lastCommand = command.id
        return view
    }

    func updateUIView(_ view: CardImageZoomScrollView, context: Context) {
        guard view.lastCommand != command.id else { return }
        view.lastCommand = command.id
        switch command.operation {
        case .in: view.setZoomScale(min(view.maximumZoomScale, view.zoomScale * 2), animated: true)
        case .out: view.setZoomScale(max(view.minimumZoomScale, view.zoomScale / 2), animated: true)
        case .reset: view.setZoomScale(1, animated: true)
        }
    }
}

private final class CardImageZoomScrollView: UIScrollView, UIScrollViewDelegate {
    let imageView = UIImageView()
    var lastCommand: UUID?
    private var viewportSize: CGSize = .zero

    init() {
        super.init(frame: .zero)
        minimumZoomScale = 1
        maximumZoomScale = 6
        delegate = self
        imageView.contentMode = .scaleAspectFit
        imageView.isAccessibilityElement = true
        imageView.accessibilityLabel = "名片图片"
        imageView.accessibilityIdentifier = "core.image.content"
        imageView.accessibilityTraits = .image
        imageView.accessibilityValue = "100%"
        addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(toggleZoom(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if viewportSize != bounds.size {
            viewportSize = bounds.size
            setZoomScale(1, animated: false)
            imageView.frame = CGRect(origin: .zero, size: viewportSize)
            contentSize = viewportSize
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        imageView.accessibilityValue = "\(Int((zoomScale * 100).rounded()))%"
    }

    @objc private func toggleZoom(_ gesture: UITapGestureRecognizer) {
        if zoomScale > 1.01 { setZoomScale(1, animated: true) }
        else {
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / 2.5, height: bounds.height / 2.5)
            zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height), animated: true)
        }
    }
}
