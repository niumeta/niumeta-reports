#!/bin/bash
# re-issue of the CoreV7Vault / CoreV7Cold part of lists/06b_boot.sh (stopped by PID): C.3 #19, C.7 #35, #42 #43 #45
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
V() { # V <name> <invs> <props> ExitRule CapRule RampRule RegLie NeverOpen Dims
  ./gen7.sh CoreV7Vault "$1" "TypeOK,$2" "$3" "ExitRule = \"$4\"" "CapRule = \"$5\"" "RampRule = \"$6\"" "RegLie = $7" "KOPEN = 3" "NeverOpen = $8" "Dims = $9"; }
EX='{"live", "fd"}'; EXD='{"live", "fd", "day"}'; CE='{"ceil"}'; RA='{"fd", "ramp"}'
V U7n_v6exit InvNoPreOpenExit "" v6 v7 v7 FALSE FALSE "$EX"
V U7n_v6exit_neveropen_35 ProbeNoExitBefore35 "" v6 v7 v7 FALSE TRUE "$EXD"
V U7n_v6exit_neveropen_49 ProbeNoExitBefore49 "" v6 v7 v7 FALSE TRUE "$EXD"
V U7n_preonly InvNoPreOpenExit "" pre v7 v7 FALSE FALSE "$EX"
V U7n_v6cap InvVaultCeiling "" v7 v6 v7 FALSE FALSE "$CE"
V U7n_v6ramp InvRampFromDeposit "" v7 v7 v6 FALSE FALSE "$RA"
V U7o_reglie InvVaultCeiling "" v7 v7 v7 TRUE FALSE "$CE"
V U7p_exit ProbeNoExit "" v7 v7 v7 FALSE FALSE "$EX"
V U7p_lift ProbeNoLift "" v7 v7 v7 FALSE FALSE "$CE"
V U7_exit InvNoPreOpenExit,InvExitEnabled,InvDepositNeedsOpen "" v7 v7 v7 FALSE FALSE "$EX"
V U7_neveropen InvNoPreOpenExit,InvExitEnabled,InvDepositNeedsOpen,ProbeNoExit "" v7 v7 v7 FALSE TRUE "$EXD"
V U7_ceil InvVaultCeiling,InvDepositNeedsOpen BootLatched v7 v7 v7 FALSE FALSE "$CE"
V U7_ramp InvRampFromDeposit,InvDepositNeedsOpen "" v7 v7 v7 FALSE FALSE "$RA"
CINV=InvColdLiveness,InvColdSafety,InvThirty,InvFoundationNeutral,InvFlags
./gen7.sh CoreV7Cold C7n_draft InvColdLiveness "" "NMIN = 4" "NMAX = 40" 'TMode = "draft"'
./gen7.sh CoreV7Cold C7n_draft_thirty InvThirty "" "NMIN = 20" "NMAX = 20" 'TMode = "draft"'
./gen7.sh CoreV7Cold C7n_half InvColdSafety "" "NMIN = 4" "NMAX = 40" 'TMode = "half"'
./gen7.sh CoreV7Cold C7n_fsign InvFoundationNeutral "" "NMIN = 4" "NMAX = 40" 'TMode = "fsign"'
./gen7.sh CoreV7Cold C7_star $CINV "" "NMIN = 4" "NMAX = 40" 'TMode = "star"'
./gen7.sh CoreV7Cold C7_star97 $CINV "" "NMIN = 41" "NMAX = 97" 'TMode = "star"'
echo "$(date +%H:%M:%S) NOTE lists/06c_vault.sh finished" >> results.log
