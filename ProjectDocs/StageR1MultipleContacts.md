# R1 多联系方式与兼容升级

执行日期：2026-12-07。开始前已提交 R0：`643b7ad`。

本阶段将电话和邮箱从固定槽位升级为可重复的带类型项目，贯通自动提取、人工编辑、保存、详情、搜索及 Contacts 映射。原图/校正图分离、手动裁剪、系统拨号、游客模式和真实通讯录集成验收继续按 R2–R5 执行。

## 数据与升级策略

`BusinessCardDraft.phones` 和 `.emails` 是完整编辑集合，每项含稳定 UUID、类型和显示值。电话类型包括手机、座机、传真、其他；邮箱类型包括工作、个人、其他。原有 `mobilePhone`、`officePhone`、`faxPhone`、`email` 保留为兼容访问入口，返回该类型的第一个非空值。

SwiftData 保留旧标量属性，增量加入可空的 Codable 项目数组 `phoneItems` 和 `emailItems`。旧数据库先由 SwiftData 执行轻量结构升级，再由 `CardContactMigration.materializeLegacyContacts` 将旧字段填入集合。只有 `nil` 才迁移；用户有意保存的空数组不会被重新填回旧值。迁移不调用业务编辑方法，不改更新时间，不重新生成名片 ID、分组、图片或系统联系人绑定；重复执行不会重复插入。

后续保存同时写完整集合及兼容标量。用户删除首项时，下一项成为主要值；删除全部时同时清空兼容值。人工编辑的集合保留顺序及项目 ID，取消核对不写 SwiftData。

升级测试用冻结在 R0 形状的旧 `BusinessCard`、`CardGroup` 创建真实文件数据库，然后关闭旧容器、以新模型打开同一文件。检查 ID、字段、原始 OCR、收藏、备注、分组、时间、联系人绑定和图片；再增加多个值、关闭重开，检查数量、顺序和项目 ID。该测试不通过清库或重建空数据库模拟升级。

## 提取与编辑

- 电话提取逐行扫描全部号码，支持斜线、分号和不同标签分隔的同行多值；按局部标签分类，避免第二手机被塞进空座机槽。
- 电话按类型及归一化数字去重，邮箱按类型及去空白、忽略大小写的值去重；保留首次出现的显示格式。相同值的不同类型不会被合并。
- 支持中英标签及 M/T/F 简写；保留 `Offce`、`Offlce` 等常见 Office OCR 标签变体的座机分类。
- 无法从标签或格式确认的额外号码保留为“其他电话”；不会生成图上不存在的联系方式。未标记的首个号码沿用既有主要电话启发式。
- 核对页加号增加真实项目；类型菜单可修改类型，行菜单提供上移、下移和删除。焦点以项目 UUID 标识，移动或改类型不改变绑定对象。缺失类型初次进入核对时提供空输入行，空行不会导出。

电话/邮箱的多值测试评价完整集合，逐类型计算精确率和召回率；旧 30 张继续使用冻结的字段及 OCR 回归门禁。

## 搜索与导出

普通姓名、公司、职位和邮箱片段匹配保留。电话额外支持数字归一化，忽略空格、括号、连字符，并允许国内手机号码匹配带 `+86` 的存储值。查询包含普通文字时不走数字匹配，不因数字串为空而命中全部记录；不推断任意国家的区号。

详情遍历全部非空电话及邮箱，不再只显示首项。系统联系操作入口仍属于 R3；本阶段只扩展数据呈现及 Contacts 字段映射。

Contacts 导出遍历全部非空项目，映射 Mobile/Work/WorkFax/Other 和 Work/Home/Other 标签。原有 identifier 更新路径不变。测试在同一内存联系人对象上执行更新，验证 identifier 不变、增删值生效且标签完整；它不是对系统通讯录权限及实际写入的替代。该真实集成验收仍在 R5。

## 回归与验证

完整回归执行 67 项：63 项普通通过、4 项后续阶段的严格预期失败、0 项意外失败、0 项跳过；构建无编译 warning，结构化结果中 runtime warnings 为空。四个预期失败分别覆盖原图留存、手动裁剪、游客入口及详情图片/系统动作，未提前关闭 R2–R4。

原 30 张回归集保持 30/30 非空 OCR、270/270 字段、224/224 OCR 值召回、46/46 缺失字段正确、零流水线错误；本轮耗时 41.918 秒，12 张选用校正来源。输入及 Ground Truth 哈希未改变，未降低准确率门禁。新分类可能影响双路径择优的来源数量，不能将耗时变化单独解释为算法加速。

| 专项真实 Vision 输入 | R0 手机召回 | R1 手机召回 | R0 邮箱召回 | R1 邮箱召回 |
|---|---:|---:|---:|---:|
| multi：两手机两邮箱 | 1/2 | 2/2 | 1/2 | 2/2 |
| inline：同行多个值 | 0/2 | 2/2 | 1/2 | 2/2 |

两张多值输入的逐类型精确率和召回率均为 100%；缺失/空白输入未生成联系方式。其余专项卡也保留全部期望值。结果对应这些开发回归样本，不代表所有真实名片的准确率。

已导出[测试摘要](R1Evidence/test-summary.json)、[用例结果](R1Evidence/test-results.json)、[30 张逐卡结果](R1Evidence/business-card-dataset-benchmark.json)、[专项多值结果](R1Evidence/review-regression-characterization.json)及[执行源码快照](R1Evidence/execution.json)。完整临时结果包为 `/tmp/CardlyR1-Final.xcresult`，不提交到 Git。

截图检查发现系统 Picker 将“工作邮箱”换为两行，随后仅修改 `ContactRowsEditor` 的类型标签为单行 Menu，并复测新增/重启搜索及改类型/移动/删除/取消两个受影响的 UI 流程。补充验证 **2/2 通过**，无预期失败、意外失败、跳过或编译 warning；最终截图中标签均为单行，字段及菜单无重叠，可滚动查看全部数据。

补充证据：[UI 摘要](R1Evidence/ui-test-summary.json)、[UI 用例](R1Evidence/ui-test-results.json)、[最终源码哈希](R1Evidence/ui-execution.json)、[核对页截图](R1Evidence/multiple-contact-review.png)、[详情截图](R1Evidence/multiple-contact-detail.png)。完整回归与补充 UI 的源码快照分别保留；两轮之间只有类型菜单布局文件变化，未再次改动模型、迁移、解析或导出代码。最终临时 UI 结果包为 `/tmp/CardlyR1-UI-Final.xcresult`。

| 检查 | 证据入口 |
|---|---|
| 同类/同行多值、重复值与类型 | `ReviewRegressionTests` 多值测试、`MultiContactTests` 混合标签、短标签及邮箱不同类型去重 |
| 新增、改类型、移动、删除、取消 | 两个真实表单 UI 测试；取消后的数据库值保持原状 |
| 保存、重启、二级电话搜索 | `testReviewCanAddAndPersistSecondPhoneAndEmail` 实际终止并重启 App |
| 旧库轻量升级与重复迁移 | `testRealLegacyFileStoreUpgradesAndMigrationIsIdempotent`，旧/新容器在同一磁盘文件上先后运行 |
| 重启后的项目身份与图片 | 升级测试检查 UUID、顺序、PNG 可解码及图片字节 |
| Contacts 完整映射与更新 | 同一内存联系人上的增删更新、identifier 及每项标签断言；真实系统写入随后在 R5 完成 |

测试持续固定使用一台 iPhone 17 Pro（iOS 26.4，UDID `5B47D4ED-71E2-4E3B-9933-1537BD6441AE`），Xcode 27.2 / Simulator SDK 27.2，Deployment Target 26.4，并行测试关闭。

```bash
xcodebuild -project CamCardReplica.xcodeproj -scheme CamCardReplica \
  -destination 'platform=iOS Simulator,id=5B47D4ED-71E2-4E3B-9933-1537BD6441AE' \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  -derivedDataPath /tmp/CardlyR1DerivedData \
  -resultBundlePath /tmp/CardlyR1-Final.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```

## 实施中由门禁发现的问题

首次单元运行发现 `Office` 被 OCR 读成 `Offce` 的两张旧卡退化为其他电话，固定集从 270/270 降为 268/270。门禁正确报错，随后补充标签识别，没有修改 Ground Truth 或降低冻结门槛。

新测试还暴露了临时 SwiftData 容器提前释放的测试代码问题，已通过显式保留容器修正。上述中间结果不作为最终验收结论。
