# R0 专项回归数据

这些样本用于开发回归与复现评审问题，不是独立留出集，也不是教师统一测试集。它们不会替换既有 30 张数据。

| ID | 用途 |
|---|---|
| multi | 两手机、座机、传真、两邮箱，多行布局 |
| inline | 同一行两个手机号、同一行两个邮箱 |
| missing | 缺失电话、邮箱、网站、地址 |
| boundary | 透视、干扰背景及已知四角位置 |
| search | 带国家码及空格的号码和四个等价查询 |
| blank | 无文字对照 |

`ground_truth.json` 保存原始文字、按类型分组的完整联系方式、缺失字段、查询及图片 SHA-256。`boundary` 的四角单位为像素，原点在图片左上，顺序为左上、右上、右下、左下。所有联系方式和人物均为虚构，邮箱使用 `example.com`。

![专项样本](contact_sheet.png)

生成命令（需要 Pillow、macOS Arial 字体）：

```bash
python3 Tools/generate_review_regression.py
```

脚本不会改动 `baseline.json` 或原 30 张数据。图片生成后必须人工查看联系表并执行校验；字体或 Pillow 变化可能改变文件哈希，更新专项图片时需明确记录原因，不能静默重写原基线。

`baseline.json` 冻结的是原 30 张 v1.0.0 的 Ground Truth、图片校验表及已有报告的最低结果：270/270 字段、224/224 OCR 值召回、30/30 非空 OCR、零流水线错误。它只约束固定回归集，不对新样本强制声称 100%。

`ReviewRegressionTests` 的 `testKnownGap*` 使用严格 `XCTExpectFailure`：断言仍表达应有行为，修复前在 xcresult 显示预期失败；修复后未移除该声明会产生 unexpected success 并使测试失败。不能把这类记录计作已完成的业务验收。UI 中新增字段、手动裁剪、原图查看、游客入口和系统动作也各有对应预期失败。

R1 已将多值、同行多值、电话格式搜索及新增字段的四个测试方法转为普通断言；原 R0 失败证据保持不变。R2 再将输入原图留存、手动裁剪两个方法转为普通断言，并增加坐标、图像方向、存储故障、旧库升级及 UI 流程测试。R3 将详情图片与系统动作转为普通断言，并补充图片切换缩放、真实 Safari/地图交接、缺图编辑和打开失败恢复。仅游客入口仍按 R4 保留预期失败。阶段结果详见 `ProjectDocs/StageR1MultipleContacts.md`、`ProjectDocs/StageR2ImageReview.md` 与 `ProjectDocs/StageR3DetailActions.md`。

多值评价必须逐类型计算归一化值集合的交集：召回率为正确值数/期望值数，精确率为正确值数/实际值数；类型错误不算正确；空期望且空实际才是正确的缺失处理。人工修正后的值不能参与自动提取评分。
