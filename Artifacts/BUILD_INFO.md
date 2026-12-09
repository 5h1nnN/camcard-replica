# CamCardReplica R5 构建信息

当前交付包含 R0–R5 本地改动；旧包仅作历史保留。

| 项目 | 值 |
|---|---|
| 产物 | `CamCardReplica-1.0-R5-iOS-Simulator.zip` |
| App 版本 | 1.0 (2) |
| Bundle Identifier | `shinn.CamCardReplica` |
| Configuration | Release |
| Xcode / SDK | 27.2（27B52）/ iPhone Simulator 27.2 |
| 最低系统 | iOS 26.4 |
| 架构 | arm64、x86_64 |
| 构建源码 | 父提交 `643c0bc` 加本轮 R5；全部生产源码/资源和工程文件的实际输入 SHA 见 [manifest](R5_BUILD_MANIFEST.json) |
| 构建日期 | 2026-12-09（准确 UTC 时间见 manifest） |
| 压缩包大小 | 6,162,935 bytes |
| SHA-256 | `2d6b4f79b41b6716a37f8f2354bff232cf7999ca51342cf32236b75ab73cc47d` |
| 验证 | zip CRC/输入哈希、全新卸载安装、无测试参数启动到零记录游客名片夹 |
| 测试环境 | 唯一的 Cardly-R5-Validation / iPhone 17 Pro / iOS 26.4（23E244） |

构建：在仓库根目录运行 `bash Tools/build_release.sh [DerivedData路径]`。它以 Release、双架构、版本号 2、`CODE_SIGNING_ALLOWED=NO` 生成 zip、manifest 和两包 SHA 清单。清单记录的是实际字节，不承诺不同 Xcode/时间重建得到相同 zip 哈希。

验证详情见 [R5](../ProjectDocs/StageR5ValidationAndDelivery.md)及 [安装记录](../ProjectDocs/R5Evidence/release-install.json)。仅测试 target 包含新留出数据，不打入生产 App。无签名真机分支另行编译通过，但本机无设备与有效签名身份，尚未生成/验证可安装的真机包。

## 校验

```bash
cd Artifacts
shasum -a 256 -c SHA256SUMS
unzip -t CamCardReplica-1.0-R5-iOS-Simulator.zip
```

## 安装

```bash
unzip CamCardReplica-1.0-R5-iOS-Simulator.zip -d /tmp/CardlyRelease
xcrun simctl install booted /tmp/CardlyRelease/CamCardReplica.app
xcrun simctl launch booted shinn.CamCardReplica
```

安装前只启动目标模拟器；也可将 `booted` 替换为它的明确 UDID。产物最低系统 iOS 26.4，仅适用于模拟器，不能安装到真机。真机版本需要开发者证书和描述文件签名。

## 历史产物

`CamCardReplica-1.0-iOS-Simulator.zip`：1.0（1）、源码 `d3dc38f`、构建时间 2026-11-03 11:18（Asia/Shanghai）、SDK 26.4、5,430,181 bytes、SHA-256 `abc38ad97c173e463b9cc8aa0b9c01a004163182935cb0f302c49d8d57992a7c`。不包含 R0–R5；文件未替换，新旧包均纳入 SHA256SUMS。
