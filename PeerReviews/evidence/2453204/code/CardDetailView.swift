//
//  CardDetailView.swift
//  BusinessCardScanner
//
//  T13 (show all saved fields) / T14 (edit) / T17 (delete) / T19 (export).
//  Phone, mail and web rows open the system handlers; the assignment allows
//  native components for external calls.
//

import SwiftUI
import UIKit

struct CardDetailView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var store: BusinessCardStore
    @Environment(\.dismiss) private var dismiss

    let cardID: UUID

    @State private var showEdit = false
    @State private var showDeleteConfirm = false
    @State private var showExportOptions = false
    @State private var toast: String?
    @State private var imageTab = 0
    private var card: BusinessCard? { store.card(with: cardID) }

    var body: some View {
        Group {
            if let card {
                content(for: card)
            } else {
                ContentUnavailableView(
                    "名片已删除",
                    systemImage: "trash",
                    description: Text("返回名片夹查看其他名片。")
                )
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("名片详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let card {
                    Menu {
                        Button {
                            showEdit = true
                        } label: {
                            Label("编辑", systemImage: "square.and.pencil")
                        }
                        Button {
                            showExportOptions = true
                        } label: {
                            Label("导出 vCard", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            Task { await saveToContacts(card) }
                        } label: {
                            Label("保存到通讯录", systemImage: "person.crop.circle.badge.plus")
                        }
                        Divider()
                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("删除名片", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityIdentifier("detail.menu")
                }
            }
        }
        .sheet(isPresented: $showEdit) {
            if let card {
                CardEditView(card: card)
            }
        }
        .confirmationDialog("导出 vCard", isPresented: $showExportOptions, titleVisibility: .visible) {
            if let card {
                Button("存储到文件") { exportToFiles(card) }
                Button("通过其他 App 分享") { exportVCard(card) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("vCard 会保存为 .vcf 文件。若本机未安装可接收分享的 App，系统“更多”列表会显示为空，可直接选择“存储到文件”。")
        }
        .alert("删除这张名片？", isPresented: $showDeleteConfirm) {
            Button("删除", role: .destructive) {
                if let card { store.delete(card) }
                dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("删除后该名片及其图片将无法恢复。")
        }
        .overlay(alignment: .top) {
            if let toast {
                ToastBanner(text: toast)
            }
        }
    }

    // MARK: - Content

    private func content(for card: BusinessCard) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                imageSection(card)
                identitySection(card)
                if !card.tagIDs.isEmpty {
                    tagsSection(card)
                }
                contactSection(card)
                if card[.address] != nil || card[.postalCode] != nil {
                    addressSection(card)
                }
                if !card.notes.trimmed.isEmpty {
                    notesSection(card)
                }
                if !card.ocrRawText.isEmpty {
                    ocrSection(card)
                }
                metaSection(card)
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
    }

    private func imageSection(_ card: BusinessCard) -> some View {
        let original = store.image(for: card)
        let processed = store.image(for: card, processed: true)
        let hasBoth = original != nil && processed != nil
        let shown = imageTab == 0 ? (processed ?? original) : (original ?? processed)

        return VStack(spacing: 8) {
            if let shown {
                Image(uiImage: shown)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.separator, lineWidth: 1)
                    )
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Theme.accentSoft)
                    .frame(height: 150)
                    .overlay(
                        VStack(spacing: 6) {
                            Image(systemName: "photo")
                                .font(.system(size: 26))
                            Text("图片已丢失")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(Theme.accent.opacity(0.7))
                    )
            }
            if hasBoth {
                Picker("图片", selection: $imageTab) {
                    Text("校正图").tag(0)
                    Text("原图").tag(1)
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func identitySection(_ card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AvatarCircle(name: card.displayName, size: 52)
                VStack(alignment: .leading, spacing: 3) {
                    Text(card.displayName)
                        .font(.system(size: 21, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                    if !card.subtitle.isEmpty {
                        Text(card.subtitle)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
                Spacer()
            }
            if let department = card[.department] {
                Label(department, systemImage: "square.grid.2x2")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private func tagsSection(_ card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("标签")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            HStack(spacing: 8) {
                ForEach(store.tags(for: card)) { tag in
                    TagChip(name: tag.name, colorHex: tag.colorHex, selected: true)
                }
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(padding: 12)
    }

    private func contactSection(_ card: BusinessCard) -> some View {
        let fields = contactFields(for: card)
        return VStack(spacing: 0) {
            ForEach(Array(fields.enumerated()), id: \.offset) { index, item in
                if index > 0 {
                    Divider().overlay(Theme.separator)
                }
                FieldRow(field: item.0, value: item.1) {
                    open(field: item.0, value: item.1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .cardSurface(padding: 0)
    }

    private func contactFields(for card: BusinessCard) -> [(CardField, String)] {
        ([CardField.mobile, .phone, .fax, .email, .website])
            .compactMap { field in
                guard let value = card[field] else { return nil }
                return (field, value)
            }
    }

    private func addressSection(_ card: BusinessCard) -> some View {
        VStack(spacing: 0) {
            if let address = card[.address] {
                FieldRow(field: .address, value: address)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
            if let code = card[.postalCode] {
                Divider().overlay(Theme.separator)
                FieldRow(field: .postalCode, value: code)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
        }
        .cardSurface(padding: 0)
    }

    private func notesSection(_ card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("备注", systemImage: "note.text")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Text(card.notes)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardSurface()
    }

    private func ocrSection(_ card: BusinessCard) -> some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                Text(card.ocrRawText)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                    .textSelection(.enabled)
                if !card.fieldConfidence.isEmpty {
                    Text("字段置信度：" + confidenceSummary(card))
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
        } label: {
            Label("OCR 识别原文", systemImage: "doc.plaintext")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
        }
        .cardSurface(padding: 12)
    }

    private func confidenceSummary(_ card: BusinessCard) -> String {
        CardField.allCases.compactMap { field -> String? in
            guard let value = card.confidence(for: field) else { return nil }
            return "\(field.label) \(Int(value * 100))%"
        }
        .joined(separator: " · ")
    }

    private func metaSection(_ card: BusinessCard) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("创建于 \(card.createdAt.formatted(date: .abbreviated, time: .shortened))")
            if card.updatedAt.timeIntervalSince(card.createdAt) > 60 {
                Text("更新于 \(card.updatedAt.formatted(date: .abbreviated, time: .shortened))")
            }
        }
        .font(.system(size: 11))
        .foregroundStyle(Theme.textTertiary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
    }

    // MARK: - Actions

    private func open(field: CardField, value: String) {
        let first = value.components(separatedBy: "\n").first ?? value
        let sanitized = first.replacingOccurrences(of: " ", with: "")
        let urlString: String?
        switch field {
        case .mobile, .phone, .fax:
            urlString = "tel://\(sanitized.filter { $0.isNumber || $0 == "+" || $0 == "," || $0 == "#" || $0 == "*" })"
        case .email:
            urlString = "mailto:\(first)"
        case .website:
            urlString = first.lowercased().hasPrefix("http") ? first : "https://\(first)"
        default:
            urlString = nil
        }
        guard let urlString, let url = URL(string: urlString) else { return }
        UIApplication.shared.open(url)
    }

    private func exportToFiles(_ card: BusinessCard) {
        do {
            let url = try container.exporter.makeVCardFile(for: card)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                SharePresenter.presentDocumentPicker(url: url)
            }
        } catch {
            toast = error.localizedDescription
            clearToastLater()
        }
    }

    private func exportVCard(_ card: BusinessCard) {
        let provider = VCardActivityItemProvider(card: card)
        // Let the SwiftUI menu finish dismissing before presenting UIKit.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            SharePresenter.present(provider: provider) { completed in
                guard completed else { return }
                toast = "vCard 已导出"
                clearToastLater()
            }
        }
    }

    private func saveToContacts(_ card: BusinessCard) async {
        do {
            try await container.exporter.saveToContacts(card)
            toast = "已保存到系统通讯录"
            clearToastLater()
        } catch {
            toast = error.localizedDescription
            clearToastLater()
        }
    }

    private func clearToastLater() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            withAnimation { toast = nil }
        }
    }
}
