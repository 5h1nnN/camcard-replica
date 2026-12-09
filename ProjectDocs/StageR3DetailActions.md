# R3 详情图片与系统联系操作

执行日期：2026-12-08。开始前基线：`d0668a5`，工作区干净。范围对应改进计划 R05/R06；游客入口和完整验收交付随后在 R4/R5 完成。

## 详情图片

详情页增加“查看名片图片”。已确认来源的新记录可切换原始图片与处理图片，历史单图显示“留存图片，无法确认是否为原始版本”。独立存在的历史来源也可查看，不从文件名推断原始性，不伪造缺失的原图。

图片浏览器支持双指缩放、拖动、双击放大/还原，以及放大、缩小和还原按钮。缩放范围为 1–6 倍，每次切换图片重新适配视口。完整图片保持宽高比，浏览不会重新编码或修改保存文件。

图片服务在后台逐张读取并检查是否可解码。某一张丢失、损坏或路径无效不会阻断其他图片；当前版本不可用时显示恢复说明，仍可返回详情或进入字段编辑。编辑时各角色图片独立尝试读取，图片读取异常不会阻止编辑已保存字段。核对页缺图时显示明确的不可用状态，不使用演示名片代替用户图片。

## 系统联系操作

| 入口 | 行为 |
|---|---|
| 电话字段 | 对该行号码构造 `tel:` 并交给系统 |
| 快捷电话 | 一项时直接使用；多项时先选择带类型的号码；仅有座机也可用 |
| 邮箱字段 | 对该行邮箱构造 `mailto:`，由系统邮件应用处理 |
| 网站字段 | 保留 HTTP/HTTPS；缺少协议时补 HTTPS；拒绝其他协议和带账号密码的 URL |
| 地址字段/快捷地址 | 使用 Apple Maps 地址搜索链接，地址作为一个编码后的 `q` 参数 |
| 空字段 | 保留未填写状态，入口禁用，不进入商业占位页 |

URL 构造集中在 `CardContactAction`。电话保留数字、开头的 `+`、`*`、`#`，去掉常见排版分隔符；不明确的扩展写法不会擅自转换，无法打开时可以复制原文。邮箱的问号、井号和百分号不会成为 URL 查询/片段；中文地址、空格、`&`、`#` 和 `+` 均保持为地址内容。

外部操作只在用户点击后执行。系统不接受 URL 时展示可滚动的原始值，支持复制、返回详情和编辑。模拟器拨号直接说明无法通话，不显示已拨通；系统接受 URL 也不显示已发送邮件或已完成通话。应用从系统返回后保持在原名片。

## 验证边界

专项单元测试覆盖 URL 正反例、编码、长值、电话格式、错误协议、模拟器限制、打开失败，以及图片角色与部分缺图/损坏。已有原图、处理图和识别快照测试保持不变。

UI 使用原有 `-UITesting` 固定 OCR 字段，但真实执行表单、存储、图片浏览和缩放。Safari/地图用例调用真实系统应用并验证返回后的详情。`-UITestingContactActionsUnavailable` 仅在同时有 `-UITesting` 时注入打开失败；它不作为真实系统交接成功证据。`-UITestingRemoveSavedImages` 在测试重启时实际删除本轮虚构名片的图片文件，保留数据库引用，用于验证真实缺图后的字段编辑。

本阶段验证系统入口交接和不可用时恢复，不将交接等同于通话接通或邮件已发送。系统联系人 Contacts 创建、更新及权限随后在 R5 单独验收，与本阶段链接跳转结果分别记录。

## 执行环境与最终结果

固定设备：iPhone 17 Pro / iOS 26.4，UDID `5B47D4ED-71E2-4E3B-9933-1537BD6441AE`。仅使用这一台模拟器，测试并行关闭；Xcode 27.2（27B52），SDK 27.2，Deployment Target 26.4。

```bash
xcodebuild -quiet -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,id=5B47D4ED-71E2-4E3B-9933-1537BD6441AE' \
  -derivedDataPath /tmp/CardlyR3DerivedData \
  -resultBundlePath /tmp/CardlyR3-Final3.xcresult \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  CODE_SIGNING_ALLOWED=NO test
```

最终完整回归退出码 0：**96 项，95 项普通通过、1 项严格预期失败、0 意外失败、0 跳过**。78 项单元与基准全部通过；18 项 UI 中 17 项普通通过，仅 R4 游客门控继续预期失败。R3 的 8 项专项单元与 4 项 UI 流程全部普通通过；不将测试数量等同于 Reference Test Suite 全部业务已经验收。

真实 Vision 的固定 30 张基准仍为 270/270 字段、224/224 OCR 值召回、46/46 缺失字段、30/30 非空 OCR、零流水线错误；12 张选用自动校正。Ground Truth 和图片校验表 SHA-256 与 R0–R2 一致，未降低门禁或修改样本。

`generic/platform=iOS`、`CODE_SIGNING_ALLOWED=NO` 的最终源码构建退出码 0。没有新增 Swift 编译警告，xcresult 运行时警告为空；Xcode 的通用设备及调试器诊断不作为产品警告。未安装或测试实体设备。

最终 UI 回归特别验证：放大后直接切换另一版本会回到完整适配，不重放上一张的缩放指令；图片文件丢失后，浏览器与核对页都显示真实缺图状态，字段仍能修改、保存并在详情显示。

证据目录：[R3Evidence](R3Evidence/)。[执行环境、命令与源码哈希](R3Evidence/execution.json)、[测试摘要](R3Evidence/test-summary.json)、[完整测试树](R3Evidence/test-results.json)、[Safari/地图交接活动](R3Evidence/system-app-handoff-activities.json)、[30 张逐卡结果](R3Evidence/business-card-dataset-benchmark.json)、[6 张专项结果](R3Evidence/review-regression-characterization.json)。原始结果包 `/tmp/CardlyR3-Final3.xcresult` 未加入 Git。

已查看最终固定尺寸截图并与原参考详情页核对：深色头部、摘要卡、四个快捷入口、分组整行点击和底部动作保持原结构，新增图片入口；图片浏览和恢复界面的按钮可见且可返回。放大状态允许平移查看超出视口的内容，适配状态完整显示图片。

| 图片切换与适配 | 缺图后仍可编辑 |
|---|---|
| ![处理图片](R3Evidence/R3-processed-image.png) | ![缺图核对状态](R3Evidence/R3-edit-missing-image.png) |

另存 [详情入口](R3Evidence/R3-detail.png)、[原始图片放大](R3Evidence/R3-original-zoomed.png)、[拨号不可用与复制](R3Evidence/R3-phone-unavailable.png)、[缺图浏览状态](R3Evidence/R3-missing-images.png)。后续 R4/R5 已完成，详见对应阶段记录。
