# R5 完整回归与交付证据

执行日期：2026-12-09；开始前基线 `643c0bc`，工作区干净。用户确认暂时没有教师统一集、锁定原版或真机签名材料，按现有条件推进。

本记录分别列出已执行和外部待验收项。测试绿灯不替代 T01–T20 的逐项判定，不将合成评估、模拟 Contacts 提示或无签名编译当作真实设备验收。

## 环境与隔离

新建专用 `Cardly-R5-Validation`，型号 iPhone 17 Pro，iOS 26.4（23E244），UDID `9D5ADE91-CEDC-467D-941F-FF2B88308F7F`。创建前其他模拟器均为关闭状态，本轮只启动这一台；Xcode 测试关闭并行，最大目标数 1。

Xcode 27.2（27B52）、SDK 27.2、Deployment Target 26.4。真实 Contacts 测试只创建虚构的 R5 标记联系人，清理仅限这些标识，不删除系统地址簿或默认示例联系人。

设备与签名核查未发现实体 iPhone，`security find-identity -v -p codesigning` 返回 0 个有效签名身份。原版安装信息仍为 Mac iOS 兼容版 CamCard 8.66.0（8.66.0.2611131912）；没有教师锁定版本和同一 iPhone 条件。

## 真实相册、OCR 与系统联系人

测试不带 `-UITesting`：从真实系统照片选择器选择专项 `multi.png`，后续以 HEIC 再跑完整流程，使用真实 Vision，核对保存，再通过真实系统通讯录授权创建联系人；修改姓名为 `Morgan Reed R5 Verified` 后更新并重启。独立的 `CNContactStore` 读取断言检查系统标识、全部联系方式、标签以及自动快照与最终字段链，不能只看 App 的成功提示。

真实相册流程暴露并修复了先前未被 Fixture 路径覆盖的问题：系统照片选择器尚未完成关闭时呈现裁剪页，可能留下未初始化的编辑器。现在选择器由可控的 `PHPickerViewController` sheet 承载，等 `onDismiss` 后再进入裁剪或应用重选结果；读取数据不经 UIImage 重编码。视图初始化使用结构化任务，已关闭的选择器忽略迟到回调。

真实系统 UI 另覆盖取消选图不生成记录、裁剪页重新选图、完整两阶段授权。iOS 的第二阶段“共享所有 N 位联系人”按钮按实际无障碍标签定位，不以预先授权替代首次系统弹窗。

有限访问和拒绝权限单独执行，再恢复全权限审计拒绝期间没有新建标记联系人。有限访问必须由运行时实际返回 `.limited` 才计为通过；仅设置 simctl 的 `contacts-limited` 服务不能自行证明它等于该状态。[Apple 的有限联系人访问说明](https://developer.apple.com/documentation/contacts/cnauthorizationstatus/limited)将其定义为用户选择的联系人子集。

| 实测条件 | 结果与证据 |
|---|---|
| 全权限 `.authorized`（raw 3） | 创建 4 电话、2 邮箱、网站、地址；更新同 identifier 并移除旧值；[逐值/标签回读](R5Evidence/contacts-authorized-real-contacts-3.json) |
| 有限权限 `.limited`（raw 4） | 系统界面只选择 Morgan；更新选中项成功；新建、读取、更新自身项成功；[实际权限与回读](R5Evidence/contacts-limited-real-contacts-4.json) |
| 拒绝 `.denied` | exporter 返回 permissionDenied；实际 UI 可取消且保留名片；恢复权限后独立查询拒绝探针为 0；[错误证据](R5Evidence/contacts-denied-real-contacts-denied.json)、[后置审计](R5Evidence/denial-audit-real-contacts-denial-audit.json) |
| 原图格式 | 实际落盘 `public.png` 52,257 bytes、`public.heic` 33,070 bytes、`public.jpeg` 77,796 bytes；[PNG](R5Evidence/png-readback-real-import-format.json)、[HEIC](R5Evidence/real-ui-readback-real-import-format.json)、[JPEG](R5Evidence/jpeg-readback-real-import-format.json) 均有 UTI、SHA、路径、OCR 及多值断言 |
| 自动到人工到最终记录 | 初始姓名 Morgan Reed，人工加 R5 Verified，重启后同一系统 identifier、4 电话和 2 邮箱；[完整字段链](R5Evidence/real-ui-readback-real-ui-contacts-readback.json) |

11 组分阶段运行共 15 次测试执行全部通过，0 失败/跳过，索引见 [integration-execution.json](R5Evidence/integration-execution.json)。这是包含重复场景的执行次数，涉及 13 个不同测试方法，不与核心套件合算。联系人 UUID 仅来自专用模拟器虚构数据；每次标记写入和 UI 样本均已清理，未删除系统自带联系人。

集成类增加 `R5_ENABLE_SYSTEM_INTEGRATION` 显式启用保护：默认选取两个方法验证得到 2 项有意跳过、0 失败；通过专用模拟器检查后再启用，同两个方法（真实写入/清理和真实 JPEG UI）2/2 通过。见 [默认保护](R5Evidence/guard-default-summary.json)、[显式启用](R5Evidence/guard-opt-in-summary.json)。普通 Cmd-U 不会自动触发这两个类的系统操作；App 本身不带 `-UITesting`，仍走真实系统服务。

## 冻结合成留出评估

在运行 OCR 前生成并检查 [16 张新输入](../TestData/HoldoutDataset/README.md)：14 张有文字、2 张无文字，包括宋体/Hiragino/Times/Menlo、竖版、分栏、同行多值、旋转、透视、合成光斑、阴影和低照度。冻结图片、完整 GT、字体及识别源码哈希，生成器拒绝覆盖已经冻结的目录。

识别代码不按本集成绩调优。本集不是教师或第三方真实照片集，不能宣称已经证明泛化。评价分别给出标量字段、OCR 值召回、电话号码值集合、手机/座机/传真分类、邮箱值召回与精确率及耗时；邮箱未印类型，不猜测其工作/个人分类。

每卡保留原输入哈希、两路 OCR、所选路径、自动结构化字段和错误；未执行人工复核的样本明确记为未复核、最终联系人为空，不用 GT 自动填充成绩。真实 UI 的姓名编辑与最终 Contacts 记录另作可追溯链证据。每卡原版结果均为“未测”，不默认原版全对。

首次结果：OCR 值召回 105/111（94.59%），五类标量 73/80（91.25%，含空值），全部电话值及分类 28/28；邮箱值精确率/召回率均 13/18（72.22%）。14 张文字卡均有 OCR，2 张空白无误报，0 引擎失败，平均 1.545 秒/张。新集暴露的职位遗漏、邮箱字符及姓名误识别如实保留，本轮未改识别规则。详见 [首次留出报告](HoldoutEvaluation.md) 和 [逐卡原始 JSON](R5Evidence/holdout-evaluation.json)。

原固定 30 张仍为 270/270 全字段、224/224 非空字段与 OCR 值召回、46/46 空值，30/30 非空 OCR、0 异常，平均 1.408 秒/张。不同分母不合并；留出评估测试通过不代表所有字段识别正确。

## 回归与产物

核心回归排除两个需人工配置系统权限/数据环境的 opt-in 集成测试类；它们在上节按实际权限单独执行，不计为核心套件的跳过或硬件通过。固定 30 张门禁保持原阈值，不因新集结果降低。

Release 产物通过 `bash Tools/build_release.sh` 构建，版本 1.0（2），记录 SDK、实际架构、源代码/资源哈希、压缩包 SHA-256；随后检查解压并在这台模拟器实际安装启动。无签名真机编译只证明代码可编译，不产出虚假的可安装真机包。

核心套件 `/tmp/CardlyR5-Final.xcresult`：**104 项全部普通通过**，84 项单元/基准与 20 项 UI，0 预期失败、失败、跳过；[摘要](R5Evidence/core-summary.json)、[逐项树](R5Evidence/core-tests.json)。执行 765 秒，固定门禁未降低；既有首页/名片夹/详情/裁剪截图见 [附件索引](R5Evidence/core-attachment-index.json)。测试工程新留出资源仅加入测试 target，未打入生产 App。

无签名真机分支 `generic/platform=iOS` 编译成功（`/tmp/CardlyR5-DeviceBuild.log`）；Release 模拟器构建成功（`/tmp/CardlyR5-Release.log`），无 Swift 编译警告。新包 [CamCardReplica-1.0-R5-iOS-Simulator.zip](../Artifacts/CamCardReplica-1.0-R5-iOS-Simulator.zip)，1.0（2），arm64/x86_64，6,162,935 bytes，SHA-256 `2d6b4f79b41b6716a37f8f2354bff232cf7999ca51342cf32236b75ab73cc47d`。源码基线 `643c0bc` 加本轮改动，实际构建输入逐文件哈希见 [manifest](../Artifacts/R5_BUILD_MANIFEST.json)，不把父提交当作最终包全部源码。

从交付 zip 校验 CRC、解压并验证源哈希后，仅在专用模拟器卸载旧 App、安装 Release，正常启动，无测试参数；实际进入零记录游客名片夹并显示空态示例，[安装记录](R5Evidence/release-install.json)、[截图](R5Evidence/R5-release-fresh-cards.png)。这次是 OS 层重新安装，不只是重置数据库。旧包保留为历史，校验清单同时标明两者。环境核查与冻结验证见 [environment.json](R5Evidence/environment.json)。

## 重跑方法

先确认仅有目标模拟器启动，使用明确 UDID；核心测试命令：

```bash
xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,id=9D5ADE91-CEDC-467D-941F-FF2B88308F7F' \
  -derivedDataPath /tmp/CardlyR5DerivedData -resultBundlePath /tmp/CardlyR5-NewCore.xcresult \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -skip-testing:CamCardReplicaTests/SystemContactsIntegrationTests \
  -skip-testing:CamCardReplicaUITests/RealSystemIntegrationUITests CODE_SIGNING_ALLOWED=NO test
```

真实系统测试有状态依赖，不能把 13 个方法一次选中任意排序。只在名为 `Cardly-R5-Validation` 的专用模拟器使用 `Tools/prepare_r5_system_tests.py <derivedData> <UDID> <output.xctestrun>`，它校验只有这一台启动并给两个测试 runner 注入显式启用变量。使用生成的 `-xctestrun` 和 `test-without-building` 运行选定方法。

本轮顺序：导入专项 PNG（确保最新照片）→重置 contacts 与 contacts-limited→完整真实 UI 首次授权/创建/更新→全权限 API 与 PNG/字段链回读→重置两项权限→有限选择 UI→实际 limited API→撤销两项权限→denied API/UI→grant contacts→拒绝探针审计与 UI 样本清理。`simctl privacy` 的 bundle 均为 `shinn.CamCardReplica`。随后 `bash Tools/run_r5_import_checks.sh <UDID> [全新输出目录]` 可重跑 HEIC 完整授权/回读/清理与 JPEG 导入/回读；它会重置专用 App 的本地名片库和权限，拒绝覆盖已有结果。不得对保存个人数据的模拟器运行。

本轮最后验证新增测试保护，再全新安装 Release；没有重复运行已通过的整套核心测试。原始 xcresult 留在本机 `/tmp`，长期复查请使用已入库 JSON、截图及哈希；临时目录不保证跨清理保留。

## 外部未验收

| 条件 | 当前状态 | 后续动作 |
|---|---|---|
| 教师统一测试集与 GT | 用户确认暂无 | 收到后另行冻结、独立计分 |
| 锁定原版与同一 iPhone 环境 | 只有 Mac 兼容版与历史 UI 证据 | 按锁定条件同卡录屏/截图并逐项比较 |
| 原版同卡 OCR | 本轮未测 | 不用官网描述或本项目分数代填 |
| 实体相机权限/拍照/重拍/后台返回 | 无实体 iPhone | 有设备后完成 T03/T04/T20 硬件步骤 |
| 真机安装包 | 0 有效签名身份 | 提供证书/配置与设备后签名安装 |
| 系统受限权限 | 无 MDM/家长控制环境 | 不将普通拒绝冒充 `.restricted` |

R5 本轮可执行工作已完成，上述项目仍保留待验收；不会据此宣称 Reference Test Suite 已全部通过。
