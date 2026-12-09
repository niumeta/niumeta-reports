#!/bin/bash
# C.5 (observation): feature 253 "parent header unknown => abstain" after a mass cold restart.  Module CoreV16Abst (an
# abstraction, not the consensus protocol): what the rule costs block production, and what it prevents.
cd 〈模型目录〉/v16; export TMO=300
G() { n=$1; inv=$2; shift 2; ./gen16.sh CoreV16Abst $n $inv "" "$@"; }
B9='N = 9' ; T9='T = 7'
# old rule: a back block is finalised once (seats without the record + Byzantine) >= T
G A16n_old_back TypeOK,InvNoBackFinal "$B9" "$T9" 'BYZ = 2' 'F253 = FALSE' 'FMIN = 1' 'FMAX = 3' 'Src = TRUE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4, 5, 6, 7}'
G A16o_old_back_klack4 TypeOK,InvNoBackFinal "$B9" "$T9" 'BYZ = 2' 'F253 = FALSE' 'FMIN = 1' 'FMAX = 3' 'Src = TRUE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4}'
G A16o_old_back_byz0 TypeOK,InvNoBackFinal "$B9" "$T9" 'BYZ = 0' 'F253 = FALSE' 'FMIN = 1' 'FMAX = 3' 'Src = TRUE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9}'
# feature 253: never; block production waits for the fetch
for fm in 1 3 5; do
  MCEXTRA="PLive == r >= $((fm + 9 + 1)) => fin # \"none\"" G A16_f253_fmax$fm TypeOK,InvNoBackFinal,PLive,TrackAbst "$B9" "$T9" 'BYZ = 2' 'F253 = TRUE' 'FMIN = 1' "FMAX = $fm" 'Src = TRUE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4, 5, 6, 7}'
done
MCEXTRA='PLive == r >= 30 => fin # "none"' G A16n_f253_nosrc TypeOK,PLive "$B9" "$T9" 'BYZ = 2' 'F253 = TRUE' 'FMIN = 1' 'FMAX = 3' 'Src = FALSE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4, 5, 6, 7}'
MCEXTRA='PLive == r >= 30 => fin # "none"' G A16_f253_nosrc_klack0 TypeOK,InvNoBackFinal,PLive,TrackAbst "$B9" "$T9" 'BYZ = 2' 'F253 = TRUE' 'FMIN = 1' 'FMAX = 3' 'Src = FALSE' 'RMAX = 30' 'KLACK = {0}'
# old rule, liveness reference (no abstention): the first round with a honest proposer finalises
G A16o_old_live TypeOK,TrackAbst "$B9" "$T9" 'BYZ = 2' 'F253 = FALSE' 'FMIN = 1' 'FMAX = 3' 'Src = TRUE' 'RMAX = 30' 'KLACK = {0, 1, 2, 3, 4, 5, 6, 7}'
