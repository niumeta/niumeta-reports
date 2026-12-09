#!/bin/bash
# 复现入口：把本目录拷为 〈源机器数据盘〉/src，并把上一级的 r255.py、vectors.json 一并拷入 src/，再运行本脚本；随后依次 bench_noir.sh（CS 变量选电路）、seg.sh、neg_noir.sh、neg_noir2.sh、bench_p3.sh、summarize.py。需要 python3 的 blake3 包。
set -e; cd 〈源机器数据盘〉/zkcirc-e1; mkdir -p bin dl logs run crs
cat > env.sh <<'X'
export PATH=〈源机器数据盘〉/bin:$PATH
export CARGO_TARGET_DIR=〈源机器数据盘〉/target RUSTUP_TOOLCHAIN=nightly-2026-03-28
unset RUSTC_WRAPPER
X
. ./env.sh
git clone -q --depth 1 -b v1.0.3 https://github.com/worldfnd/provekit pk            # 00cbd7daba13e6ee1ee05d0b4a096a9ea0427ac4
git clone -q --depth 1 -b v0.10.0 https://github.com/noir-lang/noir-bignum           # 00d4360fbaaae71b1ee7f93f78dfad4eb7e11479
git clone -q https://github.com/noir-lang/sha512; git -C sha512 checkout -q 991e6b5; ln -sfn ../sha512 src/sha512
curl -sSL https://github.com/noir-lang/noir/releases/download/v1.0.0-beta.26/nargo-x86_64-unknown-linux-gnu.tar.gz | tar xz -C bin
curl -sSL https://github.com/AztecProtocol/aztec-packages/releases/download/v5.2.0/barretenberg-amd64-linux.tar.gz | tar xz -C bin
(cd pk && nice -n 19 cargo build --locked --profile release-fast -j 6 -p provekit-cli && cp ../target/release-fast/provekit-cli ../bin/)
(cd src/p3 && python3 mkvec.py && RUSTFLAGS=-Ctarget-cpu=native nice -n 19 cargo build --locked --release -j 4 && cp ../../target/release/blind-air ../../bin/)
(cd src/member && nice -n 19 cargo build --locked --release -j 4 && cp ../../target/release/member ../../bin/)
cd src/noir; P=../../pk/noir-examples/noir-passport-monolithic/complete_age_check; ln -sfn 〈源机器数据盘〉/complete_age_check passport
python3 gen.py bs1 bs1 0; python3 gen.py bs2 bs2 0; python3 gen.py bs2 bs2rfc rfc; python3 gen.py bs2 bs2v2 1; python3 genbjj.py
for s in bs1 bs2 bs3bjj; do cat $s/Prover.toml $P/Prover.toml > pp_$s/Prover.toml; done
(cat bs1/Prover.toml; sed -E 's/^([a-z_]+) = /\1_2 = /' bs1/Prover.toml; cat $P/Prover.toml) > pp_2bs1/Prover.toml
for c in bs1 bs2 bs2rfc bs2v2 bs3bjj passport pp_bs1 pp_bs2 pp_bs3bjj pp_2bs1; do nice nargo execute --program-dir $c; done   # 通过即 B、Z、W 与向量逐字节一致
cp $P/Prover.toml p2k/; for s in bs1 bs2 bs3bjj; do cp pp_$s/Prover.toml p2k_$s/; done; for c in p2k p2k_bs1 p2k_bs2 p2k_bs3bjj; do nice nargo execute --program-dir $c; done   # 较轻基线
