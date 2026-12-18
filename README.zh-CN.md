# NiuMeta 工程报告

这里公开 NiuMeta 开发过程中的测试记录、失败记录和可复现材料。NiuMeta 是许可制的分片账本网络，验证节点运行在 AMD SEV-SNP 机密虚拟机里。

**现状：尚未上线。** 目前没有公开网络，这里的测量都来自项目自己运营的小型内部台架。节点源码仍未公开；[`reproduce/`](reproduce/README.md) 里的部分现在就公开。

[English](README.md)

## 从这里开始

- [故障档案](INCIDENTS.zh-CN.md)：坏过什么、为什么、修复后有没有复测
- [台架运行史](TESTBED.zh-CN.md)：2026-10-30 以来的每一次重建，包括六次停链
- [吞吐说明](THROUGHPUT.zh-CN.md)：测的是什么，为什么稳定优先
- [合理的质疑](FAQ.zh-CN.md)：审计、源码、去中心化，以及什么能证明我们错了
- [证据](evidence/README.zh-CN.md)：每轮运行的全部区块、演练结果、内存数据、原始文件指纹
- [形式化模型](formal/README.zh-CN.md)：桥规则 14 轮检查、抗量子与监督设计
- [根因分析原文](rca/README.zh-CN.md)：20 份内部调查原文
- [已知限制](LIMITATIONS.zh-CN.md)

## 最新数字

<!-- generated:begin -->

**最新每日记录: [2026-12-17 (UTC)](data/2026/2026-12-17.json)**

| 项目 | 数值 |
|---|---|
| 源码提交（私有仓库） | `d464f5c5bbae` |
| 已定义的发布门禁 | 443 |
| 最近结果出自本提交：通过 / 失败 / 警告 | 58 / 8 / 2 |
| 最近结果出自更早提交：通过 / 失败 / 警告 | 93 / 34 / 5 |
| 没有执行记录 | 243 |
| 当日静态门禁 | `d464f5c5bbae`: 通过 58，失败 8，警告 2 |
| 最近一次大范围门禁运行 | 2026-12-09, `552520447ac6`: 通过 89，失败 4，警告 6，受阻 0，不适用 22，跳过 1，未评估 0，中断 0 |
| 内部台架 | v37：19 个专家席 + 24 个守卫者席，自 2026-12-08T02:10:47Z 运行 |
| 当日区块 | 127942 → 135155; 平均间隔 6.108 秒，最长 17.798 秒 |
| 当日入账交易（轻载，不是容量测试） | 20238 |
| 监控采样：总数 / 有失败 / 有警告 | 1440 / 1440 / 1440 |
| 失败采样按规则分列 | [F1](data/README.md#monitoring-rules): 1, [F17](data/README.md#monitoring-rules): 1440, [F18](data/README.md#monitoring-rules): 698, [F18b](data/README.md#monitoring-rules): 1440, [F2](data/README.md#monitoring-rules): 6, [F4](data/README.md#monitoring-rules): 699, [F5](data/README.md#monitoring-rules): 1440, [F7](data/README.md#monitoring-rules): 17 |

<!-- generated:end -->

监控采样“有失败”是指某条[监控规则](data/README.md#monitoring-rules)触发，不等于停链。2026-12-10 的 589 次，全部来自我们自己定的 60 小时上限：没有装上存储修复的版本，超过就判失败。

门禁结果只对当时那个提交有效。代码正在做抗量子签名升级，所以旧提交上的结果单独列出；升级期间会有门禁失败、改写或退役。字段含义见 [`data/README.md`](data/README.md)。

**最新结果：** v37 跑满五天没有停链，但第 84 到第 120 小时的四条标准[有两条没过](reports/2026/2026-12-08-v37-hours-84-to-120.zh-CN.md)。台架继续运行。

## 你可以自己核对的

| 材料 | 能说明什么 | 用时 |
|---|---|---|
| [以太坊桥合约与测试](reproduce/README.md#1-bridge-contracts) | 合约在本地 EVM 上的行为，含真实 BLS12-381 预编译 | 约 20 分钟，主要是编译 |
| [零知识证明程序](reproduce/README.md#2-zero-knowledge-guest-programs) | 每个命题各有两套分别编写的实现（SP1 与 RISC Zero） | 本次未重新计时 |
| [跨分片协议模型](reproduce/README.md#3-cross-shard-model) | 三条安全不变量，在很小的模型上穷举 | 几秒 |
| [抗量子账户模型](reproduce/README.md#4-post-quantum-account-models) | 46 个应成立、38 个应失败的配置 | 约 3 分钟 |
| [抗量子签名对拍](reproduce/README.md#5-post-quantum-signature-cross-check) | 我们的参考向量与独立 Rust 库比对 | 约 1 分钟 |

## 报告

| 测试日期 | 报告 | 结果 |
|---|---|---|
| 2026-12-08 | [v37 第 84 到第 120 小时：没停链，委员会一直在换人](reports/2026/2026-12-08-v37-hours-84-to-120.zh-CN.md) | **未通过**：四条过了两条 |
| 2026-11-23 | [连续六天没停链，但并非没有故障](reports/2026/2026-11-23-six-day-run-silent-failure.zh-CN.md) | **约第 104 小时起静默故障** |
| 2026-11-23 | [生产参数下 60 笔/秒加压](reports/2026/2026-11-23-load-60tps-failed.zh-CN.md) | **失败** |
| 2026-09-05 | [11 个验证席，3280 笔/秒跑 6 小时](reports/2026/2026-09-05-soak-3280tps-6h.zh-CN.md) | 第四次才通过 |

两次测的都是最小单元：一条链、一个桶。含义和尚未测量的部分，见[吞吐说明](THROUGHPUT.zh-CN.md)。

## 怎么保证如实

- `data/` 和上表的数字由脚本从原始记录算出，不手工改。
- 已发布的每日文件不再改动；有错就在 [`corrections/`](corrections/README.md) 另发更正。
- 失败的测试同样发布。当前失败的门禁只公布数量，名字等修好再公布。
- 重大测试的通过标准，今后在开跑前先发到 [`plans/`](plans/README.md)。上面两份报告早于本仓库，没有做到这一点。
- 每日文件带有私有源码的摘要，将来源码公开后可以与这些记录核对。
- 报告文字由 AI 模型根据内部记录起草。这些是项目自己公布的材料，不是独立审计。
