# Valora 全仓功能完善、性能优化与技术改进实施规划

> 文档状态：仅规划，尚未进入实现
> 审计日期：2026-08-12
> 审计基线：<code>main</code> / <code>c4f10f3</code>
> 仓库状态：工作区干净，144 个受版本控制文件，无待提交改动
> 当前应用版本：<code>0.80.1+81</code>
> 适用目录：<code>E:\Github Program\Valora\valora_app</code>

## 1. 本轮目标与停止边界

本规划面向三个连续目标：

1. 全面扫描仓库中的 Flutter、Android 原生、资源、构建、测试、CI 与文档文件，识别明确未完成项、行为缺口、数据风险和文档漂移
2. 按“一个小块只解决一类问题”的方式逐步完善功能；每块都执行格式化、聚焦测试、静态分析、差异检查、Debug APK 构建，成功后才独立提交
3. 在功能与数据安全基线稳定后，通过可复现的性能数据开展优化，并把官方资料调研转化为具体的改造选择

本文件本身就是本轮唯一交付物。当前阶段不修改业务代码、不运行构建、不生成业务提交；待规划确认后再从第 0 阶段开始实施。

## 2. 执行原则

### 2.1 优先级

实施顺序不是按页面排列，而是按风险排列：

1. **P0 数据与发布安全**：明文凭据、错误恢复、并发保存、备份导入、云端覆盖、发布签名
2. **P1 功能正确性**：统一校验、时间精度、资产生命周期、提醒、分析口径、操作确认
3. **P2 性能**：重建范围、列表懒加载、持久化频率、原生主线程任务、图像处理、Widget 刷新
4. **P3 可维护性与体验**：测试体系、国际化、无障碍、自适应、模块边界、CI、文档

不能用视觉优化或新功能掩盖 P0/P1 问题。任何会改变财务含义、云同步语义或备份兼容性的工作，都必须先固化测试和迁移规则。

### 2.2 小块提交纪律

每一个编号为 Bxx 的实施块都必须满足：

- 只包含该块需要的文件，不顺手整理无关代码
- 开始前记录当前 HEAD 和 <code>git status --short</code>
- 先补失败测试或可复现脚本，再实现
- 格式化只覆盖本块修改的 Dart 文件，避免 5,000 行本地化文件出现无关重排
- 运行聚焦测试、全量静态分析、<code>git diff --check</code>
- 至少构建一次 Debug APK；涉及发布配置时再增加 Release/AAB 验证
- 检查构建产物时间戳与哈希，不能只依据终端中的 “Built” 文本
- 人工复核暂存区，构建和测试全部成功后才提交
- 一个提交只对应一个可独立回退的验收目标
- 失败时不提交，不用 <code>--no-verify</code>，不把基线问题伪装成本块成功

## 3. 仓库扫描范围与覆盖结果

### 3.1 覆盖口径

“全面扫描”采用三层方法：

- 对全部 144 个受版本控制文件做路径、类型、大小、状态和引用盘点
- 对全部源代码、配置、脚本、清单、CI 和产品文档做语义审阅
- 对 PNG、图标、截图和二进制资源做尺寸、体积、引用关系和代表性视觉检查；不声称对编译产物或二进制依赖进行了源码级审计

当前工作区没有未跟踪文件，因此不存在被遗漏的本地新增文件。

### 3.2 文件类型概览

| 类别 | 数量/规模 | 本次检查内容 | 结论 |
|---|---:|---|---|
| Dart | 16 个 | 启动、状态、模型、资产、心愿、分析、设置、原生桥接、公共组件、本地化 | 已全部审阅；功能高度集中在超大 <code>part</code> 文件 |
| Java | 13 个 | MainActivity、数据库、Widget、广播、通知 | 已全部审阅；MainActivity 承担过多职责 |
| Android XML | 42 个 | Manifest、Widget 布局/配置、主题、字符串、FileProvider 路径 | 已检查引用和多语言/布局 ID 一致性 |
| Markdown | 27 个 | README、技术指南、数据库方案、功能规范、开源发布、贴纸说明 | 多份文档已明显落后于代码 |
| PNG | 19 个 | 应用图标、截图、文档素材 | 运行时图标解码尺寸偏大；截图大多仅用于文档 |
| 测试 | 1 个文件、3 个测试 | 解析、趋势顺序、悬空关系清理 | 覆盖远低于当前功能风险 |
| CI | 1 个发布工作流 | Release APK | 缺少格式、分析、测试、Debug 构建和供应链加固 |

### 3.3 主要代码热点

| 文件 | 约行数 | 主要责任 | 审计判断 |
|---|---:|---|---|
| <code>lib/src_parts/l10n.dart</code> | 5,058 | 中英文本、字面量映射、简繁转换 | 规模过大，缺少 ARB/gen_l10n 约束 |
| <code>lib/src_parts/features_settings.dart</code> | 3,563 | 设置、备份、云同步、分类标签、贴纸 | 功能耦合，异步错误和确认语义不一致 |
| <code>lib/src_parts/native_services.dart</code> | 3,338 | MethodChannel、导入导出、贴纸图像处理 | 错误被吞、UI isolate 重计算、生命周期复杂 |
| <code>lib/src_parts/common_widgets.dart</code> | 2,978 | 大量通用 UI 与动画 | 重建和触觉反馈边界不清 |
| <code>android/.../MainActivity.java</code> | 1,987 | SQLite、媒体、ML Kit、ZIP、分享、通知 | 单文件过载，多个 I/O 操作在主线程 |
| <code>lib/src_parts/features_asset_home.dart</code> | 1,884 | 首页、搜索、筛选、列表/网格/贴纸 | 子项大多一次性构建，搜索写入全局状态 |
| <code>lib/src_parts/features_wishes.dart</code> | 1,819 | 心愿列表与编辑 | 与资产表单规则重复且已漂移 |
| <code>lib/src_parts/store.dart</code> | 1,621 | 全局状态、持久化、分析、WebDAV | 数据、网络、领域计算和通知高度耦合 |

## 4. 当前架构与关键数据流

~~~mermaid
flowchart TD
    UI["Flutter 页面与弹层"] --> Scope["AppScope / AnimatedBuilder"]
    Scope --> Store["AppStore：状态、领域计算、搜索、设置"]
    Store --> Json["完整 JSON 快照"]
    Json --> Channel["MethodChannel"]
    Channel --> SQLite["Android SQLite：单行 JSON"]
    Store --> WebDAV["dart:io WebDAV：Basic Auth"]
    Store --> Widgets["8 个 Android AppWidget"]
    UI --> Native["NativeBridge"]
    Native --> Media["相册、相机、分享、文件选择"]
    Native --> Archive["ZIP/JSON/CSV/Markdown 导入导出"]
    Native --> MLKit["OCR、条码、主体分割"]
    Native --> Reminder["AlarmManager / Receiver"]
~~~

当前结构能支撑本地优先产品，但有四个根本问题：

1. 任意状态变化可能沿 <code>AppStore → AnimatedBuilder → MaterialApp</code> 扩散为大范围重建
2. 每次保存都会序列化整个应用、写入、重新读取比对，并刷新全部 Widget
3. Android 原生能力过度集中在 MainActivity，错误和线程边界难以测试
4. 数据模型同时承担运行状态、导出格式和云端格式，导致凭据泄露与迁移风险

## 5. 已完成能力与“尚未完善”的定义

### 5.1 已经存在且应保留的能力

- 本地资产、分类、标签、附件、心愿和生命周期管理
- SQLite 持久化与 JSON 快照
- 资产统计、类别/标签分布、日耗成本等分析
- WebDAV 手动上传、下载和自动上传入口
- JSON、CSV、Markdown、ZIP 备份导入导出
- 图片选择、拍照、OCR、条码和贴纸处理
- 8 种 Android 桌面 Widget
- 英文与繁体中文界面、深色模式、Liquid Glass 视觉选项

这些能力不能因为重构而被重新实现一遍；后续工作必须先用回归测试锁定现状，再做增量替换。

### 5.2 明确未完成或名实不符的能力

| 项目 | 证据 | 当前影响 | 优先级 |
|---|---|---|---|
| 开机后重建提醒 | <code>BootReceiver.java</code> 为空实现 | 重启后不能可靠恢复提醒 | P1 |
| 实际到期提醒 | 只有单个测试提醒，固定 PendingIntent requestCode | 多个提醒会互相覆盖，未形成产品闭环 | P1 |
| 可选本地贴纸模型 | <code>generateOptionalLocalModelCandidates()</code> 返回空列表 | 文档中的“本地模型”仍是未来能力 | P3/产品决策 |
| 云同步 | 实际是整包远程覆盖，没有冲突检测或合并 | 可能静默覆盖较新数据 | P0 |
| “安全导出” | 导出映射包含 WebDAV 明文密码 | 文案与安全事实冲突 | P0 |
| ZIP 恢复 | 未限制条目数量、解压总量和压缩比；先写媒体再验证 JSON | 可导致磁盘耗尽或失败残留 | P0 |
| 生命周期时间线 | 部分时间只保留日期；估值变动无事件账本 | 同日排序和历史趋势不准确 | P1 |
| 简体中文 | 简体表存在，但支持 Locale 仅繁中/英文，系统中文统一映射繁中 | zh-CN 用户得到非预期语言 | P2 |
| 测试体系 | 仅 3 个 Store 回归测试 | 无法安全支撑导入、云端和表单重构 | P0 基础设施 |
| 文档 | 数据库方案、技术指南、发布说明描述旧架构/版本 | 开发和发布决策可能基于错误信息 | P3 |

“尚未完善”也包括已经有入口、但错误处理、原子性、无障碍、兼容性或可验证性不足的功能；不把“代码能运行”当成“功能完成”。

## 6. 审计发现：P0 数据、安全与发布风险

### 6.1 WebDAV 凭据进入持久化、导出和系统备份

<code>CloudSyncSettings.toMap()</code> 把 password 写入普通 Map，<code>AppStore.exportMap()</code> 又直接包含 settings。因此 JSON、ZIP、云端备份、剪贴板文本和 SQLite 都可能携带明文密码。Manifest 同时启用 <code>android:allowBackup="true"</code>，且没有数据提取规则。

目标状态：

- 领域设置只保留“已配置凭据”的引用，不保留可导出的明文
- 使用 Android Keystore 保护本地加密密钥；密码以密文存放在明确排除导出/备份的位置
- 所有导出默认移除 password/token/secret；调试日志也必须脱敏
- 从旧数据中一次性迁移明文，写入安全存储成功后再清除旧字段
- 换机恢复后要求重新输入 WebDAV 密码，不把凭据随资产数据迁移

### 6.2 启动加载失败被当作空数据库

<code>AppStore.load()</code> 捕获所有异常后初始化为空状态。数据库损坏、MethodChannel 错误或 JSON 不兼容会表现为“没有数据”；用户下一次编辑可能把可恢复数据覆盖掉。

目标状态：

- 明确区分“首次启动无数据”“可迁移旧数据”“数据损坏”“底层不可用”
- 加载失败时进入只读恢复页，不允许自动保存空快照
- 保留最近一份经过校验的本地恢复点
- 错误包含可复制的诊断码，但不包含敏感数据

### 6.3 保存链缺少串行化和事务语义

当前任意 CRUD 都可能触发完整 JSON 序列化、写入、回读、比较和全 Widget 刷新；多个未等待 Future 可能交错完成。

目标状态：

- 所有持久化请求经过单一 SaveCoordinator 串行执行
- 同一 UI 连续变化可合并，但资产创建/删除/恢复等领域命令不能被丢弃
- 保存采用“生成快照 → 校验 → 原子落盘 → 更新已持久化版本”的状态机
- UI 明确展示 saving/saved/error，失败可重试
- 搜索、动画、滑杆拖动等纯展示状态不得触发数据库写入

### 6.4 ZIP/JSON 恢复不是先验证后提交

当前原生 ZIP 流程可能在 JSON 验证前写入媒体，失败后留下孤儿文件；没有条目数、单条大小、总解压大小和压缩比上限；路径改写使用字符串替换而不是解析后的结构化更新。

目标状态：

- 导入到独立 staging 目录
- 对每个条目做规范化路径检查，并设置条目数、单文件、总大小和压缩比限制
- 先解析 schema、版本、主键、引用、媒体清单和哈希
- 创建导入前快照并要求二次确认
- 数据库与媒体一次提交；失败完整清理 staging，不触碰当前数据
- 路径映射基于解析后的 JSON 节点，不使用正则修改整段 JSON
- 对 CSV 处理公式注入前缀，对 Markdown 表格转义竖线和换行

### 6.5 云端覆盖缺少版本与冲突保护

WebDAV 上传/下载整份 JSON，没有 ETag/If-Match、设备修订号、远端 schema 校验或冲突页。自动上传未等待，也没有去重与网络约束。

短期定位应诚实定义为“远程备份”，不是“双向同步”：

- 上传时记录 ETag 和内容哈希
- 覆盖已存在远端文件时带 If-Match；不匹配则停止并提示冲突
- 下载前展示本地/远端更新时间、资产数量和摘要，先做本地快照
- 只接受 HTTPS；Basic Auth 只在 TLS 通道中使用
- 自动上传使用唯一后台任务、网络约束、退避和最近版本去重
- 真正的字段级合并只有在引入事件/修订模型后再评估

### 6.6 Release 签名有危险回退

<code>android/app/build.gradle</code> 在缺少 release keystore 时回退到 debug signing。它使“Release 构建成功”不等于“可发布构建”。

目标状态：

- 本地明确区分 <code>releaseUnsigned</code> 与正式 release，或缺少密钥时直接失败
- CI 发布只从受保护的 secret 注入签名材料
- 输出 APK/AAB 的证书指纹、SHA-256、版本号、生成时间
- 构建工作流最小权限，第三方 Action 固定到完整 commit SHA

## 7. 审计发现：P1 功能正确性

### 7.1 表单规则分散并发生漂移

资产创建、资产编辑、心愿编辑和快速创建各自实现验证。现状允许负价格、未来购买日期、早于购买日的到期日、未来售出/退役日期等不一致输入；保存没有统一防重复点击状态。

统一领域规则应至少覆盖：

- 金额必须是有限数值；购入价格和附加成本默认不得为负
- 购买日不得晚于“今天”，除非产品明确支持预购
- 到期日不得早于购买日
- 售出/退役日期不得早于购买日，也不得晚于今天
- 售出状态必须有售出日期；售出价格是否允许空值需形成统一规则
- 回收记录日期必须处于资产有效生命周期内
- 同一表单提交期间禁用重复保存
- 分类/标签的辅助创建与主实体保存构成一个事务，不能先留下半成品

规则应放在纯 Dart domain validator 中，所有 UI 只负责显示同一组错误。

### 7.2 时间字段被截断到日期

部分 <code>createdAt</code>、<code>updatedAt</code> 和云端操作时间经过 date-only 解析，同日多个事件重载后失去顺序。

修复原则：

- 业务日期继续用 <code>yyyy-MM-dd</code>
- 审计时间、创建时间、更新时间使用带时区的 ISO-8601
- 老数据缺少时区时按本地时区解释并保留迁移标记
- 不用一次性批量“猜测”同日顺序；无法恢复的精度明确标记为 inferred

### 7.3 分析指标存在口径歧义

当前日耗趋势、售出/退役、回收金额和负净成本的关系没有完整测试。类别/标签分布以本地化名称作为键，重名会合并。健康分数和详情页固定进度值缺乏数据依据。

建议口径：

- 净成本允许为负，代表回收/售出收益超过成本；仅进度条视觉宽度可以截断
- 资产在售出/退役日之后不再继续累积使用天数
- 聚合按稳定 ID 分组，显示时再本地化名称
- 不能由真实数据计算的进度值删除或标记为示例，不展示伪精确数字
- “资产价值趋势”若没有估值事件，不得声称是历史真实估值；先改为基于事件的账面变化
- 每个指标都补公式说明、边界测试和详情钻取

### 7.4 危险操作确认不一致

心愿删除、分类/标签删除、快照点击恢复、文本 JSON 覆盖恢复等路径缺少一致确认；某些恢复路径也没有预恢复快照。

统一交互：

- 删除单个普通对象提供撤销；影响关联对象时展示影响数量并二次确认
- 所有覆盖式恢复都展示来源、版本、条目统计和不可合并提示
- 恢复前自动创建本地快照
- “点击快照”只进入预览，不立即执行恢复

### 7.5 原生错误被统一转换为 null

<code>NativeBridge._call()</code> 捕获所有异常并返回 null，多个调用方仍显示成功。需要定义 sealed result/error code，把取消、权限拒绝、格式错误、空间不足、模型下载中和未知错误区分开。

### 7.6 提醒功能没有形成闭环

当前只有测试提醒，固定 requestCode 会相互覆盖，BootReceiver 没有恢复逻辑。

完整闭环包括：

- 用户可为资产到期/保修/自定义日期开启提醒
- 数据库存储 reminderId、时间、类型、启用状态和最近调度结果
- 每个提醒有稳定且唯一的 PendingIntent identity
- 启动、数据恢复、时区变化和设备重启后重新计算
- 日期级提醒使用 inexact alarm；只有用户明确需要精确到分钟时才评估 exact alarm 权限
- 通知渠道、权限拒绝和系统电池限制有可理解的状态提示

## 8. 审计发现：P2 性能与资源

### 8.1 大范围 Widget 重建

根节点使用监听整个 AppStore 的 AnimatedBuilder；搜索词、动画或普通设置变化都可能重建 MaterialApp。Shell 的多个动画监听器又对整个 Shell 调用 setState。

计划：

- 把 Theme/Locale 与业务数据拆成不同 Listenable
- 页面只订阅需要的 selector/slice
- 将 AnimatedBuilder 的静态子树放入 child
- 搜索词保留在页面本地状态，提交筛选时才进入共享状态
- 每次改造使用 DevTools 的 Track Widget Builds 验证，而不是只凭代码推断

### 8.2 列表/网格/分析卡片一次性构建

资产页、心愿页和分析页大量使用 ListView 子项展开、Wrap 和 List.generate，数据增长后首次布局与内存线性上升。

计划：

- 列表改为 <code>ListView.builder</code> 或 sliver
- 网格使用 <code>SliverGrid</code>，贴纸模式使用可回收的 sliver
- 分区分析页使用 <code>CustomScrollView</code> + sliver
- 为图片提供解码尺寸和占位，避免 1,254 × 1,254 图标按原尺寸解码后再缩小

### 8.3 持久化与 Widget 更新放大

设置滑杆的每次 onChanged 都可能保存完整数据库；每次保存又刷新全部 8 个桌面 Widget。

计划：

- 滑杆拖动只更新预览，onChangeEnd 才持久化
- 将 UI 状态与持久化设置分开
- SaveCoordinator 合并相邻设置写入
- 只有影响某 Widget 数据时才更新对应 provider
- 小变化使用 partial update；耗时更新交给 WorkManager

### 8.4 图像与 ZIP 工作可能阻塞主线程

Dart 侧存在逐像素循环，Android 侧数据库、归档、文件复制和部分图像候选生成位于主线程路径。Dart isolate 不能直接使用 <code>dart:ui</code>，不能简单把现有函数整体套进 <code>compute()</code>。

计划：

- 解码/编码边界先转成原始字节或 RGBA buffer
- 纯像素计算进入长生命周期 worker isolate，或者整体迁到 Android executor
- 原生数据库、ZIP、文件复制和重图像任务进入专用 Executor
- MethodChannel 主线程只进行参数校验和结果回传
- 支持取消、进度、超时和页面销毁后的结果丢弃

### 8.5 Liquid Glass 和模糊效果需分级

实时捕获、BackdropFilter、多个全屏动画可能在低端机或高刷新率设备掉帧。

计划：

- 首先用 profile mode 捕获 UI/raster 时间
- 模糊区域严格裁剪；同一模糊源评估 BackdropGroup/backdropKey
- 只过滤单个子组件时优先 ImageFiltered
- 支持“关闭动态效果/减少动画”的系统设置
- 建立关闭、静态、实时三档；根据用户设置而不是设备型号猜测

## 9. 审计发现：P3 可维护性、无障碍与文档

### 9.1 模块边界

当前全部 Dart 通过 main.dart 的 <code>part</code> 共享私有符号。建议增量拆分为：

- <code>domain/</code>：实体、值对象、验证、财务公式
- <code>data/</code>：本地仓库、导入导出、WebDAV、迁移
- <code>features/</code>：assets、wishes、analytics、settings、stickers
- <code>platform/</code>：MethodChannel contracts
- <code>l10n/</code>：ARB 与生成代码

不做一次性大爆炸重构。每次只迁移一个叶子模块，行为零变化，单独提交。

### 9.2 国际化

中英文 key 数量目前保持一致，但 5,058 行手写 Map 和字面量映射很难审查；简体文本存在却没有真正的 zh-Hans locale。

计划：

- 先决定支持 <code>zh-Hans</code>、<code>zh-Hant</code>、<code>en</code> 三套，推荐三套都保留
- 迁移到 ARB + gen_l10n，启用 missing translation 检查
- 枚举显示名称不再落盘；持久化只保存稳定 code
- 不再以本地化名称作为统计 key
- 迁移期间禁止整文件格式化造成无关 diff

### 9.3 无障碍和自适应

缺口包括：图表缺少 Semantics、底部 Dock 标签不展示/不完整、固定尺寸可能在极窄窗口溢出、颜色承担信息、部分操作目标和大字体未验证、没有减少动画处理。

验收至少覆盖：

- 触控目标不小于 48 × 48 logical pixels
- 200% 字体缩放不遮挡关键操作
- TalkBack 可读出图表摘要、当前 Tab、按钮状态和错误
- 信息不只依赖颜色
- 320dp、390dp、600dp、840dp 宽度截图/布局测试
- <code>disableAnimations</code> 或可访问性设置开启时停止非必要动画

### 9.4 文档漂移

需要修订：

- <code>TECHNICAL_GUIDE.md</code> 中 AGP/版本信息
- <code>DATABASE_UPGRADE_PLAN.md</code> 和 <code>REFERENCE_IMPLEMENTATION_MAP.md</code> 中“仍使用 SharedPreferences”的旧描述
- <code>FEATURE_SPEC_V2.md</code> 中已经实现或已变更的数据模型
- <code>BUILD_PROCESS.md</code> 中过时构建建议
- <code>OPEN_SOURCE_RELEASE.md</code> 中不存在的 CI 路径和截图说明
- screenshots README 和占位素材说明
- 明确把 ORIGINAL_VUE_HANDOFF 标为历史参考，不作为当前事实来源

文档变更必须与对应代码块同提交；最终另做一次只修事实和索引的文档收口提交。

## 10. 官方资料调研与对现有项目的采用方式

以下只选用 Flutter、Dart、Android、GitHub、RFC 等一手资料。版本升级仍需在实施当天重新读取 changelog 和兼容要求。

| 官方资料 | 核心结论 | 对 Valora 的采用 |
|---|---|---|
| [Flutter 性能最佳实践](https://docs.flutter.dev/perf/best-practices) | 缩小 rebuild 范围、懒构建、避免昂贵绘制，并以帧预算判断 | selector 化状态、sliver、局部动画；先测后改 |
| [Flutter DevTools Performance](https://docs.flutter.dev/tools/devtools/performance) | Profile 模式分析 UI/raster frame，可跟踪 builds/layout/paints | 固化 7 条性能场景和前后 timeline |
| [Flutter Isolates](https://docs.flutter.dev/perf/isolates) | 重计算可移出主 isolate；dart:ui 在 isolate 中不可用 | 只迁移纯字节/像素算法，或交给原生 executor |
| [Flutter 集成测试性能分析](https://docs.flutter.dev/cookbook/testing/integration/profiling) | 可用 traceAction 和 timeline summary 重放场景 | 为启动、滚动、搜索、分析和贴纸建立 profile 测试 |
| [Flutter 架构指南](https://docs.flutter.dev/app-architecture/guide) 与 [架构建议](https://docs.flutter.dev/app-architecture/recommendations) | View/ViewModel/Repository/Service 分责，repository 为事实源 | 渐进拆分 AppStore，不引入一次性框架重写 |
| [Flutter 测试概览](https://docs.flutter.dev/testing/overview) | 大量 unit/widget，辅以关键 integration tests | 先覆盖领域和仓库，再覆盖主要用户旅程 |
| [Flutter 无障碍](https://docs.flutter.dev/ui/accessibility) | 大触控目标、大字体、语义、确认/撤销 | 形成无障碍验收矩阵 |
| [Flutter 国际化](https://docs.flutter.dev/ui/internationalization) | ARB + gen_l10n 是标准生成流程 | 替代手写巨型 Map |
| [Dart linter rules](https://dart.dev/tools/linter-rules) | Flutter 项目推荐 flutter_lints | 以渐进方式启用，基线告警不一次性混入 |
| [Flutter Memory 工具](https://docs.flutter.dev/tools/devtools/memory) | 用 diff snapshot 定位泄漏和未释放对象 | 检查 controller、listener、image cache 和反复开关页面 |
| [Flutter App Size](https://docs.flutter.dev/perf/app-size) | Release/AAB 和 analyze-size 才能代表体积 | 比较 ML Kit、ABI、图标和资源改造前后 |
| [BackdropFilter API](https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html) | 精确裁剪、共享 filter key；单子树可用 ImageFiltered | 优化 Liquid Glass 前先验证模糊层结构 |
| [Android Keystore](https://developer.android.com/privacy-and-security/keystore) | 密钥材料可保持不可导出，并限制使用条件 | 加密 WebDAV 密码；导出和备份不含密钥/明文 |
| [Android Auto Backup](https://developer.android.com/identity/data/autobackup) | 默认会备份大量私有文件，应配置 data extraction rules | 排除凭据、临时归档和恢复 staging |
| [Android ZIP 路径遍历防护](https://developer.android.com/privacy-and-security/risks/zip-path-traversal) | 校验 canonical destination 并安全处理目标目录 | staging + canonical path + 资源上限 + 原子提交 |
| [Android 持久后台任务](https://developer.android.com/develop/background-work/background-tasks/persistent) | WorkManager 适合跨重启、带约束的可靠工作 | 自动云备份与耗时 Widget 更新 |
| [Android AlarmManager](https://developer.android.com/develop/background-work/services/alarms) | 多数提醒可用不精确闹钟，精确闹钟应限于核心需求 | 日期提醒默认 inexact，每条唯一 identity |
| [Android Photo Picker](https://developer.android.com/training/data-storage/shared/photo-picker) | 系统 Picker 提供选定媒体访问，Activity Result API 是推荐入口 | 逐步替换 raw action/startActivityForResult |
| [Android AppWidget 高级指南](https://developer.android.com/develop/ui/views/appwidgets/advanced) | full update 最贵，partial update 更轻；Receiver 时间有限 | 按 provider/字段定向更新，耗时工作转后台 |
| [ML Kit 主体分割](https://developers.google.com/ml-kit/vision/subject-segmentation/android) | API 为 beta，模型需首次下载，兼容/可用性要显式处理 | 提供下载中/不可用状态和回退，不宣称离线模型已完成 |
| [Android Room](https://developer.android.com/training/data-storage/room/) | 对非平凡结构化数据推荐 Room，提供查询和迁移检查 | 作为规模阈值后的方案，不立即推翻现有 JSON 存储 |
| [GitHub Actions 安全使用](https://docs.github.com/en/actions/reference/security/secure-use) | 最小权限、固定第三方 Action SHA | 加固发布工作流 |
| [GitHub Artifact Attestations](https://docs.github.com/en/actions/concepts/security/artifact-attestations) | 可为构建产物提供来源证明 | 正式发布阶段生成 provenance |
| [Dependabot 版本更新](https://docs.github.com/en/code-security/concepts/supply-chain-security/dependabot-version-updates) | 可维护 Actions 和依赖更新 | 小批量升级并由完整验证门禁保护 |
| [WebDAV RFC 4918](https://www.rfc-editor.org/rfc/rfc4918.html) 与 [HTTP RFC 9110](https://www.rfc-editor.org/rfc/rfc9110.html) | ETag/条件请求可防止 lost update | 上传使用 If-Match，冲突时停止覆盖 |
| [HTTP Basic RFC 7617](https://www.rfc-editor.org/rfc/rfc7617.html) | Basic 凭据只是编码，不是加密 | 强制 HTTPS，日志和导出全部脱敏 |

### 10.1 数据层方案比较

| 方案 | 优点 | 风险/成本 | 当前建议 |
|---|---|---|---|
| A. 保留“单 JSON 快照 + SQLite”，增加 SaveCoordinator、schema、原子恢复 | 改动最小，兼容现有备份，最快修复 P0 | 数据量增大后全量序列化成本仍在 | **立即采用** |
| B. Android Room 规范化表 | 原生迁移、查询和约束成熟 | Flutter/Android 双层模型、MethodChannel 面大，只支持 Android | 数据量或保存延迟越过阈值后再 PoC |
| C. Flutter 侧 Drift/SQLite | 跨平台边界更清晰、可类型化查询 | 新依赖、大迁移、与原生 Widget 数据共享需设计 | 若确认未来扩展 iOS/桌面再评估 |

决策阈值：在 2,000 条资产或 500 张媒体的基准中，如果序列化/保存 p95 超过 100ms、启动解析 p95 超过 300ms，或者需要高频局部查询，再启动 B/C 的独立 PoC；否则避免为“架构更漂亮”承担大迁移风险。

### 10.2 云端方案比较

| 方案 | 能力 | 当前建议 |
|---|---|---|
| 远程快照备份 | 单设备上传/下载、冲突即停止 | **第一阶段采用并准确命名** |
| 双向整包覆盖 | 最后写入者覆盖 | 不采用 |
| 字段级同步 | 多设备合并、冲突解决 | 需修订号/事件账本/墓碑后另立项目 |

## 11. 分阶段实施路线与独立提交

### 阶段 0：建立可验证基线

#### B00 — 固化工具链、审计清单与基线报告

目标：确保后续每个提交的“通过”含义一致。

变更：

- 记录 Flutter/Dart/Java/Gradle/Android SDK 实际版本，不依赖“stable”口头描述
- 增加只读审计脚本：文件清单、版本、工作区状态、APK 时间戳/哈希
- 建立基线问题清单，区分本块新失败与仓库既有失败
- 不在此块升级依赖

验收：

- 干净克隆可运行审计脚本
- 输出不含用户名、密码、签名材料
- Debug APK 可从明确 SDK 版本构建

建议提交：<code>chore(tooling): establish reproducible verification baseline</code>

#### B01 — 测试骨架与 CI 门禁

目标：先有防护，再改数据层。

变更：

- 引入 flutter_lints，但以单独基线文件或分批修复控制 diff
- 新建 domain、repository、widget、integration 测试目录
- CI 增加 format check、analyze、unit/widget test、Debug APK
- Release job 仅在前置门禁通过后执行

验收：

- 本地与 CI 命令一致
- 故意破坏格式/测试时 CI 必须失败
- 不在本块顺手修复全部 lint

建议提交：<code>test: establish layered quality gates</code>

### 阶段 1：先保住数据

#### B02 — 存储结果类型与启动恢复模式

目标：加载失败不再伪装成空数据。

涉及：<code>store.dart</code>、<code>app_bootstrap.dart</code>、MainActivity 数据库桥接、错误页、repository tests。

实现：

- 定义 empty/success/recoverableFailure/fatalFailure
- 原生返回结构化错误码
- 失败时只读，不自动保存
- 保留最近校验成功快照

验收：首次安装、损坏 JSON、SQLite 异常、通道异常四类测试；已有数据在失败场景中不发生写入。

建议提交：<code>fix(storage): prevent load failures from becoming empty data</code>

#### B03 — schema、校验和时间精度

目标：让数据格式可演进、可拒绝、可解释。

实现：

- 分离 storageSchemaVersion、exportSchemaVersion 和 appVersion
- 审计时间改 ISO-8601 + 时区；业务日期保持 date-only
- 添加主键、引用和枚举校验
- 老数据迁移有 fixture 和幂等测试

验收：v1/v2 fixture 能读；未知未来 schema 拒绝覆盖；迁移两次结果一致；同日顺序不再丢失。

建议提交：<code>fix(data): version persisted data and preserve timestamps</code>

#### B04 — 凭据安全存储和导出脱敏

目标：任何用户数据导出都不含 WebDAV 明文密码。

实现：

- Android Keystore 密钥 + 加密凭据存储
- 旧明文一次性迁移
- 导出/日志/剪贴板/云端 payload 脱敏
- Manifest 增加 data-extraction-rules/fullBackupContent
- 设置页改为“已保存凭据/重新输入”，不回显密码

验收：

- 扫描 JSON、ZIP、SQLite 备份、日志均找不到测试密码
- 升级后原配置仍可连接
- 清除安全凭据后不会破坏资产数据
- 换机恢复要求重新输入密码

建议提交：<code>fix(security): isolate and redact WebDAV credentials</code>

回退注意：回退到旧版本后不会自动恢复已移除的明文密码，用户需要重新输入；资产数据保持兼容。

#### B05 — 保存串行化与 UI 持久化状态

目标：消除并发保存覆盖和无意义写入。

实现：

- SaveCoordinator 串行队列
- 领域命令产生不可丢失 revision
- 展示态不进入持久化快照
- 保存状态与重试 UI
- 设置类变更可 coalesce，CRUD 不合并

验收：并发 100 次变更最终 revision/JSON 正确；模拟第 N 次失败能重试；搜索输入不触发保存。

建议提交：<code>fix(storage): serialize and surface persistence operations</code>

#### B06 — 原子备份导入

目标：任何失败都保持导入前状态。

实现：

- staging、资源上限、canonical path
- schema/引用/媒体哈希预检
- 结构化路径重写
- 导入前快照、确认、原子提交、失败清理
- CSV formula injection 和 Markdown 转义

验收：正常旧版包、损坏 JSON、重复 ID、缺媒体、超限 ZIP、路径逃逸、磁盘空间不足、用户取消；每个失败用例均无孤儿文件、无当前数据变化。

建议提交：<code>fix(backup): make archive restore validated and atomic</code>

#### B07 — WebDAV 条件上传与冲突页

目标：云端数据不被静默覆盖。

实现：

- HTTPS 校验、超时、大小限制
- ETag/If-Match、内容哈希、远端摘要
- 下载前本地快照和确认
- 409/412 进入冲突页，不自动重试覆盖
- 自动备份使用唯一 WorkManager 任务

验收：fake WebDAV server 覆盖首次上传、无变化跳过、ETag 冲突、认证失败、超时、离线、超大响应和损坏 JSON。

建议提交：<code>fix(sync): prevent silent WebDAV overwrite conflicts</code>

### 阶段 2：统一功能正确性

#### B08 — 纯 Dart 领域验证器

目标：资产、心愿、快速创建使用同一规则。

实现：Money、DateRange、Lifecycle、Recovery、Addon validators；统一错误 key；保存 busy guard；分类/标签随主事务提交。

验收：边界表驱动单元测试 + 三类表单 widget tests；双击保存只创建一条数据。

建议提交：<code>fix(domain): unify asset and wish validation</code>

#### B09 — 生命周期与财务口径

目标：让所有页面对同一资产得出同一结果。

实现：

- 固化净成本、回收、售出、退役、服务天数公式
- 日耗趋势在生命周期结束后停止累积
- 负净成本保留
- 聚合按稳定 ID
- 删除伪数据进度

验收：购买当天、跨日、未来日、零成本、多次回收、超额回收、售出、退役、同日事件、时区边界的 golden values。

建议提交：<code>fix(analytics): align lifecycle and cost semantics</code>

#### B10 — 恢复、删除、撤销交互

目标：危险动作均可预知、可恢复。

实现：统一 destructive action sheet；影响摘要；快照预览；导入前快照；普通删除 Undo。

验收：TalkBack 可读、重复点击不会执行两次、取消不改变数据、Undo 恢复全部关系。

建议提交：<code>fix(ux): make destructive actions explicit and recoverable</code>

#### B11 — 原生桥接的类型化结果

目标：取消、失败和成功不再混淆。

实现：MethodChannel contract 文档；typed result/error；超时、取消、权限、空间、格式、模型状态错误；日志脱敏。

验收：Dart contract tests + Android unit tests；每个错误映射到正确文案；调用方不再在 null 时显示成功。

建议提交：<code>refactor(platform): type native operation results</code>

#### B12 — 到期提醒闭环

目标：从设置到重启恢复都可验证。

实现：提醒模型和 UI、唯一 PendingIntent、Boot/timezone/package-replaced 重排、通知权限状态、取消/修改。

验收：两个同时提醒不会覆盖；重启后存在；修改/删除资产同步更新；权限拒绝有状态；日期提醒误差符合 inexact 语义。

建议提交：<code>feat(reminders): complete lifecycle notification scheduling</code>

#### B13 — 媒体选择、相机与 ML Kit 就绪状态

目标：原生媒体路径现代化且不会假成功。

实现：

- Activity Result API/Photo Picker
- 相机使用 FileProvider full-resolution output，不再只取 thumbnail
- 主体分割明确 downloading/ready/unavailable
- 生命周期恢复 pending operation
- FileProvider 收窄到专用 share/capture 目录

验收：Android 7、10、13+；拒绝权限、旋转、后台回收、取消、超大图、模型首次下载和离线回退。

建议提交：<code>fix(media): harden picker camera and segmentation flows</code>

#### B14 — 心愿与附加项能力补齐

目标：心愿编辑不再静默保留不可编辑的 addons，并统一删除/转换语义。

实现：编辑附加项、排序/删除；转换为资产时保持关系和时间；明确售出价空值规则。

验收：round-trip、转换失败回滚、旧数据兼容、表单双击测试。

建议提交：<code>feat(wishes): complete addon and conversion editing</code>

### 阶段 3：以数据驱动性能优化

#### B15 — 性能基准与可重复数据集

目标：先获得基线，不在同一提交中优化。

数据集：0/50/500/2,000 条资产，0/100/500 张媒体；固定随机种子；小/中/大归档。

场景：

1. 冷启动到首个可交互帧
2. 首页列表、网格、贴纸各滚动 30 秒
3. 连续搜索输入与清空
4. 四个主 Tab 往返 10 次
5. 打开分析页和每个详情
6. 连续修改设置滑杆
7. 创建/编辑/删除/恢复资产
8. 10MB/100MB 归档导出导入
9. 贴纸预览参数连续调整

采集：UI/raster p50/p95/max、missed frame budget、build/layout/paint 数、启动 p50/p95、内存峰值与回落、GC、保存时延、Widget 更新时间、APK/AAB 体积。

建议提交：<code>perf: add reproducible application benchmarks</code>

#### B16 — 缩小状态订阅与动画重建

目标：搜索和 Shell 动画不再重建 MaterialApp/PageView 静态部分。

实现：Theme/Locale 独立；feature selectors；动画 child；页面本地搜索；监听器 dispose。

门槛：同一脚本下 widget build 数显著下降；UI/raster p95 不回退；业务 golden 全通过。

建议提交：<code>perf(ui): isolate store and animation rebuilds</code>

#### B17 — 首页、心愿与分析 Sliver 化

目标：首屏成本不随全部数据线性增长。

实现：builder/sliver、稳定 key、图片解码尺寸、分页式统计子区。

门槛：2,000 条数据的首屏 build 数接近可见项数量；滚动 p95 改善；位置和选择状态可恢复。

建议提交：<code>perf(lists): lazily build large feature surfaces</code>

#### B18 — 保存、设置和 Widget 更新降频

目标：高频展示变化不放大为全量 I/O。

实现：滑杆 onChangeEnd、dirty field、revision 去重、定向 Widget/partial update、后台耗时工作。

门槛：拖动一次只产生一次持久化；不相关变更不更新 8 个 Widget；保存错误仍可见。

建议提交：<code>perf(storage): coalesce writes and widget refreshes</code>

#### B19 — 图像、ZIP 和数据库后台执行

目标：重任务不阻塞 Flutter 或 Android 主线程。

实现：worker isolate/原生 executor、取消和进度；ZIP 流式处理；数据库桥接后台执行；结果回主线程。

门槛：100MB 归档和高分辨率贴纸处理期间 UI 可响应；页面销毁无泄漏/晚到 setState；输出像素和归档内容回归一致。

建议提交：<code>perf(native): move heavy media and archive work off main threads</code>

#### B20 — Liquid Glass、动画和绘制分级

目标：保留设计语言，同时尊重帧预算和减少动画设置。

实现：模糊裁剪/分组、静态 child、重绘边界、修正 always-true shouldRepaint、动态效果三档、disableAnimations。

门槛：低端参考机滚动 p95 改善；120Hz 设备按约 8ms 预算观察；关闭效果时没有后台捕获。

建议提交：<code>perf(effects): bound glass animation and repaint costs</code>

#### B21 — 分析缓存与事件模型决策

目标：避免每次 build 重算全量分析，同时不缓存错误口径。

实现：先以 revision 为 key memoize；缓存稳定 ID 结果；只在数据变化时解析 snapshot；评估估值事件账本 PoC。

门槛：无数据变化时分析 getter 不重算；修改一条资产正确失效；缓存前后结果逐项一致。

建议提交：<code>perf(analytics): cache aggregates by data revision</code>

#### B22 — 体积、ABI 与依赖评估

目标：用 AAB analyze-size 决定资源和 ML 依赖，而不是盲删。

实现：图标按显示尺寸提供、资源引用清理；记录 arm64-only 的产品限制；评估 ML Kit 模块成本、R8 keep 规则和 Jetifier 必要性。

门槛：Release/AAB 能复现；功能矩阵通过；体积变化有报告；不以破坏 Android 7 支持换取微小收益。

建议提交：<code>perf(package): reduce verified release footprint</code>

### 阶段 4：结构、语言、体验与发布收口

#### B23 — 渐进模块化第一批

目标：先提取纯 domain 和 platform contract，不改变 UI。

验收：公共 API 有测试；diff 仅为移动/可见性调整；所有功能行为一致。

建议提交：<code>refactor: extract domain and platform boundaries</code>

后续每个 feature 单独一块，不能把 assets、wishes、analytics、settings 同时迁移。

#### B24 — ARB/gen_l10n 与三 Locale

目标：生成式国际化、稳定 key、简繁英明确支持。

验收：所有 key 三语齐全；系统 zh-CN/zh-TW/en 路由正确；日期/数字/货币格式测试；截图无溢出。

建议提交：<code>refactor(l10n): adopt generated three-locale resources</code>

#### B25 — 无障碍和窗口自适应

目标：手机窄屏、大字体、平板和 TalkBack 可用。

验收：320/390/600/840dp golden；200% 字体；TalkBack 核心旅程；减少动画；颜色无关信息。

建议提交：<code>fix(accessibility): support scalable and adaptive interactions</code>

#### B26 — CI、签名与供应链加固

目标：可验证、可追溯的正式产物。

实现：最小权限、Action SHA 固定、Dependabot、正式签名失败关闭、APK/AAB hash/cert/version、artifact attestation、SBOM/第三方许可证检查。

验收：无签名 secret 的发布 job 必须失败；产物能验证来源；PR 不拥有发布权限。

建议提交：<code>ci: harden signed release provenance</code>

#### B27 — 文档与版本事实收口

目标：文档准确描述最终实现。

实现：更新技术指南、数据库/同步语义、备份安全、构建、权限、Widget、贴纸、版本；标记历史文档。

验收：文档路径链接有效；命令在干净环境验证；不再声称空 BootReceiver/本地模型已完成。

建议提交：<code>docs: align product and technical guidance with implementation</code>

## 12. 每块统一验证清单

实际命令以 B00 固化的 SDK 路径为准；下面是顺序，不预先假定机器上的 Flutter 绝对路径。

~~~text
1. git status --short
2. git rev-parse --short HEAD
3. dart format --output=none --set-exit-if-changed <本块 Dart 文件>
4. flutter test --no-pub <本块聚焦测试>
5. flutter test --no-pub
6. flutter analyze --no-pub
7. git diff --check
8. flutter build apk --debug --no-pub
9. 检查 APK LastWriteTime、CreationTime、长度、SHA-256
10. git diff --stat && git diff
11. git add <精确文件列表>
12. git diff --cached --check && git diff --cached
13. git commit -m "<本块唯一目标>"
14. git status --short
~~~

附加门禁：

- Android 原生块：Gradle unit/lint、相关 Android instrumented test、至少一个真实设备路径
- 数据迁移块：旧 fixture、幂等、失败回滚、未来 schema 拒绝
- 性能块：profile mode 前后同设备/同数据/同脚本对比
- Release 块：Release APK + AAB、签名证书、哈希、时间戳、安装/升级测试
- 视觉块：目标路由确认后再截图，截图不能替代交互验证

如果 <code>--no-pub</code> 只依赖缓存而无法证明依赖可解析，要在提交记录中注明；正式发布前必须执行一次联网依赖解析和锁文件验证。

## 13. 测试矩阵

### 13.1 Unit

- 金额、日期、生命周期、回收、日耗、趋势、负净成本
- ID 分组、重名分类/标签、悬空引用
- schema 解码、迁移、未来版本拒绝
- export redaction、CSV/Markdown escaping
- SaveCoordinator 排队、合并、失败和重试
- ETag/If-Match 状态机

### 13.2 Widget

- 三类表单共享验证
- 保存 busy/错误/重试
- 删除/恢复/冲突确认
- 三 Locale 与大字体
- 图表 Semantics 和空/错误/大数据状态
- 320/390/600/840dp 布局

### 13.3 Integration

- 首次启动 → 创建 → 编辑 → 生命周期 → 分析 → 删除 → 撤销
- 导出 → 清空 → 导入 → 媒体/关系/统计一致
- WebDAV 首传、增量无变化、冲突、下载恢复
- 设置滑杆、重启后持久化
- 相册、相机、OCR、条码、贴纸
- 提醒创建、修改、取消、重启恢复

### 13.4 Android 真实设备

- API 24、29、33+ 至少各一档
- 低内存/低存储、离线、慢网、权限拒绝
- 8 种 Widget 添加、更新、缩放、深色模式、厂商桌面
- Android 13+ Photo Picker 与通知权限
- 真实 WebDAV 服务的 TLS、认证、ETag
- 进程被杀、设备重启、时区变化

测试、分析和 APK 构建只证明各自范围，不能写成“已经过设备验证”。

## 14. 性能验收门槛

绝对目标在 B15 基线后锁定；以下为初始门槛：

- 60Hz 场景以约 16ms、120Hz 场景以约 8ms 的单帧预算观察 UI/raster
- 关键滚动场景 missed-frame ratio 目标不高于 1%，且不得比基线恶化
- 低端参考机冷启动到可交互 p95 至少改善 20%，或稳定低于 2 秒
- 2,000 条资产首屏只构建可见项附近的子项
- 搜索输入不产生数据库写入
- 一次设置滑杆拖动最多一次持久化
- 同一领域命令最多一次有效快照落盘，失败可重试且不丢 revision
- 反复打开/关闭 5 次重页面并触发 GC 后，稳定内存相对起点增长不超过 10%
- 100MB 合法归档处理期间主线程保持可交互
- APK/AAB 体积优化必须同时证明功能、许可证和最低 API 无回退

若某一目标与真实设备基线不合理，应在 B15 结果中调整并解释，不能为了“达标”更换设备或数据集。

## 15. 数据迁移与回退策略

| 变更 | 前向迁移 | 回退风险 | 防护 |
|---|---|---|---|
| 时间精度 | 旧 date-only 保留原日并补解释标记 | 旧版会再次丢时间 | 升级前快照；格式向后可读 |
| 凭据安全存储 | 明文读一次后加密并清除 | 旧版无法读取安全存储 | 回退时用户重新输入密码 |
| schema | 每版本纯函数迁移 | 未来字段被旧版忽略 | 备份原始 payload；拒绝未知主版本 |
| 保存协调器 | 不改变外部 JSON | 风险低 | golden JSON 比较 |
| 原子导入 | 旧包先 staging 后转换 | 风险低 | 保留旧 fixture |
| 事件账本（若采用） | 从当前状态生成 inferred 初始事件 | 无法还原真实历史 | UI 标记推断；不伪造时间 |
| Room/规范化（若采用） | 双读校验后切换 | 大 | 独立 PoC、双写期、哈希核对、回滚开关 |

任何迁移块在提交前都必须保留：

- 迁移前 fixture
- 迁移后 golden
- 二次迁移幂等结果
- 中途失败后的旧数据完整性
- 明确的最低可回退版本

## 16. 需要产品确认的决策

这些决策不会阻止先完成 B00–B07，但必须在对应功能块前确认：

1. **语言**：推荐正式支持 zh-Hans、zh-Hant、en，而不是把所有中文系统都映射到繁体
2. **日耗口径**：推荐资产售出/退役后停止累计服务天数
3. **负净成本**：推荐分析保留负值，仅视觉进度条截断
4. **云端命名**：推荐第一阶段称“WebDAV 远程备份”，不宣称双向同步
5. **提醒精度**：推荐日期级、不精确提醒；不默认申请 exact alarm 权限
6. **本地贴纸模型**：推荐先完善 ML Kit 下载状态和降级；独立模型需通过许可证、模型卡、体积、隐私和准确率评审后再决定捆绑或按需下载
7. **Android 系统备份**：推荐资产数据可按政策纳入，凭据、密钥、临时归档和 staging 必须排除
8. **ABI**：当前仅 arm64-v8a；需确认是否接受无法覆盖 x86_64 模拟器和部分旧设备

## 17. 不应采用的“快捷修复”

- 不把所有异常 catch 后继续返回成功
- 不通过延时、重复调用或全量 setState 掩盖竞态
- 不把密码做 Base64 后称为加密
- 不在 ZIP 检查失败后继续尝试部分导入
- 不用最后写入者覆盖来模拟同步
- 不把逐像素 dart:ui 函数直接套进 compute()
- 不一次性重写全部 part、状态管理和数据库
- 不为了 lint 全绿混入数千行无关格式化
- 不因为 Debug APK 成功就宣称 Release 可发布
- 不因为 Widget/通知代码存在就宣称真实设备闭环完成
- 不用虚构的健康分数或固定进度冒充真实分析
- 不盲目升级所有依赖；每个升级读取官方 changelog、单独验证、单独提交

## 18. 依赖关系与推荐执行顺序

~~~mermaid
flowchart LR
    B00 --> B01 --> B02 --> B03 --> B04
    B03 --> B05 --> B06 --> B07
    B05 --> B08 --> B09 --> B10 --> B11 --> B12 --> B13 --> B14
    B01 --> B15
    B05 --> B15
    B15 --> B16 --> B17 --> B18 --> B19 --> B20 --> B21 --> B22
    B09 --> B21
    B11 --> B13
    B22 --> B23 --> B24 --> B25 --> B26 --> B27
~~~

可并行思考但不合并提交：

- B04 凭据安全与 B06 导入安全属于不同威胁面，必须分别提交
- B12 提醒与 B13 媒体都在 Android 层，但验收设备路径不同，不能合并
- B16 重建优化与 B17 懒列表必须分别测量，才能知道收益来源
- B24 国际化与 B25 无障碍会互相影响布局，但仍需独立提交和各自截图

## 19. 每阶段完成判定

### 阶段 0 完成

- 干净环境能执行统一门禁
- 基线问题被记录而不是隐藏
- CI 能阻止格式、测试、分析和 Debug 构建失败

### 阶段 1 完成

- 加载失败不会覆盖数据
- 导出/备份/日志不含明文凭据
- 保存顺序可证明
- ZIP 恢复原子且有资源上限
- WebDAV 冲突不会静默覆盖

### 阶段 2 完成

- 领域规则唯一
- 财务/生命周期口径有公式和测试
- 所有危险操作可预览/撤销或确认
- 提醒、媒体、心愿能力形成真实设备闭环

### 阶段 3 完成

- 所有优化都有同场景前后数据
- 关键 UI、I/O、图像和 Widget 指标达到锁定门槛
- 没有以功能回退换取数字改善

### 阶段 4 完成

- 模块、语言、无障碍、CI 与文档一致
- Release APK/AAB 可追溯、正式签名、可升级安装
- 所有已知问题均标记为完成、延期并说明原因，或独立列入后续路线

## 20. 实施记录模板

每完成一个小块，在提交说明或对应记录中填写：

~~~text
块编号：
目标：
开始 HEAD：
涉及文件：
新增/修改测试：
格式化：
聚焦测试：
全量测试：
静态分析：
git diff --check：
Debug APK：
附加 Release/设备验证：
产物路径、时间、大小、SHA-256：
基线既有问题：
本块残余风险：
提交 SHA：
回退方法：
~~~

## 21. 规划阶段最终结论

Valora 的核心产品能力已经成形，当前最值得投入的不是继续堆叠页面，而是先让“本地优先”承诺真正成立：数据失败可见、保存有顺序、备份可恢复、凭据不泄露、云端不静默覆盖、发布产物可信。完成这些基础后，再统一表单与财务口径、补齐提醒和媒体闭环，最后用 profile 数据逐项优化。

推荐从 B00 开始，严格按一个小块、一次完整验证、一个独立提交推进。任何一块构建或核心测试未通过，都停在该块修复或回退，不进入下一块。
