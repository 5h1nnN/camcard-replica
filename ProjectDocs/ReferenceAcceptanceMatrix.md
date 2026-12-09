# Reference Test Suite 验收矩阵

建立日期：2026-12-07，R0；2026-12-09 按 R5 更新真实相册、Contacts、冻结留出测量及 Release 全新安装。项目改进计划已完成；本表保留各场景的实际验证方式和结果。

验收范围：使用项目自建测试集，不限定 CamCard 版本，不要求真机测试或签名包。**历史验证**表示来自此前阶段文档；各阶段的**本轮测试**需对应结果记录；相机硬件场景按代码、编译及模拟器可执行路径记录，不标为硬件实测。模拟替身与真实系统调用分别说明。

执行结果与 xcresult 索引分别记录在 [R0](StageR0AcceptanceBaseline.md)、[R1](StageR1MultipleContacts.md)、[R2](StageR2ImageReview.md)、[R3](StageR3DetailActions.md)、[R4](StageR4GuestStartup.md) 和 [R5](StageR5ValidationAndDelivery.md)。表中代码证据用于定位，不能单凭存在测试方法就视为已执行通过。

| 场景 | 前提与输入 | 操作与预期 | 核实现状 | 证据与替身边界 |
|---|---|---|---|---|
| T01 首次启动 | 干净安装、零记录、未登录 | 启动后可达空名片夹，扫描入口可用 | **游客路径通过；R5 实际全新安装 Release** | R4 普通冷启动测试继续通过；R5 从交付 zip 卸载/安装，无测试参数启动到零记录名片夹，[安装记录](R5Evidence/release-install.json)及截图；限模拟器 |
| T02 进入扫描 | 空名片夹或已有记录 | 点扫描，显示拍摄页并可返回原标签 | 历史验证；本轮 UI 复核 | `testCaptureReviewResultAndDetailFlow`、`testEmptySearchKeyboardAndCardsTabStateAreStable`；页面真实，拍照输入为 Fixture |
| T03 相机权限 | 相机权限分支与模拟器不可用状态 | 允许可预览；拒绝可退出/去设置，不死锁 | **按作业范围完成**：权限分支已实现，模拟器提供相册入口 | `CameraCaptureController` 代码与专有分支编译证据；硬件授权实测不在本次作业范围 |
| T04 拍摄 | 拍摄确认流程与固定图片输入 | 预览→拍照→确认→识别，支持重拍/取消 | **按作业范围完成**：拍摄实现、确认/重拍/取消及模拟器流程 | 相机专有分支无签名编译通过；UI 快门注入固定图片，系统相册另有真实选图证据 |
| T05 相册导入 | 合法 PNG/JPEG/HEIC，系统选图器 | 选图→调整与预览→确认识别；取消不生成记录 | **R5 三种格式真实 PHPicker 通过；取消与裁剪页重选通过** | 修复关闭选择器与呈现裁剪冲突；实际落盘 UTI、SHA、原图与 OCR 见 R5 的三种格式回读 JSON；无 `-UITesting` |
| T06 边缘检测 | `boundary.png` 与现有倾斜卡 | 检测并显示区域；手动拖角、旋转、确认/取消 | **R2 已实现手动调整与区域确认** | `CardCropTests` 几何/方向/确认断言；`testReviewOpensManualCropEditor`、拖角及旋转重启 UI 已改为普通断言 |
| T07 OCR | 原 30 张固定集、中英卡、空白对照 | 标准卡非空原文；空白无文字；引擎错误单独提示 | R5 原固定集 224/224 OCR 值；新留出 105/111，文字卡 14/14 非空、空白 0/2 误报 | 真实 Vision；新集字符错误见 [留出报告](HoldoutEvaluation.md)。引擎故障使用注入，实际运行 0 引擎失败 |
| T08 字段结构化 | 固定 Ground Truth、专项多值卡 | 字段正确分类，所有候选可核对 | R5 固定 270/270；同类/同行多值通过；新留出五类标量 73/80、电话 28/28、邮箱 13/18 | 分类与集合分开评分；新布局存在公司/职位解析偏差，自动字段提供人工核对路径 |
| T09 缺失字段 | `missing.png`、原集缺失字段卡 | 不生成不存在的网站、地址、联系方式 | 历史验证；R0 再测空字段与固定集 46 项 | `testChineseCardParsingKeepsMissingWebsiteEmpty`、`testMissingFieldsAndSecondaryRawTextArePreserved` |
| T10 多电话分类 | 同时有 Mobile/Office/Fax | 各值分类、保存和显示正确 | 已有实现和历史测试；本轮回归 | `testMultiplePhoneTypesAreClassifiedWithoutLosingFax`；第二个同类型电话另按 RV01 验收 |
| T11 人工修改 | 有识别草稿 | 修改字段后确认保存；取消不覆盖旧记录；可补录多值 | **R1 支持添加、改类型、排序、删除和取消** | `testReviewCanAddAndPersistSecondPhoneAndEmail`、`testContactRowsCanChangeTypeMoveDeleteAndCancel`，真实表单与存储 |
| T12 保存 | 核对后确认 | 列表出现记录，取消无半成品，失败可重试 | 历史验证；本轮回归 | `testPersistenceCreatesUpdatesSearchesAndDeletesCardWithImage`、核心 UI 流程；SwiftData 与文件真实 |
| T13 详情 | 已保存完整字段 | 所有字段可查看；正文还要求原图、电话/邮箱/网站操作 | **R3 支持图片切换缩放、电话/邮件/网站/地图交接及失败恢复** | `testDetailDisplaysEverySavedContactField`；原 R3 预期失败已转为 `testDetailShowsImagesAndHandsWebsiteAndAddressToSystemApps` 普通断言，实际打开 Safari/地图；其余链接构造及失败恢复另有专项测试 |
| T14 编辑 | 已保存记录及原图 | 修改姓名/公司保存，列表、详情同步；取消不改 | 历史验证；本轮回归 | 持久化单元及 `testSavedCardPersistsCanBeSearchedEditedAndDeleted` |
| T15 搜索 | 姓名、公司、职位、电话、邮箱 | 搜索片段返回正确记录；不存在内容为空 | **R1 支持搜索全部电话/邮箱及电话号码格式归一化** | `testPhoneQueriesIgnoreSeparators`、`testPhoneSearchAndEmptyQueriesDoNotMisMatchText` 和重启 UI 搜索；普通文字不会走空数字串匹配 |
| T16 标签/分组 | 已保存记录及自定义分组 | 新建→添加成员→按组查看→移除/删除，不删名片 | 历史验证；本轮回归 | `testCardGroupsCreateRenameAssignAndDeleteWithoutDeletingCard`、分组 UI 测试；真实 SwiftData |
| T17 删除 | 已保存记录及图片 | 确认后列表消失、图片清理；取消仍存在 | 历史验证；本轮回归 | 持久化单元和编辑删除 UI；正常路径真实文件清理 |
| T18 持久化 | 保存并人工修改、备注、分组 | Kill→Relaunch，字段、图像、分组保留 | R1–R4 升级/重启继续通过；R5 实际选图→自动快照→姓名人工修改→同一系统联系人→重启通过 | [实际字段链](R5Evidence/real-ui-readback-real-ui-contacts-readback.json)独立读 SwiftData、两图与 CNContactStore；无 `-UITesting`；旧图仍标来源未知 |
| T19 导出 | 已确认字段、完整/有限/拒绝权限 | 真实 Contacts 创建/更新，全部值及标签映射正确 | **R5 专用模拟器真实系统通过**：完整和有限权限写入/更新；拒绝无写入且可恢复 | 实际权限 raw 3/4，4 电话/2 邮箱/网站/地址及标签独立回读，同 identifier 更新及旧值移除；真实系统授权 UI 截图见 R5；核心 UI 中 `-UITesting` 成功提示仍仅为替身 |
| T20 异常 | 取消、坏图、空图、权限拒绝、空字段、存储失败 | 无半成品；可返回/重试；无文字与执行失败区分 | R0/R2 故障分类与回滚继续通过；R5 实际相册取消、重选及 Contacts 拒绝/恢复通过 | 文件/数据库失败为注入，空白为真实 Vision；恢复权限后拒绝探针 0 项；实际权限结果分别记录，不混用 `.denied` 与 `.restricted` |

## 评审主题到扩展验收的映射

| 主题 | 明确验收 | R0 保护方式 | 完成结果 |
|---|---|---|---|
| R01 多值/加号 | RV01、RV02、RV03 | R0 预期失败已在 R1 转为普通断言，保留完整多值 GT | R1 数据链/升级通过，R5 真实全/有限权限 Contacts 值、类型及同 identifier 更新已验证 |
| R02 手动裁剪 | RV05 | R0 裁剪 UI 预期失败已转为普通断言；增加坐标、方向及流程测试 | R2 已实现坐标、交叉/越界、确认取消及重识别保护 |
| R03 游客 | RV08 | 首启预期失败转为普通断言，增加真实启动与登录退出/重启覆盖 | R4 已实现；本地业务不受登录阻断，首页和可选登录演示保留 |
| R04 电话搜索 | RV04 | R0 预期失败已转为普通断言，增加重启搜索 UI | R1 已验证格式变体命中、普通文字不误匹配 |
| R05 系统操作 | RV07 | 预期失败转为普通断言；URL/分派单元、失败注入与真实 Safari/地图 UI | R3 已实现系统交接及不可用时恢复，不将交接提示称为通话/发送成功 |
| R06 看图 | RV07 | 图片角色/解码单元、切换缩放与真实删图后的字段编辑 UI | R3 已实现图片浏览及缺图恢复，历史留存图片不假称原图 |
| R07 交付范围 | RV10 | 记录代码、编译及模拟器实际流程 | 已完成 R5 模拟器 Release 全新安装启动；符合约定交付范围 |
| R08 原版参考 | RV11 | 记录已有原版版本及观察环境 | 已完成参考截图和 8.66.0 UI 观察整理；不要求指定版本对照 |
| R09 数据评估 | RV11 | 开发固定集与首次冻结留出分开计分，未按留出成绩调优 | 已完成自建集评估并公开逐卡偏差，成绩限定于所测输入 |
| N01 原图/快照 | RV06 | 原图字节预期失败已转为普通断言；真实文件库重启及失败回滚 | R2 已独立保存原图、处理图、自动快照，旧库不伪造恢复 |
| N02 回归门禁 | RV09 | 强门禁、错误阶段留存、空/错/异常变异测试 | R0 执行证据显示门禁能拒绝退化，标准集满足冻结期望 |

## 验收范围与参考环境

| 条件 | 已核实资料 | 状态 |
|---|---|---|
| 原版参考版本 | 评审使用 8.63.1、8.65.0；本机 UI 观察使用 8.66.0（构建 `8.66.0.2611131912`） | 作业不限定版本，分别记录来源 |
| 原版参考环境 | macOS iOS 兼容窗口，简体中文；未登录名片夹和新增菜单 | 已归档的 UI 参考 |
| iOS/设备/语言 | iPhone 17 Pro、iOS 26.4、简体中文/浅色；Xcode 27.2 | 已记录并用于本地回归 |
| 数据集和 Ground Truth | 自建 30 张固定集、6 张专项集、16 张冻结留出输入 | 已分别计分并保留哈希及原始结果 |
| 交付环境 | Release 模拟器包全新安装启动，相机专有分支编译通过 | 作业不要求真机测试或签名包 |

以上为用户确认的作业范围，R0–R5 改进计划已完成。测试方式和识别成绩仍按实际证据记录。
