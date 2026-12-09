import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Own the presentation so callers can wait for sheet.onDismiss before opening
/// another editor. UIImage re-encoding is deliberately avoided.
struct CardSystemPhotoPicker: UIViewControllerRepresentable {
    let onLoading: @MainActor () -> Void
    let onSelected: @MainActor (Result<Data?, Error>) -> Void

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.filter = .images
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: PHPickerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }
    static func dismantleUIViewController(_ picker: PHPickerViewController, coordinator: Coordinator) {
        coordinator.isActive = false
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: CardSystemPhotoPicker
        var isActive = true
        init(parent: CardSystemPhotoPicker) { self.parent = parent }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            guard let provider = results.first?.itemProvider else { parent.onSelected(.success(nil)); return }
            guard let type = provider.registeredTypeIdentifiers.first(where: { UTType($0)?.conforms(to: .image) == true }) else {
                parent.onSelected(.failure(CardPerspectiveCorrectionError.unreadableImage)); return
            }
            parent.onLoading()
            provider.loadDataRepresentation(forTypeIdentifier: type) { [weak self] data, error in
                guard let coordinator = self else { return }
                Task { @MainActor in
                    guard coordinator.isActive else { return }
                    if let error { coordinator.parent.onSelected(.failure(error)) }
                    else if let data { coordinator.parent.onSelected(.success(data)) }
                    else { coordinator.parent.onSelected(.failure(CardPerspectiveCorrectionError.unreadableImage)) }
                }
            }
        }
    }
}
