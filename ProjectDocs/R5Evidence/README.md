# R5 证据索引

执行环境和限制见 [R5 验收记录](../StageR5ValidationAndDelivery.md)，指标解释见 [留出首次测量](../HoldoutEvaluation.md)。本目录仅有虚构名片及专用模拟器联系人数据。

- `environment.json`：设备/签名/原版审计与冻结哈希核验结论。
- `core-summary.json`、`core-tests.json`：最终 104 项核心回归的原始 xcresult 导出；`core-attachment-index.json` 对应保留的截图。
- `business-card-dataset-benchmark.json`：原 30 张固定开发集本轮原始结果。
- `review-regression-characterization.json`：6 张专项开发集本轮结果。
- `holdout-evaluation.json`：16 张首次冻结留出输入的双路原文、自动字段、值指标、耗时、未人工复核/原版未测状态。
- `integration-execution.json`：11 组运行、15 次真实系统测试执行的摘要及附件索引；各 `*-summary.json` 是对应 xcresult 摘要。
- `contacts-authorized-real-contacts-3.json`、`contacts-limited-real-contacts-4.json`：实际权限和全部值/标签创建更新回读及清理；真实系统 UI 的许可、有限选择、拒绝和重启另有截图。
- `real-ui-readback-real-ui-contacts-readback.json`：真实 HEIC UI 的初始自动快照、人工改名后最终字段、SwiftData 绑定与系统联系人回读；早先 PNG 场景在 `contacts-authorized-real-ui-contacts-readback.json`。
- `png-readback-real-import-format.json`、`real-ui-readback-real-import-format.json`、`jpeg-readback-real-import-format.json`：真实选图保存后原图格式/哈希/OCR；HEIC/JPEG 源文件另见 `TestData/SystemImportFormats`。
- `guard-default-summary.json`、`guard-opt-in-summary.json`：新增显式启用保护的补充验证；默认 2 跳过为预期保护，启用后 2 通过，不能与核心的 0 跳过混为同一结果。`guard-opt-in-real-contacts-3.json` 为该次写入与清理回读。
- `release-install.json`、`R5-release-fresh-cards.png`：从实际交付 zip 校验并全新安装的启动记录；构建输入与包哈希在 `Artifacts/R5_BUILD_MANIFEST.json`。

原始 xcresult 位于文档记录的本机 `/tmp/CardlyR5-*.xcresult`，没有将体积较大的临时测试包提交到 Git；此目录保留持久摘要、逐项核心测试树、关键附件及输入/产物校验值。失败的探索性运行不计作通过，最终正式结果采用索引中的成功运行。真实系统发现的相册呈现问题已修复后重测。

所有模拟器操作限定为同一台 Cardly-R5-Validation，关闭测试并行；验收结束关闭该设备释放资源，保留已安装 Release 供后续手动打开。
