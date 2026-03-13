#!/bin/bash
set -e
DT=${1:-$(date -d '-1 day' +%Y-%m-%d)}
FAIL=0
echo "===== Data Quality Check | ${DT} ====="
for tbl in ods_credit.ods_user_info ods_credit.ods_loan_application dwd_credit.dwd_fact_loan_apply ads_credit.ads_overdue_analysis; do
    CNT=$(docker exec -i hive-server hive -S -e "SELECT COUNT(1) FROM ${tbl} WHERE dt='${DT}';" 2>/dev/null | tr -d '[:space:]')
    if [ "${CNT}" -gt 0 ] 2>/dev/null; then echo "  OK ${tbl}: ${CNT}"; else echo "  FAIL ${tbl}: ${CNT}"; FAIL=$((FAIL+1)); fi
done
exit ${FAIL}
