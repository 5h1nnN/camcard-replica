# CamCardReplica

CamCardReplica 是一个使用 SwiftUI 实现的本地名片管理 iOS App。它支持拍摄或从相册导入名片，在设备端完成边缘检测、透视校正、中文/英文 OCR 和字段解析，并提供人工核对、持久化、搜索、分组及系统联系人导出功能。

项目面向移动应用开发课程作业，使用自有品牌、合成素材和虚构测试数据复现完整名片管理流程；账号、会员、企业等非核心商业入口保留可交互的演示界面，不连接真实后端。

## 功能

- 相机拍摄与系统相册导入。
- Vision 名片边缘检测和 Core Image 透视校正。
- 自动边缘检测、四角拖动、90°旋转、校正预览及确认后 OCR。
- 手动确认的区域独立识别；自动识别服务保留原图/校正图双路径择优。
- 简体中文、英文及双语名片识别。
- 姓名、公司、职位、多手机/座机/传真、多邮箱、网站和地址解析。
- OCR 结果人工核对与修改，不对缺失字段进行生成式补全。
- 电话/邮箱可添加、修改类型、排序和删除，兼容升级已有单值记录。
- SwiftData 本地持久化，独立保存原始输入、处理图、自动识别快照和人工确认值。
- 名片列表、搜索、收藏、详情、编辑、备注和删除。
- 详情查看原始/处理/留存图片，支持缩放；电话、邮件、网站及地图系统入口与失败复制。
- 自定义分组、多分组成员关系及智能分组。
- 创建或更新系统联系人，避免重复导出。
- 默认游客使用本地名片功能；“我”页提供可选的登录演示。
- 开屏、登录、首页、名片夹、拍摄、核对、结果和详情等完整 SwiftUI 页面。

## 技术栈

| 模块 | 实现 |
|---|---|
| UI 与导航 | SwiftUI、Observation |
| 数据持久化 | SwiftData、Application Support 图片文件 |
| OCR | Vision `VNRecognizeTextRequest` |
| 边缘检测 | Vision `VNDetectRectanglesRequest` |
| 透视校正 | Core Image `CIPerspectiveCorrection` |
| 相机 | AVFoundation |
| 相册 | PhotosUI `PHPickerViewController`，等待关闭后呈现裁剪 |
| 系统联系人 | Contacts |
| 测试 | XCTest、XCUITest、30 张开发回归卡、6 张专项卡、16 张冻结留出输入、真实系统集成 |

所有识别和数据存储均在设备本地完成，项目不依赖第三方库或网络服务。

## 环境要求

- macOS 与 Xcode 26.4 或兼容版本。
- iOS 26.4 SDK。
- 推荐测试设备：iPhone 17 Pro，iOS 26.4。
- 真机使用相机时需要允许相机权限；导出联系人时需要允许通讯录权限。

Deployment Target 为 iOS 26.4，Bundle Identifier 为 `shinn.CamCardReplica`。

R2–R5 实际验证环境为 Xcode 27.2（27B52）、SDK 27.2、iPhone 17 Pro / iOS 26.4 模拟器；部署版本保持 26.4。

## 快速开始

1. 使用 Xcode 打开 `CamCardReplica.xcodeproj`。
2. 选择 `CamCardReplica` Scheme。
3. 选择一台 iOS 26.4 模拟器或真机。
4. 点击 Run，开屏结束后直接进入游客名片夹；可从“我 → 登录演示”查看原登录外观。

命令行构建：

```bash
xcodebuild \
  -project CamCardReplica.xcodeproj \
  -scheme CamCardReplica \
  -destination 'generic/platform=iOS Simulator' \
  build
```

模拟器没有实体摄像头，应从拍摄页左下角选择相册图片进行测试。真机可使用完整拍摄、边缘检测和透视校正流程。

## 使用流程

```text
开屏 → 名片夹（游客，可切换首页）
                         ↓
                 拍照或相册导入
                         ↓
           边缘检测 / 拖角 / 旋转
                         ↓
                校正预览并确认
                         ↓
                    本地 OCR
                         ↓
                 人工核对并保存
                         ↓
        搜索 / 详情 / 编辑 / 分组 / 通讯录导出
```

首次使用可将 `TestData/BusinessCardDataset/images` 中的图片拖入模拟器相册，再从 App 的相册入口选择图片。

拍摄或选图后可拖动四角、旋转、重置或保留完整图片，预览确认后才开始识别。核对页的裁剪按钮支持再次调整，并在重新识别后选择保留当前字段或采用新字段；人工备注继续保留。

详情中的“查看名片图片”可切换图片版本并缩放。点击联系方式交给对应系统应用；快捷电话有多个号码时先选择。模拟器无法拨号或系统无法打开时，可复制原文或返回编辑，不会显示虚假的通话/邮件发送成功。

本地导入、保存、搜索、分组和导出无需登录。可选登录演示保留协议交互，取消或完成后返回原页面，不发起真实认证，也不影响已有名片；重启默认回到名片夹。

## 测试

只启动一台模拟器，串行运行核心单元、基准与 UI 测试，避免 Xcode 同时创建多个模拟器 Clone。建议将 destination 换成已启动设备的明确 UDID：

```bash
xcodebuild \
  -project CamCardReplica.xcodeproj \
  -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,OS=26.4,name=iPhone 17 Pro' \
  -parallel-testing-enabled NO \
  -maximum-concurrent-test-simulator-destinations 1 \
  -skip-testing:CamCardReplicaTests/SystemContactsIntegrationTests \
  -skip-testing:CamCardReplicaUITests/RealSystemIntegrationUITests \
  test
```

R5 核心回归 **104/104 通过**（84 单元/基准、20 UI），0 预期失败、失败、跳过。专用单一模拟器中，另有真实相册/Contacts 专项 15 次测试执行全部通过：覆盖全/有限/拒绝权限、创建与同 identifier 更新、独立回读全部值/标签、拒绝后审计，以及 PNG/HEIC/JPEG 导入、取消、重选、真实 Vision 和重启。见 [R5 验证记录](ProjectDocs/StageR5ValidationAndDelivery.md)。

系统专项类有显式启用保护，普通 Cmd-U 会跳过它们；核心命令直接排除这两个有状态类。重跑必须使用专用 `Cardly-R5-Validation` 和 `Tools/prepare_r5_system_tests.py`，按 R5 文档顺序配置权限；App 不带 `-UITesting`。保护已另测默认 2 跳过、启用后 2 通过；不要将默认跳过当作系统能力通过。核心 UI 的 Contacts 成功提示仍使用替身，仅专项证明真实写入。

### 30 张名片基准

`TestData/BusinessCardDataset` 包含 30 张确定性合成名片，覆盖：

- 中文、英文和双语排版。
- 旋转、透视、阴影、遮挡、裁边、模糊、噪声和复杂背景。
- 缺失字段及手机、座机、传真分类。
- JSON、CSV Ground Truth、原始 SVG、联系表和 SHA-256 校验值。

运行基准：

```bash
xcodebuild \
  -project CamCardReplica.xcodeproj \
  -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,OS=26.4,name=iPhone 17 Pro' \
  -parallel-testing-enabled NO \
  -only-testing:CamCardReplicaTests/BusinessCardDatasetTests/testThirtyCardDatasetOCRBenchmark \
  test
```

当前固定数据集结果：

| 指标 | 结果 |
|---|---:|
| 完成处理 | 30 / 30 |
| OCR Ground Truth 值召回 | 224 / 224（100%） |
| 非空字段解析准确率 | 224 / 224（100%） |
| 全字段准确率 | 270 / 270（100%） |
| R5 同轮平均耗时 | 约 1.408 秒/张（模拟器单次测量） |

详细报告见 [ProjectDocs/BusinessCardDatasetBenchmark.md](ProjectDocs/BusinessCardDatasetBenchmark.md)。100% 仅代表这套固定合成数据，不等同于真实世界泛化准确率。

R5 新增的 16 张合成留出输入在首次 OCR 前冻结，未据成绩调优，与上述开发集分开计分：14 张文字卡均有 OCR、2 张空白无误报；OCR 值召回 105/111，五类标量字段 73/80，电话值及分类 28/28，邮箱精确率/召回率均 13/18。职位遗漏和字符错误如实保留，平均 1.545 秒/张。见 [首次评估与逐卡偏差](ProjectDocs/HoldoutEvaluation.md)。它仍是同作者合成集，不能代替教师集、原版同卡对照或真实拍照泛化证明。

![30 张合成名片测试集](TestData/BusinessCardDataset/contact_sheet.png)

## 项目结构

```text
CamCardReplica/
├── App/                 App 入口、导航和主标签栏
├── DesignSystem/        颜色、间距和复用组件
├── Features/            首页、名片夹、拍摄、核对、详情和分组页面
├── Models/              名片、分组和草稿模型
├── Persistence/         SwiftData 事务与关系维护
├── Services/            OCR、相机、校正、图片存储和联系人导出
└── Fixtures/            只读演示数据
CamCardReplicaTests/     单元测试与数据集基准
CamCardReplicaUITests/   UI 自动化测试
TestData/                合成名片及 Ground Truth
ProjectDocs/             各阶段实现与验证记录
Tools/                   测试集生成脚本
Artifacts/               Release 构建产物与校验信息
```

## 构建产物

当前交付为 [CamCardReplica-1.0-R5-iOS-Simulator.zip](Artifacts/CamCardReplica-1.0-R5-iOS-Simulator.zip)，版本 1.0（2），包含 R0–R5 改动，arm64/x86_64、最低 iOS 26.4；已从压缩包全新安装并正常启动。构建基线及本轮输入 SHA 见 [manifest](Artifacts/R5_BUILD_MANIFEST.json)，校验/安装详情见 [构建信息](Artifacts/BUILD_INFO.md)。复现构建：`bash Tools/build_release.sh`。

仅启动一台模拟器后，在临时目录解压安装：

```bash
(cd Artifacts && shasum -a 256 -c SHA256SUMS)
unzip Artifacts/CamCardReplica-1.0-R5-iOS-Simulator.zip -d /tmp/CardlyRelease
xcrun simctl install booted /tmp/CardlyRelease/CamCardReplica.app
xcrun simctl launch booted shinn.CamCardReplica
```

该产物不能安装到真机。真机安装需要使用开发者账号在 Xcode 中完成签名并重新 Archive。

旧 [1.0（1）包](Artifacts/CamCardReplica-1.0-iOS-Simulator.zip) 仅保留作历史产物，对应 `d3dc38f`，不包含 R0–R5。

## 数据和隐私

- 测试集中的姓名、公司、电话和地址均为虚构信息。
- 测试邮箱统一使用保留域名 `example.com`。
- OCR、图片和名片数据默认只保存在本地。
- App 不会将名片上传到服务器。
- 只有用户主动导出时，确认后的字段才会写入系统通讯录。
- 电话、邮件、网站和地图仅在用户点击后交给系统应用处理。

## 已知限制

- 模拟器不能测试真实相机硬件、自动闪光和实际拍摄质量。
- 当前无实体 iPhone、有效签名身份或教师锁定材料；真机相机/签名安装、教师统一集及原版同机 OCR 仍未验收，Reference Test Suite 不宣称全通过。
- 新字体/布局仍可能产生邮箱字符、姓名和职位解析错误，保存前需要人工核对。
- 旧版本单图的原始性无法追溯，旧自动识别快照也无法恢复；可重新选择原图补充。
- 模拟器无法进行真实通话；邮件交接依赖系统邮件应用和账号配置。
- 账号、会员、企业、社交分享和提醒属于演示入口，不连接线上服务。

## 文档

- [同行评审核实与改进计划](ProjectDocs/PeerReviewImprovementPlan.md)
- [Reference Test Suite 验收矩阵](ProjectDocs/ReferenceAcceptanceMatrix.md)
- [R0 验收基线与回归保护](ProjectDocs/StageR0AcceptanceBaseline.md)
- [R1 多联系方式与兼容升级](ProjectDocs/StageR1MultipleContacts.md)
- [R2 原图留存与手动校正](ProjectDocs/StageR2ImageReview.md)
- [R3 详情图片与系统联系操作](ProjectDocs/StageR3DetailActions.md)
- [R4 游客进入与冷启动](ProjectDocs/StageR4GuestStartup.md)
- [R5 完整回归与交付证据](ProjectDocs/StageR5ValidationAndDelivery.md)
- [冻结留出集首次评估](ProjectDocs/HoldoutEvaluation.md)
- [相机与透视校正](ProjectDocs/Stage5CameraAndCorrection.md)
- [分组功能](ProjectDocs/Stage5Grouping.md)
- [系统联系人导出](ProjectDocs/Stage5SystemContacts.md)
- [OCR 基准报告](ProjectDocs/BusinessCardDatasetBenchmark.md)

## License

本项目用于课程学习和演示。第三方商业产品名称仅用于描述参考目标，不代表关联、授权或背书。
