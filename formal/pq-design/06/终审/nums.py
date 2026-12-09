from math import comb
# 一、历任累计：12 槽、每年每槽换人率 t、每名持有者（彼此独立）最终愿意合谋或失窃的概率 p，Y 年后同一旧版本凑齐 7 槽
def P(t,p,Y):
    k=1+t*Y; q=1-(1-p)**k
    return sum(comb(12,i)*q**i*(1-q)**(12-i) for i in range(7,13))
print("年换人率 / 个体失守概率 / 10、20、30 年凑齐 7 槽的概率")
for t in (.05,.1,.2):
    for p in (.05,.1,.2): print(f"{t:.0%} {p:.0%}  "+"  ".join(f"{P(t,p,Y):.2%}" for Y in (10,20,30)))
# 二、分桶键字典：一国 18–100 岁 × 2 性别
n=round(82*365.25*2); s=-(-n//5)
print("一国分桶输入数",n,"所需会话(每会话5次)",s)
for cap in (16,80,560): print(f"上限 {cap}/纪元：{s/cap:.0f} 个纪元；顺序证件号 1e7 个需 {1e7/5/cap:.0f} 个纪元")
