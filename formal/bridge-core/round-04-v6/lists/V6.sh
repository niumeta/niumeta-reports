#!/bin/bash
# C.2: veto / voidVeto isomorphism of J-1 (CoreV6VetoWd) and the capacity lemma under the candidate fix (CoreV6VetoCap)
cd "$(dirname "$0")/.."
v() { # v <tag> <N> <T> <MAJ> <A> <HV> <Rule> <VL> <invs> [Fine]
  ./gen6.sh CoreV6VetoWd "V6_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = 3" "Fine = ${10:-FALSE}"; }
ALL=TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay
# #6 current contract, D1 n = 129: which (HV, A) let anyone cancel an honest action after the reason went
for hv in 44 64 65 86; do for a in 0 1 20 21 43 44 64; do [ $((hv + a)) -le 129 ] && v "" 129 44 65 $a $hv CUR 1 $ALL; done; done
# #7 candidate fix
for hv in 44 64 65 86; do for a in 0 1 20 21 43 44 64; do [ $((hv + a)) -le 129 ] && v "" 129 44 65 $a $hv WD 1 $ALL; done; done
for a in 21 44 64; do v _fine 129 44 65 $a 44 WD 1 $ALL TRUE; done
v _weak 129 44 65 44 44 WD 1 TypeOK,InvVetoBrakeW TRUE
# #7 (c): lastVoidAt written by the withdrawal: mutant without it; and the latest execution with / without the branch
v "" 129 44 65 44 44 WD_NOLV 1 TypeOK,InvVoidDelay
v "" 129 44 65 0 44 WD_NOLV 1 TypeOK,InvVoidDelay
for rule in CUR WD; do for a in 0 44 64; do v _delay 129 44 65 $a 44 $rule 1 TypeOK,InvVoidDelay; done; done
v _reach 129 44 65 44 44 WD 1 TypeOK,InvNoExec
v _reach 129 44 65 44 86 WD 1 TypeOK,InvNoCancel
# D2 sizes
for cfg in "21 8 11" "59 20 30" "257 86 129" "385 129 193"; do set -- $cfg
  v "" $1 $2 $3 $(( $3 - $2 )) $2 CUR 1 $ALL; v "" $1 $2 $3 $(( $3 - $2 - 1 )) $2 CUR 1 $ALL
  for a in 0 $(( $3 - $2 )) $(( $3 - 1 )); do v "" $1 $2 $3 $a $2 WD 1 $ALL; done
done
# #8 capacity lemma with "any valid cell may disappear at any time"
LANE=small ./gen6.sh CoreV6VetoCap C8_veto6_lag26_re47_wd InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
LANE=small ./gen6.sh CoreV6VetoCap C8n_veto5_lag26_re47_wd InvCap "" "Slots = 5" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
LANE=small ./gen6.sh CoreV6VetoCap C8r_veto6_lag26_re47 InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = FALSE"
