# 台架证据

[English](README.md)

这里是[台架运行史](../TESTBED.zh-CN.md)和[故障档案](../INCIDENTS.zh-CN.md)背后的原始数据，全部是脚本导出的数字。原始证据本身共 154 GB，包括日志、度量、镜像和程序，不公开：其中有内部网络信息，还有尚未开源的节点软件。

| 文件 | 内容 |
|---|---|
| [`blocks/`](https://github.com/niumeta/niumeta-reports/tree/main/evidence/blocks) | 每轮已结束的运行一个文件：每个区块的高度，以及监控第一次看到它的时间（Unix 时间，秒）。运行史那张表可以据此重算 |
| [`windows/`](https://github.com/niumeta/niumeta-reports/tree/main/evidence/windows) | [计划](../plans/README.md)里定的评估窗口：窗口内的逐块时间、开跑以来的监控采样（只有数字和规则编号），以及重算判定的 `check.py` |
| [`restart-drills.csv`](restart-drills.csv) | 脚本化重启演练的结果：S1 重启单个验证节点，S4 重启全网 |
| [`storage-node-memory.csv`](storage-node-memory.csv) | 每次监控采样时存储节点的内存：所有应答节点的平均值和最大值 |
| [`raw-digests.json`](raw-digests.json) | 每轮原始证据的指纹，见下文 |

## 局限

- 区块时间是监控看到区块的时间，不是出块时间。监控漏看的高度，运行史不计停顿。
- `restart-drills.csv` 只含输出了机器可读汇总的演练。冻结席位、让一个验证节点离线几小时等其他演练，见故障档案。
- 内存采样时间取自采样文件。有负载和无负载的采样混在一起，哪些运行有负载见运行史。
- 正在进行的运行，结束后再加入。

## 原始证据的指纹

每一轮运行，我们都把所有原始文件连同 SHA-256 哈希列成清单，清单由我们私下保存。`raw-digests.json` 公布每份清单的 SHA-256、文件数和总大小。以后如果向审计方出示原始证据，对方可以核对这些文件就是我们发布时的那批，没有增加、删除或改动。
