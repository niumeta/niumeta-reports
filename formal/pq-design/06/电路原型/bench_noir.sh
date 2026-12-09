#!/bin/bash
# ProveKit（哈希类）与 Barretenberg UltraHonk（椭圆曲线类）对照；每配置 3 次
cd 〈源机器数据盘〉/zkcirc-e1; . ./env.sh; export CRS_PATH=〈源机器数据盘〉/crs
R=〈源机器数据盘〉/run; LG=〈源机器数据盘〉/logs
CS=${CS:-"bs1 bs2 bs3bjj passport pp_bs1 pp_bs2 pp_bs3bjj"}
for c in $CS; do cd 〈源机器数据盘〉/$c; t=$c; [ $c = passport ] && t=complete_age_check
 [ -f $R/$c.pkp ] || nice -n 19 provekit-cli prepare -p $R/$c.pkp -v $R/$c.pkv > $LG/prep_$c.log 2>&1
 [ -f $R/$c.vk/vk ] || { mkdir -p $R/$c.vk; nice -n 19 bb write_vk -t noir-recursive -b target/$t.json -o $R/$c.vk > $LG/bbvk_$c.log 2>&1; }
 for th in 1 4 8; do cpus=40-$((39+th))
  for i in 1 2 3; do
   RAYON_NUM_THREADS=$th nice -n 19 taskset -c $cpus /usr/bin/time -f "TIMEV wall=%e user=%U rss_kb=%M" provekit-cli prove -p $R/$c.pkp -o $R/$c.np > $LG/pk_prove_${c}_t${th}_$i.log 2>&1
   mkdir -p $R/$c.bb
   HARDWARE_CONCURRENCY=$th nice -n 19 taskset -c $cpus /usr/bin/time -f "TIMEV wall=%e user=%U rss_kb=%M" bb prove -t noir-recursive -b target/$t.json -w target/$t.gz -k $R/$c.vk/vk -o $R/$c.bb > $LG/bb_prove_${c}_t${th}_$i.log 2>&1
  done; done
 for i in 1 2 3; do RAYON_NUM_THREADS=1 taskset -c 40 /usr/bin/time -f "TIMEV wall=%e user=%U rss_kb=%M" provekit-cli verify -v $R/$c.pkv --proof $R/$c.np > $LG/pk_verify_${c}_$i.log 2>&1; echo "rc=$?" >> $LG/pk_verify_${c}_$i.log
 HARDWARE_CONCURRENCY=1 taskset -c 40 /usr/bin/time -f "TIMEV wall=%e user=%U rss_kb=%M" bb verify -t noir-recursive -k $R/$c.vk/vk -p $R/$c.bb/proof -i $R/$c.bb/public_inputs > $LG/bb_verify_${c}_$i.log 2>&1; echo "rc=$?" >> $LG/bb_verify_${c}_$i.log; done
 ls -l $R/$c.np $R/$c.bb/proof
done; uptime; echo ALLDONE
