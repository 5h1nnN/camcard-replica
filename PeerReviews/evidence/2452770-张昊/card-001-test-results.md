# 2452770 张昊组：`card_001` 测试结果

2026-11-24；iPhone 18 Pro / iOS 27.2。将[测试集原图](card_001.png)作为测试 bundle 资源，调用提交版 `SystemCardTextRecognizer` 和 `RuleBasedBusinessCardFieldParser`。字段按 [Ground Truth](card_001-ground-truth.json) 原文精确比较；空格差异计为不一致。只运行 1 次，未改动生产代码。

| 字段 | Ground Truth | 实际输出 |
|---|---|---|
| 姓名 | 林晓 | 林晓 ✓ |
| 公司 | 星河示例科技 | 空 × |
| 职位 | 产品经理 | 产品经理 ✓ |
| 手机 | +86 138 0000 0001 | 一致 ✓ |
| 传真 | 021-5556-1001 | 一致 ✓ |
| 邮箱 | user01@example.com | 空 × |
| 网址 | www.example.com/card-01 | 一致 ✓ |
| 地址 | 示例市创新路 11 号 | 示例市创新路11号 × |

**原文精确匹配：5/8。** [测试代码](team1-card001-test.swift)；[Xcode 原始结果](team1-card001-xcresult.json)。测试失败表示 3 个字段与标注不一致，应用未崩溃。单卡结果不代表整个数据集准确率；原版未完成同卡 OCR。
