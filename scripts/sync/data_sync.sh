#!/bin/bash
set -e
DT=${1:-$(date -d '-1 day' +%Y-%m-%d)}
TABLES="user_info loan_application approval_record loan_disbursement repayment_schedule transaction_flow"
echo "===== Data Sync | dt=${DT} ====="
for table in ${TABLES}; do
    docker exec mysql mysql -uroot -proot123 -N -B credit_biz -e "SELECT * FROM ${table};" > /tmp/${table}.tsv 2>/dev/null
    docker cp /tmp/${table}.tsv hive-server:/tmp/${table}.tsv
    docker exec -i hive-server hive -S -e "USE ods_credit; LOAD DATA LOCAL INPATH '/tmp/${table}.tsv' OVERWRITE INTO TABLE ods_${table} PARTITION(dt='${DT}');" 2>/dev/null
    echo "  done: ods_${table}"
done
echo "===== Sync complete ====="
