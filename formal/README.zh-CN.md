# 形式化模型（TLA+）

[English](README.md)

这里是用 TLC 模型检查器验证过的设计规则，也包括证明某条规则有错的运行。这些模型验证的是**设计，不是代码实现**：规则在这里成立，代码仍可能写错。注释和报告大多是中文。

| 目录 | 模型内容 | 发布了什么 |
|---|---|---|
| [`bridge-core/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/bridge-core) | 以太坊桥的规则：在不诚实少数派和收买下的叫停、否决、委员会任期、入金与退出 | 第 1–14 轮（2026-11-27 至 12-06）：全部模型、每次运行的状态数与结论、反例、每轮报告，以及第 13、14 轮总结报告 |
| [`pq-design/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/pq-design) | 抗量子设计的几个部分：密钥托管（06）、共识证书与信标、存储抽查（08、21）、创世参数与量子应急（10）、TEE 钉住与节点登记（12）、守卫者分散存储（15） | 模型、配置、运行脚本和记录的结果 |
| [`supervision/`](https://github.com/niumeta/niumeta-reports/tree/main/formal/supervision) | 决定存储何时算确认的监督状态机 | 模型、配置和运行记录 |
| [`../reproduce/src/cross-shard`](../reproduce/README.md#3-cross-shard-model)、[`../reproduce/src/pq/account-models`](../reproduce/README.md#4-post-quantum-account-models) | 跨分片转账；换钥与恢复 | 早已发布，附运行方法 |

## 怎么看结果

- **成立（穷尽）**：TLC 走遍了这个配置下所有可达状态，性质成立。**有界**：没跑完，只覆盖走到的部分。
- **违例**常常是预期的：每条性质都配了一个故意改坏的版本（负控），必须被查出来。否则检查通过也可能只是模型根本看不见问题。
- 模型规模很小：账户、分片、天数都很少。更大的情形在报告里论证，没有逐一检查。

## 暂不发布的

桥模型第 15 轮（2026-12-07）发现两处缺口，在多个分片同时运行时才有影响。补上这两处的设计文字还没写。写好之后再发布第 15 轮。现在只有一个分片，不受影响。

## 自己重跑

每轮目录里有当时用的生成和运行脚本。各轮用的是 v1.7.4 发布版中的 TLC 2.19（SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88`）。指向我们机器的路径已换成 `〈模型目录〉` 这类占位符，本地运行时改成自己的路径即可。有些配置要几十 GB 内存、跑几个小时。
