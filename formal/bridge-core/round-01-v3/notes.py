"""Text fragments of README.md that depend on run results (read from results.log)."""
import re, os
HERE = os.path.dirname(os.path.abspath(__file__))
R = {}
for l in open(os.path.join(HERE, 'results.log')):
    m = re.match(r'(\S+) (CHECK|VETO) (\S+) \| (.*?) \| (?:maxstall=(\d+) maxlive=(\d+) \| )?(\d+) states generated, (\d+) distinct states found, (\d+) states left on queue\. \| depth (\d*) \| exit=(\d+) wall=(\d+)s', l.strip())
    if m:
        R[m.group(3)] = dict(res=m.group(4), ms=m.group(5), ml=m.group(6), gen=int(m.group(7)), dist=int(m.group(8)),
                             left=int(m.group(9)), depth=m.group(10), wall=m.group(12))
def ok(n): return n in R and 'No error' in R[n]['res']
def viol(n):
    if n not in R: return None
    m = re.search(r'Invariant (\w+) is violated', R[n]['res']); return m.group(1) if m else None
def st(n): return '%s 个不同状态、%s s' % (format(R[n]['dist'], ','), R[n]['wall']) if n in R else '未跑完'
def line(n, what):
    if n not in R: return '`%s`：未跑完（见 §8）。' % n
    if ok(n): return '`%s`：%s无违例，最大停滞 %s 天（%s）。' % (n, what, R[n]['ms'], st(n))
    return '`%s`：**%s 违例**（%s）。' % (n, viol(n), st(n))

N = {}
M02_MIN = 34   # wall minutes of the stopped M02 run (set by hand when it is stopped)
N['N02'] = '%s 个不同状态、%s s' % (format(R['N02_L22_free']['dist'], ','), R['N02_L22_free']['wall']) if 'N02_L22_free' in R else '见表'

# ---- multi-shard, all four chains
if 'M02_ms2_min_all' in R and ok('M02_ms2_min_all'):
    N['M02'] = '两片四条链全为少数派（对称性约简）：穷尽无违例，不退出，最大停滞 %s 天、最大 `liveAge` %s 天（%s）。' % (
        R['M02_ms2_min_all']['ms'], R['M02_ms2_min_all']['ml'], st('M02_ms2_min_all'))
    m02_bounded = ''
elif 'M02_ms2_min_all' in R:
    N['M02'] = '两片四条链全为少数派：**%s 违例**（%s）。' % (viol('M02_ms2_min_all'), st('M02_ms2_min_all'))
    m02_bounded = ''
else:
    lg = open(os.path.join(HERE, 'runs', 'M02_ms2_min_all', 'tlc.log')).read()
    pr = re.findall(r'Progress\((\d+)\) at [^:]+:\d+:\d+: ([\d,]+) states generated \([\d,]+ s/min\), ([\d,]+) distinct', lg)
    mx = max([int(x) for x in re.findall(r'NEWMAX", (\d+)', lg)] or [0]); ml = max([int(x) for x in re.findall(r'NEWLIVE", (\d+)', lg)] or [0])
    d, g, ds = pr[-1]
    N['M02'] = ('两片四条链全为少数派（对称性约简，堆 12 g）：**未跑完，只有有界结论**。TLC 的 BFS 已到第 %s 层（%s 个不同状态，约 %d 分钟），'
                '即自创世起至少 %d 天以内的全部行为上 `InvNoExit`、`InvStall`、`InvConfirm` 无违例，已见的最大停滞 %d 天、最大 `liveAge` %d 天（与“每链 2 次”的 8 / 9 一致）；'
                '完整状态空间（BFS 深度约 105–115）按增长速度估计还需 30–60 分钟，清单 `lists/F_M2.txt`。' % (d, ds, M02_MIN, int(d) - 2, mx, ml))
    m02_bounded = '`M02`（两片四条链全为少数派）只穷尽到自创世起 %d 天（有界）；' % (int(d) - 2)

# ---- adaptive, three shards
b2 = R.get('B05_ad3_M_b2_text'); b2r = R.get('B05_ad3_M_b2_recap14')
N['B05'] = ('一次 M 级收买（预算 2）：v3 文本下最大停滞 %s 天且**退出不可达**（`B05_ad3_M_b2_text`、`B05n`，%s）' % (b2['ms'], st('B05_ad3_M_b2_text')) if b2 else '`B05_ad3_M_b2_text` 未跑完') + \
           ('；给 ALIVE-3 的重锚原因加 14 天上界后退出可达、最大停滞 %s 天（`B05_ad3_M_b2_recap14`、`B05m`，%s）。' % (b2r['ms'], st('B05_ad3_M_b2_recap14')) if b2r else '。') + \
           '预算 4（两次 M 级收买）的三片运行在内存上限下未跑完（停在 BFS 第 28 层、330 万不同状态），其行为由静态的 `M05`（每次入环都是 M）覆盖。见 F-1。'
N['B05b'] = ('一次 M 级收买（预算 2）即给出 %s 天的冻结而退出不可达（`B05n`）。' % b2['ms']) if b2 else ''

N['M06b'] = ('最大停滞 %s 天（`M06b`）' % R['M06b_ms3_M_d1_recap28']['ms']) if 'M06b_ms3_M_d1_recap28' in R else '未跑'
N['M06c'] = ('最大停滞 %s 天（`M06c`）' % R['M06c_ms3_M_d1_recap54']['ms']) if 'M06c_ms3_M_d1_recap54' in R else '未跑'

N['A10'] = ('`A05`（两域各届 ∈ {h, m, M}）、`A10`（M 届并可阻断已证时间推进，即 L26 的近似）、`A11`（A 型）三个大配置在内存上限（全部 JVM 合计 24 GiB）与时限内**未跑完**：'
            '`A05` 停在 BFS 第 53 层（1 050 万不同状态）、`A10` 停在第 58 层（1 750 万不同状态），已生成的状态上 `InvConfirm`、`ExitLatch` 无违例，`InvStall` 在这一深度内本就不可判；`A11` 未启动。它们不计入已闭合的结论。')
N['N03'] = '（Python 的 L29 用“M / A + 阻断推进”场景展示由此导致的冻结；对应的大配置 `A10` 未跑完，所以这里只确认变异体破坏 I-18(b′)，冻结后果未在 TLC 中重现。）'
N['N06df'] = '`N06df`（v3 规则、作废时延 2 天）同样有退出，所以作废时延 2 天的两行不能区分变异体'
N['L26'] = '**未闭合**：`A10`（M + 阻断推进）、`A11`（A 型）未跑完（§8）。Python 的 L26 结论未被本检查复核'
N['LIVE'] = ('`L01`：v3 在 D1 少数派下 `LiveService` 成立。两域少数派（`L02`）与 `FREE_UNTIL` 的套索反例（`L03`）在活性模式下各需 40 分钟以上，'
             '因内存上限调整被中止，未计入结论；建模过程中较早版本的规约上这两项都跑完过（两域少数派成立；`FREE_UNTIL` 给出停滞恒为正且永不退出的套索），终版规约未重跑完。')

# ---- veto: dragging past expiry
v = []
for n, txt in (('V1_live_b9', '单链、静态少数 + 9 次收买'), ('V1_live_b12_bribeonly', '单链、12 次收买'), ('V2_live_b4', '两条链、静态少数 + 4 次收买'),
               ('V2_live_b7_bribeonly_expiry', '两条链、7 次收买'), ('V2_live_b8_bribeonly_expiry', '两条链、8 次收买'),
               ('V2_live_b12_bribeonly_expiry', '两条链、12 次收买')):
    if n in R: v.append('%s：%s' % (txt, '拖不过过期' if ok(n) else '**可拖过过期**'))
N['VEXP'] = '；'.join(v) + '。每次否决耽搁 4 天（否决当天、次日作废、作废后 72 h），每条链每周只多出一届可收买的旧届，单链盖不满 30 天的执行窗口；两条链（Phase 0 即 D1 + D2）在 ≥ 8 次收买时可以。V1、V3、V4 在这些运行中都无违例。'
N['VEXP2'] = '天精确刻度下单链拖不过过期（`V1_live_b9`、`V1_live_b12_bribeonly`），两条链 ≥ 8 次收买时可以（`V2_live_b8_bribeonly_expiry`）。披露成立，但前提应写成“在 ≥ 2 条链上持续收买”；Python 的单链结果来自 1 刻 = 1.75 天的取整（`VETO_GRACE`、`VOID_DELAY` 各成了 3.5 天）。'

N['LATCH'] = ('`runs/latch/`，3 片，TLC 穷尽（日志 `MC_latch_*.log`）：\n\n'
              '| 变异 | 结果 | 生成 / 不同状态 |\n|---|---|---|\n'
              '| 无（v3） | `InvFloor`、`InvHeadRange`、`InvRetired`、`LatchWindow`、`LatchExit`、`LatchShardExit`、`LatchRetired` 全部成立 | 14 676 / 1 750 |\n'
              '| `GUEST_NONMONO`（NiuMeta 侧 `genesisOnly` 不单调，即 D3-8 被违反） | 全部成立：合约里的闩独立挡住回退 | 103 425 / 7 168 |\n'
              '| `NO_LATCH`（`windowClosed` 不锁存） | 全部成立：`genesisOnly` 单调时闩是冗余的 | 14 676 / 1 750 |\n'
              '| `NO_LATCH + GUEST_NONMONO` | **`LatchWindow` 违例**（窗口重新打开；首个被报告的违例） | 在首个违例处停止 |\n'
              '| `READD`（`ADD(s)` 不查 `shardExited`） | **`LatchShardExit` 违例** | 在首个违例处停止 |\n\n'
              '闩与 D3-8 互为冗余，两者同时去掉才失守；这支持 v3 §4.5.4“不可清除”的写法。')

N['APA'] = '能运行、类型检查通过，但只走到 1–2 步，没有取得有意义的界（§5.10）'
N['APAFULL'] = ('Apalache 0.47.2 对 `CoreV3.tla` 类型检查通过（Snowcat；全部常量、变量与带记录参数的算子有注解），可用 `mka.py / runa.sh` 运行（`--cinit=CInit --inv=ApaInv --length=K`）。'
                '为让有界检查能覆盖重锚前后的接力，`APA_*.tla` 另给了过近似的起始谓词 `InitAny`（每条链的 `act[0]` 取任意允许的类型与 0..47 的届龄）。\n\n'
                '实际结果：**没有取得有意义的界**。四次运行都在被中止前只完成了 0–2 步：\n\n'
                '| 实例（不变量均为 `TypeOK ∧ InvStall ∧ InvNoExit ∧ InvConfirm`） | 起始 | 运行时间 | 进度 |\n|---|---|---|---|\n'
                '| `apa_ms3_min_all`：3 片 6 条链全为少数派，目标 16 步，堆 24 g | `InitAny` | 16 分钟 | 未走出第 1 步的转移检查；无结果 |\n'
                '| `apa_min_d1d2`：1 片两域少数派，目标 14 步，堆 12 g | `InitAny` | 10 分钟 | 第 1 步及其不变量通过，第 2 步进行中（因内存上限中止） |\n'
                '| `apa_min_d1`：1 片 D1 少数派，目标 10 步，堆 6 g | `InitAny` | 17 分钟 | 前 2 步通过，正在检查第 2 个状态的不变量 |\n'
                '| `apa_min_d1_init`：同上，目标 9 步，堆 6 g | `Init`（创世） | 12 分钟 | 前 2 步通过 |\n\n'
                '日志在 `runs/apa_*/apalache_len*.log`。原因：一天的复合转移（每条链 3 个届项的记录更新、集合构造、全部对手选择）编码成 SMT 后，单链实例每步也要 3–8 分钟，而本规约有意义的行为在 35–120 步之外。'
                '对这类“长时程、小分支”的规约，显式状态的 TLC 明显更合适；Apalache 在这里的实际用处是独立的类型检查。把性质改写成归纳不变量后做一步归纳检查是可行的后续方向，本次未做。'
                '所以 TLC 未跑完的配置（§8）**没有**由 Apalache 补上有界结论。')
N['BOUNDED'] = m02_bounded + '`A05`、`A10`、`A11`（M / A 型并可阻断推进，即 L26 / L29 的冻结场景）与三片下预算 4 的收买运行未跑完（§5.1、§5.5、§8），本检查对它们不下结论。'
N['LIMITS'] = ('运行条件的限制：13:39 收到内存上限（全部 JVM 合计 ≤ 24 GiB，其它工作流需要内存），当时未完成的 `A10`（连同排在其后的 `N03` 大配置、`LAZY_CONFIRM` 后果验证）、'
               '三片预算 4 的 `B05`、活性模式的 `L02 / L03` 与 Apalache 的两次运行被中止，`A11` 未启动；`A05` 此前已为给多片运行让出 CPU 而中止。'
               '这些都列为未闭合，清单在 `lists/F_pending.txt`，可在内存宽裕时原样重跑（按已见的增长速度，单次估计 30–90 分钟、堆 16–20 g；`A10 / A11` 的状态数可能过亿）。')

N['NCH'] = '≤ 4' if ok('M02_ms2_min_all') else '≤ 3'
_done = [(int(v['wall']), k) for k, v in R.items() if v['left'] == 0]
_w, _k = max(_done)
N['LONGEST'] = '`%s`（%d s，%s 个不同状态）' % (_k, _w, format(R[_k]['dist'], ','))
