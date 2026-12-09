#!/usr/bin/env bash
# §11 / G-MVG-07 — TLC Supervision state-machine model-check runner
# SSoT: Rest-zone Forced Supervision Protocol Spec §11（版本以规范文首为准；SPEC_VERSION 仅为报告元数据）
#
# Purpose:
#   Invoked by CI (supervision-mvg-ci.yml). Non-zero exit on TLC failure
#   blocks release (G-MVG-07).
#
# Dependencies:
#   - Java ≥ 11 (TLC runtime; pinned tools/tla expects ≥ 17)
#   - pinned tools/tla/tla2tools.jar (SHA256SUMS + VERSION; fail-closed)
#     or an explicit TLA_JAR override (must still match tools/tla pins)
#
# Env:
#   TLA_JAR      — path to tla2tools.jar (default: <repo>/tools/tla/tla2tools.jar)
#   TLC_WORKERS  — TLC worker count (default: auto)
#
# Artifact (exit 0):
#   SUP-tla_report.json — TLC result summary in this directory
#   (status, states_generated, distinct_states, invariants_checked)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# adrs -> security -> node -> business-logic -> core-arch -> docs -> repo root
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../../../../../" && pwd)"
TLA_FILE="${SCRIPT_DIR}/SupervisionStateMachine.tla"
CFG_FILE="${SCRIPT_DIR}/SupervisionStateMachine.cfg"
REPORT_FILE="${SCRIPT_DIR}/SUP-tla_report.json"
TLA_JAR="${TLA_JAR:-${REPO_ROOT}/tools/tla/tla2tools.jar}"
TLC_WORKERS="${TLC_WORKERS:-auto}"

SPEC_VERSION="V1.18.63"  # 元数据：2026-10-31 与规范文首对齐；模型未变
SECTION_REF="§11"
MVG_REF="G-MVG-07 / G-32 / §11"

echo "=== §11 Supervision State Machine TLC Model Check (${SPEC_VERSION}) ==="
echo "TLA+ spec : ${TLA_FILE}"
echo "Config    : ${CFG_FILE}"
echo "TLC jar   : ${TLA_JAR}"
echo "Workers   : ${TLC_WORKERS}"
echo ""

if [[ ! -f "${TLA_JAR}" ]]; then
    echo "ERROR: tla2tools.jar not found at ${TLA_JAR}"
    echo "Install with pinned helper (fail-closed SHA pins):"
    echo "  ./tools/tla/install_tla2tools.sh"
    echo "Or set TLA_JAR to an existing verified jar."
    exit 1
fi

# Fail-closed: refuse unpinned / wrong-revision jars before model-check.
VERIFY_JAR="${REPO_ROOT}/tools/tla/verify_tla_jar.sh"
if [[ ! -x "${VERIFY_JAR}" ]]; then
    echo "ERROR: missing pin verifier: ${VERIFY_JAR}"
    exit 1
fi
bash "${VERIFY_JAR}" "${TLA_JAR}"

TMPOUT=$(mktemp 〈临时目录〉)
trap "rm -f ${TMPOUT}" EXIT

START_TS=$(date -u +%s)
EXIT_CODE=0

java -jar "${TLA_JAR}" \
    -config "${CFG_FILE}" \
    -workers "${TLC_WORKERS}" \
    -modelcheck \
    -deadlock \
    "${TLA_FILE}" 2>&1 | tee "${TMPOUT}" || EXIT_CODE=$?

END_TS=$(date -u +%s)
ELAPSED_SEC=$((END_TS - START_TS))

# ── Parse TLC output ────────────────────────────────────────────────────
if grep -q "No error has been found" "${TMPOUT}"; then
    STATUS="PASS"
    STATES_GENERATED=$(grep -oP 'Generated \K[0-9]+' "${TMPOUT}" | head -1 || echo "unknown")
    DISTINCT_STATES=$(grep -oP '[0-9]+ distinct states' "${TMPOUT}" | grep -oP '[0-9]+' | head -1 || echo "unknown")
    VIOLATION="null"
elif grep -q "Invariant .* is violated" "${TMPOUT}"; then
    STATUS="FAIL_INVARIANT"
    VIOLATION=$(grep "Invariant .* is violated" "${TMPOUT}" | head -1 || echo "unknown violation")
    STATES_GENERATED="unknown"
    DISTINCT_STATES="unknown"
elif grep -q "Error:" "${TMPOUT}"; then
    STATUS="FAIL_ERROR"
    VIOLATION=$(grep "Error:" "${TMPOUT}" | head -1 || echo "unknown error")
    STATES_GENERATED="unknown"
    DISTINCT_STATES="unknown"
else
    STATUS="FAIL_UNKNOWN"
    VIOLATION="Unknown TLC exit code ${EXIT_CODE}"
    STATES_GENERATED="unknown"
    DISTINCT_STATES="unknown"
fi

# ── Write SUP-tla_report.json ───────────────────────────────────────────
cat > "${REPORT_FILE}" <<JSON
{
  "spec": "SupervisionStateMachine.tla",
  "config": "SupervisionStateMachine.cfg",
  "spec_version": "${SPEC_VERSION}",
  "section": "${SECTION_REF}",
  "mvg_ref": "${MVG_REF}",
  "status": "${STATUS}",
  "run_ts_utc": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "elapsed_sec": ${ELAPSED_SEC},
  "states_generated": "${STATES_GENERATED}",
  "distinct_states": "${DISTINCT_STATES}",
  "constants": {
    "FLOOR": 24,
    "DA_TIMEOUT": 2,
    "LAG_MIN": 3,
    "CHALLENGE_TICKS": 2
  },
  "invariants_checked": [
    "Inv_NoMisstamp",
    "Inv_NoFinalizeAfterBlackout",
    "Inv_FraudPendingBlocksAdvance",
    "Inv_ConcurrentPendingsDualBlock",
    "Inv_BlackoutBlocksWrite",
    "Inv_ChallengeWindowBeforeAdvance",
    "Inv_RVerifiedFloorBeforeAdvance",
    "Inv_LagBeforeAdvance",
    "Inv_CoverageDegradedBlocksAdvance",
    "SafetyInvariants"
  ],
  "safety_goals": [
    "I1: Inv_NoMisstamp — 误推进 durable_head 不可达",
    "I2: Inv_NoFinalizeAfterBlackout — 黑障后仍 finalize 不可达",
    "I3: Inv_FraudPendingBlocksAdvance — FraudDetectedPending 阻断 finalize（非平凡）",
    "I4: Inv_ConcurrentPendingsDualBlock — FraudDetectedPending ∧ BlackoutPending 并发互斥证明"
  ],
  "new_in_v1_18_2": [
    "fraud_detected_pending 并发布尔标志（§8.2.1 FraudDetectedPending 建模）",
    "RecoverBlackoutActive 转换 T7（§8.5 DA 恢复+治理路径）",
    "Inv_FraudPendingBlocksAdvance（I3）",
    "Inv_ConcurrentPendingsDualBlock（I4）",
    "Inv_CoverageDegradedBlocksAdvance（单独提取）",
    "tick 上界从 12 提升至 14（覆盖并发标志翻转路径）"
  ],
  "violation": ${VIOLATION}
}
JSON

echo ""
echo "=== TLC Result: ${STATUS} (${MVG_REF}) ==="
echo "Report    : ${REPORT_FILE}"
echo "Elapsed   : ${ELAPSED_SEC}s"

if [[ "${STATUS}" != "PASS" ]]; then
    echo ""
    echo "ERROR: TLC model check FAILED — blocking release (G-MVG-07)"
    echo "Violation: ${VIOLATION}"
    exit 1
fi

echo ""
echo "OK: All §11 safety invariants hold."
echo "  I1: 误推进 durable_head — not reachable ✓"
echo "  I2: 黑障后仍 finalize   — not reachable ✓"
echo "  I3: FraudDetectedPending blocks finalize ✓"
echo "  I4: Concurrent FraudDetectedPending ∧ BlackoutPending — mutually exclude DurableHead ✓"
exit 0
