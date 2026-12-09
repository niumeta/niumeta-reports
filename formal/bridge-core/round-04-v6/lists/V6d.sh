#!/bin/bash
# C.2 re-runs: capacity model (CoreV6VetoCap lacked EXTENDS TLC) and the fine-grained candidate run (honest vetoers leave together)
cd "$(dirname "$0")/.."; export LANE=big TMO=600 FORCE=1
until grep -q 'GEN CoreV6VetoCap C8r_veto6_lag26_re47 ' results.log; do sleep 5; done
./gen6.sh CoreV6VetoCap C8_veto6_lag26_re47_wd InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
./gen6.sh CoreV6VetoCap C8n_veto5_lag26_re47_wd InvCap "" "Slots = 5" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = TRUE"
./gen6.sh CoreV6VetoCap C8r_veto6_lag26_re47 InvCap "" "Slots = 6" "VoSlots = 5" "MaxProofLag = 26" "ReanchorAt = 47" "VIM = 26" "AgedIss = 47" "VCM = 1" "WithStops = FALSE" "WithVetoes = TRUE" "WdOn = FALSE"
for a in 44 64; do ./gen6.sh CoreV6VetoWd V6_WD_n129_a${a}_hv44_vl1_fine TypeOK,InvVetoRelease,InvVetoBrake,InvVoidDelay "" "N = 129" "T_STOP = 44" "MAJ = 65" "A = $a" "HV = 44" 'Rule = "WD"' "VL = 1" "RelD = 3" "Fine = TRUE"; done
