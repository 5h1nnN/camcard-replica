//
//  HomeView.swift
//  CamCardRepl
//

import SwiftUI

@MainActor
struct HomeView: View {
    @State private var viewModel: HomeViewModel
    @Environment(\.scenePhase) private var scenePhase

    private let onNavigate: (HomeRoute) -> Void

    init(store: any CardStore, onNavigate: @escaping (HomeRoute) -> Void) {
        _viewModel = State(initialValue: HomeViewModel(store: store))
        self.onNavigate = onNavigate
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            header

            if let errorMessage = viewModel.errorMessage {
                errorBanner(errorMessage)
            }

            if viewModel.totalCount == 0 {
                introduction
                Spacer(minLength: 0)
            } else {
                populatedList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.backgroundPrimary.color)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .overlay {
            if viewModel.isPresentingDeleteConfirmation {
                DeleteConfirmationDialog(
                    onCancel: viewModel.cancelDelete,
                    onConfirm: viewModel.confirmDelete
                )
            } else if let actionRow = viewModel.activeActionRow {
                HomeActionSheet(
                    onManageGroups: {
                        viewModel.dismissActions()
                        onNavigate(.addToGroup(actionRow.id))
                    },
                    onAddNotes: {
                        viewModel.dismissActions()
                        onNavigate(.notes(actionRow.id))
                    },
                    onShare: {
                        viewModel.dismissActions()
                        onNavigate(.share(actionRow.id))
                    },
                    onDelete: { viewModel.requestDeletion(for: actionRow) },
                    onDismiss: viewModel.dismissActions
                )
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app.root")
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { viewModel.load() }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.load()
            }
        }
    }

    private var searchBar: some View {
        Button {
            onNavigate(.search)
        } label: {
            HStack(spacing: AppSpacing.xs) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(AppColor.textTertiary.color)

                Text("Please enter name/company/job title")
                    .font(AppTypography.body.font)
                    .foregroundStyle(AppColor.textPlaceholder.color)
                    .lineLimit(1)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, AppSpacing.l)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(AppColor.backgroundPrimary.color)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.searchField, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.search")
        .accessibilityLabel("Please enter name/company/job title")
        .padding(.horizontal, AppSpacing.l)
        .padding(.vertical, AppSpacing.s)
        .background(AppColor.backgroundSecondary.color.ignoresSafeArea(edges: .top))
    }

    private var header: some View {
        HStack(spacing: AppSpacing.s) {
            countText
            Spacer(minLength: 0)
            Button("Groups") {
                onNavigate(.groups)
            }
            .font(AppTypography.body.font)
            .foregroundStyle(AppColor.accent.color)
            .accessibilityIdentifier("home.groups")
        }
        .padding(.horizontal, AppSpacing.xxl)
        .frame(height: 44)
        .background(AppColor.backgroundPrimary.color)
    }

    private var countText: some View {
        (
            Text(HomeCountFormatter.prefix)
                .foregroundColor(AppColor.textPrimary.color)
            + Text(HomeCountFormatter.suffix(for: viewModel.totalCount))
                .foregroundColor(AppColor.textTertiary.color)
        )
        .font(AppTypography.header.font)
        .accessibilityIdentifier("home.count")
    }

    private var introduction: some View {
        HStack(spacing: AppSpacing.m) {
            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                .fill(AppColor.backgroundSecondary.color)
                .frame(width: 88, height: 68)

            VStack(alignment: .leading, spacing: AppSpacing.xs) {
                Text("Know CC in 30 seconds")
                    .font(AppTypography.body.font)
                    .foregroundStyle(AppColor.textPrimary.color)

                Text("Smart card identification, contact management")
                    .font(AppTypography.microRegular.font)
                    .foregroundStyle(AppColor.textSecondary.color)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, AppSpacing.xxl)
        .padding(.vertical, AppSpacing.s)
        .background(AppColor.backgroundPrimary.color)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.intro")
    }

    private var populatedList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.sections) { section in
                    Text(section.heading)
                        .font(AppTypography.caption.font)
                        .foregroundStyle(AppColor.textTertiary.color)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, AppSpacing.xxl)
                        .frame(height: 28)
                        .accessibilityIdentifier("home.section.\(section.heading)")

                    ForEach(section.rows) { row in
                        HomeCardRow(
                            row: row,
                            loadThumbnail: { await viewModel.thumbnail(for: $0) },
                            onOpen: { onNavigate(.cardDetails(row.id)) },
                            onEllipsis: { viewModel.presentActions(for: row) }
                        )
                    }
                }
            }
        }
        .background(AppColor.backgroundPrimary.color)
    }

    private func errorBanner(_ message: String) -> some View {
        Text(message)
            .font(AppTypography.subheadline.font)
            .foregroundStyle(AppColor.textSecondary.color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.xxl)
            .padding(.vertical, AppSpacing.s)
            .background(AppColor.backgroundSecondary.color)
            .accessibilityIdentifier("home.error")
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            VStack(spacing: 3) {
                Image(systemName: "creditcard")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(AppColor.accent.color)
                    .frame(width: 24, height: 24)

                Text("CardHolder")
                    .font(AppTypography.micro.font)
                    .foregroundStyle(AppColor.accent.color)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.xxs)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("CardHolder")
            .accessibilityIdentifier("home.tab.cardHolder")
            .accessibilityAddTraits(.isSelected)

            Button {
                onNavigate(.capture)
            } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(AppColor.backgroundPrimary.color)
                    .frame(width: 52, height: 52)
                    .background(AppColor.accent.color)
                    .clipShape(RoundedRectangle(cornerRadius: AppRadius.cameraAction, style: .continuous))
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("home.camera")
            .accessibilityLabel("Camera")
        }
        .padding(.top, 7)
        .padding(.bottom, AppSpacing.s)
        .background(AppColor.backgroundSecondary.color)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(AppColor.divider.color)
                .frame(height: 1)
        }
    }
}
