#!/bin/bash
# C.2 #9: expulsion in the three non-malicious cases (4.6.7.7 v13; R12-M3; D3 v15 GBC-31).  CoreV13Latch.
cd 〈模型目录〉/v13; export TMO=600
L() { n=$1; inv=$2; shift 2; declare -A K=([InheritMode]='"both"' [HMAX]=4 [ReplMay]=TRUE [ShrinkMay]=FALSE [LN]=8 [RUN]=2 [CapOn]=TRUE [AMAX]=5 [DIV]=16 [F0]=4
   [LatchMode]='"v10"' [AdvE]=FALSE [PreConf]='"stop"' [OffMay]=TRUE [TMAX]=14 [ConfMin]='"thr"' [ExpelOn]=TRUE [RepinMay]=TRUE [AB]=9
   [KT]=0 [DVB]=0 [AMB]=0 [PVGate]=TRUE [Exon]='"any"')
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  ./gen13.sh CoreV13Latch "$n" "$inv" "" "${a[@]}"; }
N='KT=0 DVB=0 AMB=0 PVGate=TRUE Exon="any"'
I=TypeOK,InvConflictStopOnce,InvExpelBudget,InvConflictStopNeedsQuorum,InvNoNewLeverG,InvNoDivergenceExpel,InvAmbigExonerated
# regression: KT = DVB = AMB = 0 = CoreV12Latch (state counts of TLA-10 L12_latch_base 1 502 and L12_expel_once_ab9)
./rg13.sh L12_latch_base L13r_latch_base CoreV13Latch CoreV12Latch $N
./rg13.sh L12_expel_once_ab9 L13r_expel_once_ab9 CoreV13Latch CoreV12Latch $N
./rg13.sh L12_expel_once_ab18 L13r_expel_once_ab18 CoreV13Latch CoreV12Latch $N
./rg13.sh L12n_noexpel_restop L13rn_noexpel_restop CoreV13Latch CoreV12Latch $N
# (1) stolen recheck keys sign the adversary's digest
L L13p_theft_expel_reachable TypeOK,ProbeNoTheftExpel KT=2
L L13_theft $I KT=2
L L13n_theft_noexpel TypeOK,InvConflictStopOnce KT=2 ExpelOn=FALSE
# (2) an accepted version diverges: without the PV differential gate the whole batch is expelled and - at the threshold -
#     stops the bridge with honest identities only; with the gate neither is reachable
L L13n_div_nogate TypeOK,InvNoDivergenceExpel DVB=9 PVGate=FALSE HMAX=9 AMAX=0 AB=0
L L13p_div_nogate_honest_stop TypeOK,ProbeNoHonestStop DVB=9 PVGate=FALSE HMAX=9 AMAX=0 AB=0
L L13_div_nogate_once TypeOK,InvConflictStopOnce,InvExpelBudget DVB=9 PVGate=FALSE HMAX=9 AMAX=0 AB=0
L L13_div_gate $I DVB=9 PVGate=TRUE HMAX=9 AMAX=0 AB=0
# (3) ambiguous stamp: exoneration by anybody (v13) / by the accused only (who may be offline in the response window)
L L13_ambig_any $I AMB=2
L L13n_ambig_self TypeOK,InvAmbigExonerated AMB=2 'Exon="self"'
# all three together, v13 text (gate on, anybody may exonerate)
L L13_all $I KT=2 DVB=4 AMB=2
L L13_all_nogate TypeOK,InvConflictStopOnce,InvExpelBudget,InvAmbigExonerated KT=2 DVB=4 AMB=2 PVGate=FALSE
