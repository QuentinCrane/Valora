# Valora 文档索引

这个目录收纳项目说明、技术指南、产品规格和历史迭代记录。README 保持简洁，细节文档按用途分组放在这里。

## 常用文档

- [用户使用教程](guides/USER_GUIDE.md)
- [技术与构建指南](guides/TECHNICAL_GUIDE.md)
- [Flutter 构建流程与问题记录](guides/BUILD_PROCESS.md)
- [开源发布检查清单](guides/OPEN_SOURCE_RELEASE.md)
- [Flutter 动效实现与验证](engineering/FLUTTER_MOTION_VALIDATION.md)
- [第三方开源声明](../THIRD_PARTY_NOTICES.md)
- [v0.80 GitHub Release 文案](v80_github_release_notes.md)
- [B25 无障碍与窗口自适应验证](product/VALORA_B25无障碍与窗口自适应验证.md)
- [B26 CI、签名与供应链加固验证](product/VALORA_B26%20CI签名与供应链加固验证.md)
- [B27 文档与版本事实收口](product/VALORA_B27文档与版本事实收口.md)
- [B28 本机数据引用救援验证](product/VALORA_B28本机数据引用救援验证.md)
- [发布历史](../CHANGELOG.md)

## 目录说明

- `guides/`：面向使用、开发和构建的常用指南。
- `product/`：产品规格、迁移说明、参考实现和设计背景资料。
- `engineering/`：工程方案、动效验证与实验记录。
- `assets/`：文档中使用的图片资源。
- `assets/screenshots/`：README 和发布页可引用的脱敏截图目录。

当前源码版本由 [pubspec.yaml](../pubspec.yaml) 声明。版本变化见 [CHANGELOG.md](../CHANGELOG.md)，B 系列报告记录各阶段的验收结果。

贴纸编辑和主体分割的使用方法见[使用教程](guides/USER_GUIDE.md#贴纸与主体分割)，早期贴纸笔记可在 Git 历史中查阅。

## 开源维护建议

如果后续文档继续增加，建议优先放入已有分组。只有当某类文档超过当前分组语义时，再新增目录，避免 `docs/` 根目录再次变成文件堆。
