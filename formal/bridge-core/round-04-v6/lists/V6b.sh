#!/bin/bash
# C.2 (trimmed re-plan of lists/V6.sh: the WD grid costs about 140 s per run on 4 workers; runs that already have a result
# line are skipped by gen6.sh)
cd "$(dirname "$0")/.."
v() { # v <tag> <N> <T> <MAJ> <A> <HV> <Rule> <VL> <invs> [Fine]
  ./gen6.sh CoreV6VetoWd "V6_${7}_n${2}_a${5}_hv${6}_vl${8}$1" "$9" "" "N = $2" "T_STOP = $3" "MAJ = $4" "A = $5" "HV = $6" "Rule = \"$7\"" "VL = $8" "RelD = 3" "Fine = ${10:-FALSE}"; }
ALL=TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay
# #7 candidate fix on the (HV, A) pairs that violate under the current contract
v "" 129 44 65 44 44 WD 1 $ALL
v "" 129 44 65 64 44 WD 1 $ALL
v "" 129 44 65 0 65 WD 1 $ALL
v "" 129 44 65 64 65 WD 1 $ALL
v "" 129 44 65 1 64 WD 1 $ALL
v "" 129 44 65 0 86 WD 1 $ALL
v "" 129 44 65 43 86 WD 1 $ALL
# #7 (c): mutant without lastVoidAt; reachability; latest execution under CUR with an attacker quorum (NEWDELAY)
v "" 129 44 65 44 44 WD_NOLV 1 TypeOK,InvVoidDelay
v _reach 129 44 65 44 44 WD 1 TypeOK,InvNoExec
v _reach 129 44 65 44 86 WD 1 TypeOK,InvNoCancel
v _delay 129 44 65 44 44 CUR 1 TypeOK,InvVoidDelay
v _delay 129 44 65 64 44 CUR 1 TypeOK,InvVoidDelay
# D2 sizes: n = 21 (8, 11) and n = 385 (129, 193)
for cfg in "21 8 11" "385 129 193"; do set -- $cfg
  v "" $1 $2 $3 $(( $3 - $2 )) $2 CUR 1 $ALL; v "" $1 $2 $3 $(( $3 - $2 - 1 )) $2 CUR 1 $ALL
  for a in $(( $3 - $2 )) $(( $3 - 1 )); do v "" $1 $2 $3 $a $2 WD 1 $ALL; done
done
# fine-grained joins / leaves (capped) and the weak-brake observation
TMO=420 v _fine 129 44 65 44 44 WD 1 $ALL TRUE
TMO=300 v _weak 129 44 65 44 44 WD 1 TypeOK,InvVetoBrakeW TRUE
# #8 capacity lemma with "any valid cell may disappear at any time"
./gen6.sh CoreV6VetoCap C8_veto6_lag26_re47_wd InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
./gen6.sh CoreV6VetoCap C8n_veto5_lag26_re47_wd InvCap "" "Slots = 5" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
./gen6.sh CoreV6VetoCap C8r_veto6_lag26_re47 InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = FALSE"
