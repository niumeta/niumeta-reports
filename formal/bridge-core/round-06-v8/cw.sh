#!/bin/bash
# one waiting step for lists 11 / 12 / 13: their runs are stopped after 200 s (queue time)
cd "$(dirname "$0")" && ./capre.sh 200 "^(T8n?o?_v[0-9a-z]+_n129_a[0-9]+_spd4|T8n_v7nb_n129_a65_fine|M8b_|S8q_)" "cap 200 s, queue time" | tail -2
