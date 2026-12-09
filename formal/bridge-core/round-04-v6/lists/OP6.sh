#!/bin/bash
# C.3 #11 / #12 / #19: opening latch (CoreV6Open)
cd "$(dirname "$0")/.."
o() { ./gen6.sh CoreV6Open "$1" "$2" "$3" "K_OPEN = 7" "Mut = $4"; }
o O11_v6 InvNoOneWay,InvDegradedDeposit,InvDegradedPay OpenMonotone,OpenDeterministic "{}"
o O11x_reach InvNeverOpen "" "{}"
o O11n_twobits InvNoOneWay "" '{"TWOBITS"}'
o O12n_govset "" OpenDeterministic '{"GOVSET"}'
o O19n_degpay InvDegradedPay "" '{"DEGPAY"}'
o O19n_degclose "" OpenMonotone '{"DEGCLOSE"}'
