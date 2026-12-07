//
//  ReviewView.swift
//  BusinessCardScanner
//
//  Human-in-the-Loop verification (T11): the OCR/parse result is shown as an
//  editable draft with per-field confidence. Nothing is persisted until the
//  user confirms, and every field can be corrected or cleared.
//
//  The form itself lives in CardFormView and is shared with the edit screen.
//

import SwiftUI
import UIKit

struct ReviewView: View {
    @ObservedObject var flow: ScanFlowModel

    var onSaved: (BusinessCard) -> Void
    var onRetake: () -> Void
    var onCancel: () -> Void

    @State private var showDiscardConfirm = false
    @State private var showValidation = false

    private var draft: BusinessCard { flow.draft }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                VStack(spacing: 14) {
                    imageCard
                    CardFormView(
                        card: $flow.draft,
                        showsConfidence: true,
                        unclassifiedLines: flow.parsed?.unclassified ?? []
                    )
                    if !draft.ocrRawText.isEmpty {
                        ocrCard
                    }
                    Text("AI 识别结果可能出错，保存前请逐项确认。")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            bottomBar
        }
        .background(Theme.background.ignoresSafeArea())
        .alert("还缺少必要信息", isPresented: $showValidation) {
            Button("好的", role: .cancel) {}
        } message: {
            Text(CardValidator.message(for: draft) ?? "")
        }
        .confirmationDialog("放弃本次识别结果？", isPresented: $showDiscardConfirm, titleVisibility: .visible) {
            Button("放弃并退出", role: .destructive) { onCancel() }
            Button("继续编辑", role: .cancel) {}
        } message: {
            Text("已识别但未保存的内容将被丢弃。")
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack {
            Button {
                showDiscardConfirm = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.surface))
                    .overlay(Circle().stroke(Theme.separator, lineWidth: 1))
            }
            .accessibilityLabel("放弃识别结果")
            Spacer()
            VStack(spacing: 1) {
                Text("确认名片信息")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("AI 识别 · 人工确认")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer()
            Button {
                showDiscardConfirm = true
            } label: {
                Text("重拍")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 52, height: 38)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .background(Theme.background)
    }

    private var imageCard: some View {
        HStack(spacing: 12) {
            if let image = flow.processedImage ?? flow.originalImage {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 108)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Theme.separator, lineWidth: 1)
                    )
            }
            VStack(alignment: .leading, spacing: 6) {
                Label("已完成透视校正", systemImage: "checkmark.seal.fill")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.success)
                Text("识别到 \(flow.ocrResult?.lines.count ?? 0) 行文字，提取 \(draft.filledFieldCount) 个字段")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
                Text("确认后可随时在名片详情中修改")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
            Spacer(minLength: 0)
        }
        .cardSurface(padding: 12)
    }

    private var ocrCard: some View {
        DisclosureGroup {
            Text(draft.ocrRawText)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .textSelection(.enabled)
        } label: {
            Label("查看 OCR 识别原文", systemImage: "doc.plaintext")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
        }
        .cardSurface(padding: 12)
    }

    private var bottomBar: some View {
        Button {
            Task { await save() }
        } label: {
            HStack(spacing: 6) {
                if flow.isSaving {
                    ProgressView().tint(.white)
                }
                Text("保存名片")
            }
        }
        .buttonStyle(PrimaryButtonStyle(enabled: !flow.isSaving))
        .disabled(flow.isSaving)
        .accessibilityIdentifier("review.save")
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(
            Theme.surface
                .ignoresSafeArea(edges: .bottom)
                .shadow(color: Theme.shadow, radius: 12, x: 0, y: -6)
        )
    }

    private func save() async {
        guard CardValidator.canSave(draft) else {
            showValidation = true
            return
        }
        if let card = await flow.save() {
            onSaved(card)
        }
    }
}
