SET hive.auto.convert.join=true;
SET hive.mapjoin.smalltable.filesize=50000000;
SET hive.optimize.skewjoin=true;
CREATE DATABASE IF NOT EXISTS dwd_credit;
USE dwd_credit;
CREATE TABLE IF NOT EXISTS dwd_user_credit_profile (user_id BIGINT, gender STRING, age INT, age_group STRING, education STRING, province STRING, city STRING, occupation STRING, annual_income DECIMAL(12,2), income_level STRING) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS dwd_fact_loan_apply (apply_id BIGINT, user_id BIGINT, apply_amount DECIMAL(12,2), apply_term INT, loan_purpose STRING, channel STRING, apply_date STRING, apply_hour INT, status STRING, approval_result STRING, approved_amount DECIMAL(12,2), approved_term INT, interest_rate DECIMAL(6,4), reject_reason STRING, risk_level STRING, approval_time STRING, apply_to_approval_minutes INT, is_auto_approval INT) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS dwd_fact_loan_disbursement (disbursement_id BIGINT, apply_id BIGINT, user_id BIGINT, contract_no STRING, disbursement_amount DECIMAL(12,2), disbursement_date STRING, loan_term INT, interest_rate DECIMAL(6,4), repay_method STRING, status STRING, amount_level STRING) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS dwd_fact_repayment (schedule_id BIGINT, contract_no STRING, user_id BIGINT, period INT, due_date STRING, due_principal DECIMAL(12,2), due_interest DECIMAL(12,2), due_total DECIMAL(12,2), actual_pay_date STRING, actual_pay_amount DECIMAL(12,2), status STRING, overdue_days INT, overdue_level STRING, is_first_period INT) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS dwd_fact_transaction (txn_id BIGINT, user_id BIGINT, contract_no STRING, txn_type STRING, txn_amount DECIMAL(12,2), txn_date STRING, txn_hour INT, txn_channel STRING, txn_status STRING, device_id STRING, ip_address STRING, is_large_amount INT, is_night_txn INT) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;

INSERT OVERWRITE TABLE dwd_user_credit_profile PARTITION(dt='${dt}')
SELECT user_id, CASE gender WHEN 1 THEN '男' WHEN 2 THEN '女' ELSE '未知' END, age, CASE WHEN age BETWEEN 18 AND 25 THEN '18-25' WHEN age BETWEEN 26 AND 30 THEN '26-30' WHEN age BETWEEN 31 AND 35 THEN '31-35' WHEN age BETWEEN 36 AND 40 THEN '36-40' WHEN age BETWEEN 41 AND 50 THEN '41-50' ELSE '50+' END, education, province, city, occupation, annual_income, CASE WHEN annual_income<5 THEN '低' WHEN annual_income<15 THEN '中' WHEN annual_income<30 THEN '中高' ELSE '高' END
FROM ods_credit.ods_user_info WHERE dt='${dt}';

INSERT OVERWRITE TABLE dwd_fact_loan_apply PARTITION(dt='${dt}')
SELECT a.apply_id, a.user_id, a.apply_amount, a.apply_term, a.loan_purpose, a.channel, SUBSTR(a.apply_time,1,10), HOUR(a.apply_time), a.status, ar.approval_result, ar.approved_amount, ar.approved_term, ar.interest_rate, ar.reject_reason, ar.risk_level, ar.approval_time, CAST((UNIX_TIMESTAMP(ar.approval_time)-UNIX_TIMESTAMP(a.apply_time))/60 AS INT), CASE WHEN ar.operator_id=0 THEN 1 ELSE 0 END
FROM ods_credit.ods_loan_application a LEFT JOIN ods_credit.ods_approval_record ar ON a.apply_id=ar.apply_id AND ar.dt='${dt}' WHERE a.dt='${dt}';

INSERT OVERWRITE TABLE dwd_fact_loan_disbursement PARTITION(dt='${dt}')
SELECT disbursement_id, apply_id, user_id, contract_no, disbursement_amount, SUBSTR(disbursement_time,1,10), loan_term, interest_rate, repay_method, status, CASE WHEN disbursement_amount<5000 THEN '<5k' WHEN disbursement_amount<20000 THEN '5k-2w' WHEN disbursement_amount<50000 THEN '2w-5w' WHEN disbursement_amount<100000 THEN '5w-10w' ELSE '10w+' END
FROM ods_credit.ods_loan_disbursement WHERE dt='${dt}';

INSERT OVERWRITE TABLE dwd_fact_repayment PARTITION(dt='${dt}')
SELECT schedule_id, contract_no, user_id, period, due_date, due_principal, due_interest, due_total, SUBSTR(actual_pay_time,1,10), actual_pay_amount, status, overdue_days, CASE WHEN overdue_days=0 THEN '正常' WHEN overdue_days<=30 THEN 'M1' WHEN overdue_days<=60 THEN 'M2' ELSE 'M3+' END, CASE WHEN period=1 THEN 1 ELSE 0 END
FROM ods_credit.ods_repayment_schedule WHERE dt='${dt}';

INSERT OVERWRITE TABLE dwd_fact_transaction PARTITION(dt='${dt}')
SELECT txn_id, user_id, contract_no, txn_type, txn_amount, SUBSTR(txn_time,1,10), HOUR(txn_time), txn_channel, txn_status, device_id, ip_address, CASE WHEN txn_amount>50000 THEN 1 ELSE 0 END, CASE WHEN HOUR(txn_time)>=22 OR HOUR(txn_time)<6 THEN 1 ELSE 0 END
FROM ods_credit.ods_transaction_flow WHERE dt='${dt}';
