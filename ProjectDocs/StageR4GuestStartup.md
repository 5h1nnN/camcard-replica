# R4 游客进入与冷启动

执行日期：2026-12-08。开始前基线：`13f8c48`，工作区干净。对应评审 R03；R5 的硬件、真实 Contacts、独立数据集及交付证据仍由后续阶段处理。

## 生效的导航约定

本阶段明确替代原基础计划中“先演示登录、再使用本地功能”的约定。原始资料保留作历史记录；当前执行约定以本记录和改进计划 R4 为准。

| 场景 | R4 行为 |
|---|---|
| 普通启动 | 展示原开屏，自动进入主界面的名片夹标签 |
| 干净本地库 | 直接显示空名片夹，拍摄/相册入口可用 |
| 有已保存记录 | 直接进入名片夹，已有字段及图片仍可使用 |
| 冷启动/终止后重启 | 不显示登录门控，不要求勾选协议；初始标签固定为名片夹 |
| 查看首页 | 点击“首页”标签，原首页内容与入口继续保留 |
| 可选登录 | 从“我 → 登录演示”进入，保留手机号外观、协议说明、主按钮及其他登录方式 |
| 取消登录演示 | 返回进入前的页面，不重置标签、业务路径或名片数据 |
| 完成登录演示 | 勾选协议后返回原页面，不发起真实认证、不宣称账号已登录 |
| 协议与其他登录方式 | 保留可退出的统一演示反馈，仅约束这次可选演示 |

```text
普通启动 → 原开屏 → 名片夹（游客）
                         ├─ 拍摄/相册 → 调整确认 → OCR → 核对保存
                         ├─ 搜索/详情/编辑/分组/导出
                         ├─ 首页/企业
                         └─ 我 → 登录演示 → 返回“我”
```

登录由全局启动阶段改为普通导航路径，不再替换主界面。重复点击不会叠加多个登录页，关闭只移除当前登录路径；迟到的开屏回调不能将正在使用的页面重置。开屏延时使用可取消任务，避免页面离开后继续触发跳转。

不新增账号状态、凭证、远程服务或数据库迁移。选择登录演示、取消及完成均不清空本地存储；重启也不恢复上次停留的登录页。

## 验证方法与边界

导航单元测试覆盖初始标签、开屏完成、可选登录返回、重复进入、迟到回调及无关详情路径保护。R0 的游客预期失败转为普通断言；既有 UI 测试的入口辅助方法改为游客访问首页，不再执行登录后才运行业务。

新增 UI 用例覆盖普通启动与重启、可选登录取消/协议提示/完成，以及游客保存、搜索、导出入口、可选登录后终止并恢复已保存字段和图片。普通冷启动用例不带 `-UITesting`，使用产品实际开屏与路由；清空用例通过既有测试参数重置虚构本地库，恢复用例不重置存储。

带 `-UITesting` 的采集仍使用明确的 OCR Fixture；普通启动后的恢复读取实际 SwiftData 和图片文件。Contacts 的 UI 导出仍是原有显式替身，本阶段只验证游客不被登录阻断；真实创建/更新与权限仍待 R5。真实 Vision 由固定 30 张与专项样本基准独立覆盖。

固定设备为 iPhone 17 Pro / iOS 26.4，UDID `5B47D4ED-71E2-4E3B-9933-1537BD6441AE`，全程只使用这一台模拟器，关闭并行测试。Xcode 27.2（27B52）、SDK 27.2、Deployment Target 26.4。

## 最终验证

```bash
xcodebuild -quiet -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,id=5B47D4ED-71E2-4E3B-9933-1537BD6441AE' \
  -derivedDataPath /tmp/CardlyR4DerivedData \
  -resultBundlePath /tmp/CardlyR4-Final.xcresult \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  CODE_SIGNING_ALLOWED=NO test
```

最终完整回归退出码 0：**102 项全部普通通过，0 预期失败、0 意外失败、0 跳过**。其中 82 项单元与基准、20 项 UI。原 R0 游客预期失败已转为普通通过，当前源码不再保留 `XCTExpectFailure`。

普通冷启动与游客记录恢复两项均在重启时移除 `-UITesting`，实际执行产品开屏和路由，读取真实 SwiftData 与图片文件。可选登录未同意时仍保留协议提示，取消或完成后回到“我”，已有名片不丢失。测试清空本地库不冒充 OS 卸载重装，系统 Contacts 替身也不计为真实写入。

固定 30 张真实 Vision 基准保持 270/270 字段、224/224 OCR 值召回、46/46 缺失字段、30/30 非空 OCR、零流水线错误；12 张选用校正。Ground Truth 与校验表哈希保持不变，未修改样本或降低阈值。

无签名 `generic/platform=iOS` 构建退出码 0。没有新增 Swift 编译警告，xcresult 运行时警告为空；Xcode 通用设备/调试器诊断不代表产品编译警告。全轮指定同一 iPhone 模拟器，未并行启动其他设备。

证据：[执行命令、环境及源码哈希](R4Evidence/execution.json)、[测试摘要](R4Evidence/test-summary.json)、[完整测试树](R4Evidence/test-results.json)、[普通启动活动](R4Evidence/normal-cold-start-activities.json)、[游客记录恢复活动](R4Evidence/guest-record-restore-activities.json)、[30 张逐卡结果](R4Evidence/business-card-dataset-benchmark.json)、[6 张专项结果](R4Evidence/review-regression-characterization.json)。原始结果包 `/tmp/CardlyR4-Final.xcresult` 未加入 Git。

已检查最终固定尺寸截图：空名片夹、个人页可选登录入口和协议区均可见；对照原登录参考保留主要区域，对照首页检查原卡片、快捷入口和底栏仍可展示。普通冷启动显示名片夹，记录恢复后可打开详情及实际图片。

| 游客名片夹 | 可选登录演示 |
|---|---|
| ![游客名片夹](R4Evidence/R4-guest-cards.png) | ![可选登录](R4Evidence/R4-optional-login.png) |

另存 [个人页入口](R4Evidence/R4-guest-profile.png)、[首页](R4Evidence/R4-home.png)、[普通冷启动](R4Evidence/R4-normal-cold-start.png)、[重启恢复详情](R4Evidence/R4-restored-guest-card.png)。R5 的真实硬件/系统权限、独立集、原版对照及新产物交付继续保持待验收。
