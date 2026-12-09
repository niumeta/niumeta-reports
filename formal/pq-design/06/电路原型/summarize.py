# 汇总 logs/ 下的 *_prove_* / *_verify_* 日志
import re,os
os.chdir("〈源机器数据盘〉/logs"); med=lambda x: sorted(x)[len(x)//2]
print("系统 电路 | 1/4/8 线程：墙钟 min/med/max 秒, RSS MiB | 验证秒, 退出码")
for s in ["pk","bb"]:
  for c in "bs1 bs2 bs3bjj passport pp_bs1 pp_bs2 pp_bs3bjj pp_2bs1 p2k p2k_bs1 p2k_bs2 p2k_bs3bjj".split():
    o=[]
    for t in (1,4,8):
      m=[re.search(r"wall=([\d.]+).*rss_kb=(\d+)",open(f"{s}_prove_{c}_t{t}_{i}.log",errors="ignore").read()) for i in (1,2,3)]
      W=[float(x[1]) for x in m]; o.append("%.2f/%.2f/%.2f %d"%(min(W),med(W),max(W),med([int(x[2])//1024 for x in m])))
    x=[open(f"{s}_verify_{c}_{i}.log",errors="ignore").read() for i in (1,2,3)]
    print(s,c,"|"," | ".join(o),"|",med([float(re.search(r"wall=([\d.]+)",y)[1]) for y in x]),"".join(re.search(r"rc=(\d+)",y)[1] for y in x))
