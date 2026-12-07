//
//  CardListView.swift
//  BusinessCardScanner
//
//  T01 (empty state) / T02 (scan entry) / T15 (search) / T16 (tag filter) /
//  T17 (delete) live here on the presentation side; the data behaviour is
//  covered by the unit-test target.
//

import SwiftUI

struct CardListView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var store: BusinessCardStore
    @State private var query = ""
    @State private var selectedTagID: UUID?
    @State private var showScanner = false
    @State private var scannerStartsWithImport = false
    @State private var showTagManager = false
    @State private var pendingDelete: BusinessCard?
    @State private var toast: String?
    @FocusState private var searchFocused: Bool

    private var visibleCards: [BusinessCard] {
        store.visibleCards(query: query, tagID: selectedTagID)
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 0) {
                header
                searchBar
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                tagStrip
                content
            }

            if !store.isEmpty {
                scanButton
                    .padding(.bottom, 22)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showScanner) {
            ScanFlowView(startsWithImport: scannerStartsWithImport) { card in
                toast = "已保存「\(card.displayName)」"
                showToast()
            }
        }
        .sheet(isPresented: $showTagManager) {
            TagManagerView()
        }
        .alert("删除这张名片？", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { if !$0 { pendingDelete = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let card = pendingDelete {
                    withAnimation { store.delete(card) }
                    toast = "名片已删除"
                    showToast()
                }
                pendingDelete = nil
            }
            Button("取消", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("删除后该名片及其图片将无法恢复。")
        }
        .overlay(alignment: .top) {
            if let toast {
                ToastBanner(text: toast, color: Theme.textPrimary)
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text("名片夹")
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                Text(store.isEmpty ? "暂无名片" : "共 \(store.cards.count) 张名片")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            Button {
                showTagManager = true
            } label: {
                Image(systemName: "tag")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.surface))
                    .overlay(Circle().stroke(Theme.separator, lineWidth: 1))
            }
            .accessibilityIdentifier("home.tagManager")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    // MARK: - Search

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.textTertiary)
            TextField("搜索姓名、公司、职位、电话、邮箱", text: $query)
                .font(.system(size: 15))
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .accessibilityIdentifier("home.searchField")
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(searchFocused ? Theme.accent.opacity(0.6) : Theme.separator, lineWidth: 1)
        )
    }

    // MARK: - Tags

    @ViewBuilder
    private var tagStrip: some View {
        if !store.tags.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tagPill(title: "全部", count: store.cards.count, id: nil)
                    ForEach(store.tags) { tag in
                        tagPill(title: tag.name, count: store.count(of: tag.id), id: tag.id, colorHex: tag.colorHex)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 12)
        }
    }

    private func tagPill(title: String, count: Int, id: UUID?, colorHex: String? = nil) -> some View {
        let selected = selectedTagID == id
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) { selectedTagID = id }
        } label: {
            HStack(spacing: 5) {
                if let colorHex {
                    Circle().fill(Color(hex: colorHex)).frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                Text("\(count)")
                    .font(.system(size: 11))
                    .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(selected ? Theme.accentSoft : Theme.surface))
            .overlay(Capsule().stroke(selected ? Theme.accent.opacity(0.35) : Theme.separator, lineWidth: 1))
            .foregroundStyle(selected ? Theme.accent : Theme.textSecondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if store.isEmpty {
            EmptyCardsView(
                onScan: {
                    scannerStartsWithImport = false
                    showScanner = true
                },
                onImport: {
                    scannerStartsWithImport = true
                    showScanner = true
                }
            )
        } else if visibleCards.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "doc.text.magnifyingglass")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(Theme.textTertiary)
                Text(query.isEmpty ? "该标签下还没有名片" : "没有找到匹配的名片")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Button("清除筛选") {
                    query = ""
                    selectedTagID = nil
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.accent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                ForEach(visibleCards) { card in
                    NavigationLink(value: card.id) {
                        CardRowView(
                            card: card,
                            image: store.image(for: card, processed: true) ?? store.image(for: card),
                            tagNames: store.tags(for: card).map(\.name)
                        )
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            pendingDelete = card
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            copyToPasteboard(card)
                        } label: {
                            Label("复制", systemImage: "doc.on.doc")
                        }
                        .tint(Theme.warning)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .safeAreaPadding(.bottom, 92)
        }
    }

    private var scanButton: some View {
        Button {
            scannerStartsWithImport = false
            showScanner = true
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "camera.viewfinder")
                    .font(.system(size: 18, weight: .semibold))
                Text("扫描名片")
                    .font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 22)
            .frame(height: 52)
            .background(
                Capsule().fill(
                    LinearGradient(colors: [Theme.accent, Color(hex: "#5B8DFF")], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
            )
            .shadow(color: Theme.accent.opacity(0.35), radius: 14, x: 0, y: 8)
        }
        .accessibilityIdentifier("home.scanButton")
    }

    private func copyToPasteboard(_ card: BusinessCard) {
        let text = [
            card.name, card.company, card.jobTitle,
            card.mobile.map { "手机：\($0)" },
            card.phone.map { "电话：\($0)" },
            card.email.map { "邮箱：\($0)" },
            card.address
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
        UIPasteboard.general.string = text
        toast = "名片信息已复制"
        showToast()
    }

    private func showToast() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            withAnimation { toast = nil }
        }
    }
}

struct CardRowView: View {
    let card: BusinessCard
    let image: UIImage?
    var tagNames: [String] = []

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            AvatarCircle(name: card.displayName, size: 44)
                .padding(.top, 2)

            VStack(alignment: .leading, spacing: 4) {
                Text(card.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                if !card.subtitle.isEmpty {
                    Text(card.subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                if let contact = card.mobile ?? card.phone ?? card.email {
                    Label(contact.replacingOccurrences(of: "\n", with: " / "), systemImage: card.mobile != nil ? "iphone" : "envelope")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
                if !tagNames.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(tagNames.prefix(2), id: \.self) { name in
                            TagChip(name: name)
                        }
                    }
                    .padding(.top, 2)
                }
            }
            Spacer(minLength: 4)
            CardThumbnail(image: image, width: 62)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous)
                .stroke(Theme.separator, lineWidth: 1)
        )
        .shadow(color: Theme.shadow, radius: 8, x: 0, y: 3)
    }
}
