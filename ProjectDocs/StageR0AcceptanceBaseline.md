# R0 验收基线与回归保护

执行日期：2026-12-07。执行前提交：`6ffb9af`（评审材料、核实计划和 README）。

本阶段建立可检出退化的测试和可追溯的验收记录。R1–R5 的业务缺口继续保留，不能因 R0 测试命令返回成功而宣布它们已经修复。

## 本阶段交付

- [T01–T20 验收矩阵](ReferenceAcceptanceMatrix.md)：输入、预期、证据、替身边界、历史状态及待补条件。
- [专项回归集](../TestData/ReviewRegression/README.md)：6 张确定性虚构图片、完整原文、多值 Ground Truth、已知四角、号码格式变体及 SHA-256。
- [冻结策略](../TestData/ReviewRegression/baseline.json)：原 30 张 Ground Truth 和图片校验表哈希，270/270 字段、224/224 OCR 值召回、30/30 非空 OCR、零底层错误。
- `ReviewRegressionTests`：流水线故障分类、单分支恢复、双分支失败、空图手动填写、数据完整性及多值指标。
- UI 与单元的严格预期失败：同类多值、同行多值、电话号码归一化、原图保存、加号、手动裁剪、游客进入和详情能力。

## N02 修正

流水线不再用 `try?` 把所有 OCR 异常当成空文本。结果包含 `issues`，只记录阶段、NSError domain 和 code，不收集图片、联系人内容或底层错误描述。阶段为边缘/校正、原图 OCR、校正图 OCR。

一个 OCR 分支失败仍可采用另一个成功分支，同时保留失败证据；两个分支均执行失败才报告识别失败。一个分支正常完成但无文字时，允许走无文字流程。自动校正发生错误时保留诊断并回到原图识别；正常未检测到四边形不算异常。

`CardImportSession` 在引擎执行失败时使用已有可恢复错误提示，保留之前的字段和图片；无文字图片仍可手动填写。通过注入验证错误分支，不依赖 Vision 偶然报错。

固定集基准先验证 Ground Truth、校验表及原始 30 张图片哈希，再运行真实 OCR。结果仍附 JSON，但增加硬性门禁：不能漏卡、漏字段、返回空 OCR、减少正确字段、降低 OCR 值召回或隐藏底层错误。门禁变异测试故意提供空 OCR、错误字段、缺失记录、流水线异常和底层诊断，验证它们被拒绝。

## 已知问题的记录方式

`testKnownGap*` 使用严格 `XCTExpectFailure`。其中的断言表达修复后的预期，现状仍失败，xcresult 将其标记为预期失败。修复后若忘记移除标记，unexpected success 会令测试失败。相关用例和原因不会隐藏为 skip。

外部操作不存在稳定模拟器验证条件时使用明确待验收项：真机相机权限/拍摄、真实 Contacts 权限与写入、原版同卡测试。现有联系人 UI 测试仍是模拟成功，不提升其证据等级。

## 环境与复现

本轮工具：Xcode 27.2（27B52），iOS Simulator SDK 27.2；Deployment Target 保持 iOS 26.4。

运行设备：既有 iPhone 17 Pro，iOS 26.4，UDID `5B47D4ED-71E2-4E3B-9933-1537BD6441AE`。设备由 `simctl list devices available` 本轮重新发现；不使用历史名称猜测目的地。测试期间最多启动这一台设备，禁用并行测试与并行模拟器目的地。

```bash
xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,id=5B47D4ED-71E2-4E3B-9933-1537BD6441AE' \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -derivedDataPath /tmp/CardlyR0DerivedData \
  -resultBundlePath /tmp/CardlyR0-Final.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

设备 UDID 是本机值，其他机器先重新发现可用设备；不能同时运行多台 iPhone 模拟器。

## 验证结果

最终结果：测试命令退出码 0，56 项执行，48 项普通通过、8 项严格预期失败、0 项意外失败、0 项跳过。单元/基准 44 项，UI 12 项；测试期间只有上述 iPhone 17 Pro 启动，结束后没有启动中的模拟器。

最终构建无编译 warning；Xcode 输出了 `Supported platforms ... is empty` 和 debugger lookup 等工具诊断，未产生测试失败，结构化结果中的 runtime warnings 为空。首轮新增测试曾有 Sendable 转换警告，已修正并在最终完整运行中消除。

| 固定 30 张指标 | 本轮结果 |
|---|---:|
| 非空 OCR | 30/30 |
| 非空字段正确 | 224/224 |
| 空字段保持为空 | 46/46 |
| 全字段正确 | 270/270 |
| OCR 值召回 | 224/224 |
| 透视校正来源 | 11/30 |
| 流水线执行失败/底层 issue | 0/0 |
| 总耗时 | 43.370 秒 |

这次耗时受编译器/SDK 和机器负载影响，不宣称是相对历史 63.589 秒的算法加速；本阶段没有改动字段分类规则或双路径评分。

专项 6 张全部完成真实 Vision 流水线，5 张有文字、空白图无文字，底层错误为 0。自动字段的多值基线如下，不能被记录为业务通过：

| 样本 | 手机值召回 | 邮箱值召回 | 说明 |
|---|---:|---:|---|
| multi | 1/2 | 1/2 | 座机与传真各 1/1；第二个同类型值丢失 |
| inline | 0/2 | 1/2 | 同行两个手机号均未结构化；第二邮箱丢失 |
| missing、blank | 空值正确 | 空值正确 | 未生成联系方式 |
| boundary、search | 各 1/1 | 各 1/1 | 本专项输入的识别结果，不代表独立泛化能力 |

八个预期失败测试为：`testKnownGapMultipleContactsReachExport`、`testKnownGapInlineContactsReachExport`、`testKnownGapPhoneQueriesIgnoreSeparators`、`testKnownGapOriginalImageSurvivesSavingCorrectedResult`，以及 UI 中的游客、加电话、手动裁剪、详情看图与系统动作四个测试方法。最后一个方法含两个缺口，预期失败方法数不等于评审主题数。

机器可读证据已保存到仓库：

- [测试摘要](R0Evidence/test-summary.json)和[完整用例结果](R0Evidence/test-results.json)。
- [30 张逐卡结果](R0Evidence/business-card-dataset-benchmark.json)和[专项多值结果](R0Evidence/review-regression-characterization.json)。
- [执行环境与源码哈希](R0Evidence/execution.json)，将结果绑定到本轮未提交源码快照。

本机完整结果包位于 `/tmp/CardlyR0-Final.xcresult`，为临时文件、不进入 Git；仓库中的导出 JSON 不依赖它继续存在。首轮 54 项结果用于发现测试警告，最终结论只采用上述 56 项运行。

## 原版与统一数据条件

本轮只读检查确认本机安装 CamCard 8.66.0、构建 `8.66.0.2611131912`、Bundle ID `com.intsig.camcard.lite`。这是已安装版本，不是教师锁定版本的证明，也没有重新执行原版同卡 OCR。

教师锁定版本、原版 iPhone 环境与免费/登录条件、统一测试集/GT 及真机签名条件尚未取得，详见验收矩阵。`devicectl` 本轮发现的两条设备记录均明确标记 `reality: simulated`，未发现物理设备，未向任何设备安装真机包。这些项目保留待补；本轮既有 30 张和新增 6 张全部属于开发回归输入，不冒充独立留出评估。
