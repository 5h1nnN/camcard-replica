# Peer review：iOSCamCardRepl 组

审核者：吴语真。日期：2026-11-24。提交包：`iOSCamCardRepl 2.zip`（包内未标成员姓名）。对照应用：本机 CamCard_zh_lite **8.66.0**，简体中文。复现版：CamCardRepl 1.0，iPhone 17 Pro / iOS 26.4 模拟器，主界面英文。界面检查为空库；识别检查使用测试集 `card_001.png`。

## 五项差异排序

| 排名 | 差异 | 影响 |
|---:|---|---|
| 1 | 单卡识别漏掉公司、职位和网址 | 关键业务信息需要人工补录 |
| 2 | 底部只有两个入口 | 原版首页、企业、账号等模块不可达 |
| 3 | 缺少四格人脉快捷入口 | 人脉地图、分析及新的人脉入口缺失 |
| 4 | 名片夹没有原版加号菜单 | 扫一扫、添加名片及通讯录任务无法按原版路径启动 |
| 5 | 主界面未提供简体中文文案 | 中文任务名称与控件文案无法直接对应 |

### 1. `card_001` 识别漏字段

- **步骤与条件：** 将测试集 [原图](evidence/iOSCamCardRepl/card_001.png) 加入测试 bundle，在 iPhone 17 Pro / iOS 26.4 调用提交版 `VisionOCRRecognizer` 和 `TagFieldExtractor`，逐字段对照 [Ground Truth](evidence/iOSCamCardRepl/card_001-ground-truth.json)。无需相册权限，执行 1 次。
- **结果：** 8 个非空字段中 4 个原文精确匹配；公司、职位、网址为空，地址输出“示例市创新路 11号”，与标注的“示例市创新路 11 号”有空格差异。姓名、手机、传真、邮箱一致。
- **证据与影响：** [测试代码](evidence/iOSCamCardRepl/team3-card001-test.swift)、[逐字段结果](evidence/iOSCamCardRepl/card-001-test-results.md)、[TagFieldExtractor.swift](evidence/iOSCamCardRepl/code/TagFieldExtractor.swift)。公司和职位在原图上没有显式字段前缀，提取器只处理已知前缀并把第一个无前缀行当姓名；这与两项为空的实测结果相符。网址为空的原因未单独定位到 OCR 或提取。单卡结果不代表全数据集准确率，原版未完成同卡 OCR。

### 2. 底部导航只有两个入口

- **步骤与条件：** 空库冷启动提交版；原版两次进入名片夹。无需权限。
- **结果：** [原版](evidence/iOSCamCardRepl/original-live-cardholder.png)底部有首页、名片夹、拍摄、企业、登录注册五入口；[提交版](evidence/iOSCamCardRepl/team3-home.png)仅有 CardHolder 和相机。
- **证据与影响：** [HomeView.swift](evidence/iOSCamCardRepl/code/HomeView.swift)的 `bottomBar`；原版 2/2、提交版启动及源码核对各 1 次。无法按原版底部路径切换模块。

### 3. 缺少四格人脉快捷入口

- **步骤与条件：** 空库查看搜索框下方的快捷区，无权限要求。
- **结果：** 原版两次有“新的人脉、分组管理、人脉地图、人脉分析”四格；提交版只有名片数量区和 `Groups` 按钮，没有其余三项及四格布局。
- **证据与影响：** [原版复查画面](evidence/iOSCamCardRepl/original-live-cardholder-repeat.png)、[提交版首页](evidence/iOSCamCardRepl/team3-home.png)、[HomeView.swift](evidence/iOSCamCardRepl/code/HomeView.swift)。原版 2/2、提交版 1 次；人脉地图和分析没有同位置入口。

### 4. 缺少名片夹加号菜单

- **步骤与条件：** 原版两次点名片夹右上加号；提交版空库检查同位置与首页操作。无需通讯录权限。
- **结果：** [原版菜单](evidence/iOSCamCardRepl/original-live-add-menu.png)有“扫一扫、添加名片、备份手机通讯录、导入联系人”四项；提交版名片夹右上为 `Groups`，底部相机为唯一主采集入口，没有同类新增菜单。
- **证据与影响：** [提交版首页](evidence/iOSCamCardRepl/team3-home.png)、[HomeView.swift](evidence/iOSCamCardRepl/code/HomeView.swift)。原版 2/2、提交版启动与源码核对各 1 次；用户无法按原版路径发起备份或联系人导入，未测试真实通讯录读写。

### 5. 主界面未提供简体中文文案

- **步骤与条件：** 原版应用为简体中文；提交版在 iPhone 17 Pro / iOS 26.4 冷启动，查看搜索、名片、分组和底部栏。无权限要求。
- **结果：** 原版两次显示“名片夹、分组管理”等中文；提交版显示 `Business cards`、`Groups`、`CardHolder` 和英文搜索提示。
- **证据与影响：** [两端画面](evidence/iOSCamCardRepl/original-live-cardholder.png)、[提交版首页](evidence/iOSCamCardRepl/team3-home.png)、[HomeView.swift](evidence/iOSCamCardRepl/code/HomeView.swift)的文案常量。原版 2/2、提交版 1 次；中文操作说明无法直接对应控件名称。

**测试边界：** 原版在 macOS 的 iOS 应用窗口运行，提交版在 iPhone 模拟器运行；界面结论仅比较入口与结构。原版相册选择器在本机未打开，未取得原版 `card_001` 识别结果。
