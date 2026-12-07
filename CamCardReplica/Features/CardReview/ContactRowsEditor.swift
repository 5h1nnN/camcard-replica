import SwiftUI

struct PhoneRowsEditor: View {
    @Binding var phones: [CardPhone]
    var focus: FocusState<String?>.Binding

    var body: some View {
        ForEach($phones) { $phone in
            HStack(spacing: 10) {
                Menu {
                    ForEach(CardPhoneKind.allCases, id: \.self) { kind in
                        Button(kind.title) { phone.kind = kind }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(phone.kind.title).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: 98, alignment: .leading)
                .accessibilityIdentifier("core.review.phone.type.\(phone.id)")

                TextField("点击填写", text: $phone.value)
                    .keyboardType(.phonePad)
                    .focused(focus, equals: "phone.\(phone.id)")
                    .accessibilityLabel(phone.kind.title)
                    .accessibilityIdentifier("core.review.phone.value.\(phone.id)")

                Menu {
                    Button("上移") { move(phone.id, by: -1) }
                        .disabled(phones.first?.id == phone.id)
                    Button("下移") { move(phone.id, by: 1) }
                        .disabled(phones.last?.id == phone.id)
                    Button("删除", role: .destructive) {
                        focus.wrappedValue = nil
                        phones.removeAll { $0.id == phone.id }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: 36, height: 40)
                }
                .accessibilityLabel("电话选项")
                .accessibilityIdentifier("core.review.phone.options.\(phone.id)")
            }
            .font(.body)
            .padding(.vertical, 7)
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let index = phones.firstIndex(where: { $0.id == id }), phones.indices.contains(index + offset) else { return }
        phones.swapAt(index, index + offset)
    }
}

struct EmailRowsEditor: View {
    @Binding var emails: [CardEmail]
    var focus: FocusState<String?>.Binding

    var body: some View {
        ForEach($emails) { $email in
            HStack(spacing: 10) {
                Menu {
                    ForEach(CardEmailKind.allCases, id: \.self) { kind in
                        Button(kind.title) { email.kind = kind }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(email.kind.title).lineLimit(1)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.textPrimary)
                .frame(width: 98, alignment: .leading)
                .accessibilityIdentifier("core.review.email.type.\(email.id)")

                TextField("点击填写", text: $email.value)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused(focus, equals: "email.\(email.id)")
                    .submitLabel(.done)
                    .onSubmit { focus.wrappedValue = nil }
                    .accessibilityLabel(email.kind.title)
                    .accessibilityIdentifier("core.review.email.value.\(email.id)")

                Menu {
                    Button("上移") { move(email.id, by: -1) }
                        .disabled(emails.first?.id == email.id)
                    Button("下移") { move(email.id, by: 1) }
                        .disabled(emails.last?.id == email.id)
                    Button("删除", role: .destructive) {
                        focus.wrappedValue = nil
                        emails.removeAll { $0.id == email.id }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: 36, height: 40)
                }
                .accessibilityLabel("邮箱选项")
                .accessibilityIdentifier("core.review.email.options.\(email.id)")
            }
            .font(.body)
            .padding(.vertical, 7)
        }
    }

    private func move(_ id: UUID, by offset: Int) {
        guard let index = emails.firstIndex(where: { $0.id == id }), emails.indices.contains(index + offset) else { return }
        emails.swapAt(index, index + offset)
    }
}
