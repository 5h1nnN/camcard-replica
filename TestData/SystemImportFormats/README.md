# 真实相册格式专项

`multi.heic` 和 `multi.jpg` 由开发回归样本 `../ReviewRegression/images/multi.png` 经 macOS sips/ImageIO 转换；来源、编码命令与字节 SHA-256 见 `manifest.json`。所有内容为虚构测试联系人，使用 example.com 邮箱。

只用于验证 PNG/HEIC/JPEG 经真实 PHPicker、裁剪、Vision、保存后仍保留相应原图格式，不属于独立留出集或新准确率样本。运行时 UTI、原图哈希、路径和 OCR 见 [R5 证据](../../ProjectDocs/StageR5ValidationAndDelivery.md)。

`bash Tools/run_r5_import_checks.sh <专用模拟器UDID> [全新输出目录]` 在唯一启动的 Cardly-R5-Validation 上重跑 HEIC 和 JPEG 系统 UI。脚本使用真实权限与写入、会重置专用 App 的本地测试数据；每次只清理虚构联系人。普通单元测试不会自动执行这组有状态集成步骤。
