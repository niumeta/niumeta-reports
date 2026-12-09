#!/bin/bash
# C.2 #9 (1) again: in list 65 the adversary (5) plus two stolen keys stay below the threshold T(13) = 9, so no stop occurs
# and L13n_theft_noexpel is vacuous.  Here 7 adversary identities + 2 stolen keys reach it (the adversary alone does not).
cd 〈模型目录〉/v13; export TMO=600
L() { n=$1; inv=$2; shift 2; declare -A K=([InheritMode]='"both"' [HMAX]=2 [ReplMay]=TRUE [ShrinkMay]=FALSE [LN]=8 [RUN]=2 [CapOn]=TRUE [AMAX]=7 [DIV]=16 [F0]=4
   [LatchMode]='"v10"' [AdvE]=FALSE [PreConf]='"stop"' [OffMay]=TRUE [TMAX]=18 [ConfMin]='"thr"' [ExpelOn]=TRUE [RepinMay]=TRUE [AB]=7
   [KT]=2 [DVB]=0 [AMB]=0 [PVGate]=TRUE [Exon]='"any"')
  for kv in "$@"; do K[${kv%%=*}]="${kv#*=}"; done; a=(); for k in "${!K[@]}"; do a+=("$k = ${K[$k]}"); done
  MCEXTRA='PNoStop == nstop = 0' ./gen13.sh CoreV13Latch "$n" "$inv" "" "${a[@]}"; }
I=TypeOK,InvConflictStopOnce,InvExpelBudget,InvConflictStopNeedsQuorum,InvNoNewLeverG,InvNoDivergenceExpel,InvAmbigExonerated
L L13p_theft_stop_reachable TypeOK,PNoStop
L L13o_theft_nostop_without_keys TypeOK,PNoStop KT=0
L L13_theft_stop $I
L L13n_theft_stop_noexpel TypeOK,InvConflictStopOnce ExpelOn=FALSE
