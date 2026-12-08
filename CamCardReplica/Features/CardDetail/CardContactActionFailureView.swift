import SwiftUI
import UIKit

struct CardContactActionFailureView: View {
    let failure: CardContactActionFailure
    let onEdit: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var didCopy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Label(failure.action.title, systemImage: "exclamationmark.circle")
                        .font(.title2.weight(.semibold))
                    Text(failure.message).foregroundStyle(.secondary)
                    Text(failure.action.value.isEmpty ? "未填写内容" : failure.action.value)
                        .textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("core.contactAction.value")
                    Button(didCopy ? "已复制" : "复制内容") {
                        UIPasteboard.general.string = failure.action.value
                        didCopy = true
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(failure.action.value.isEmpty)
                    .accessibilityIdentifier("core.contactAction.copy")
                    Button("编辑名片", action: onEdit).accessibilityIdentifier("core.contactAction.edit")
                }.padding(24).frame(maxWidth: .infinity, alignment: .leading)
            }
            .navigationTitle("无法打开").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("返回名片") { dismiss() }.accessibilityIdentifier("core.contactAction.close")
                }
            }
            .screenIdentifier("screen.contactActionFailure")
        }
    }
}
