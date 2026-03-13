CREATE DATABASE IF NOT EXISTS dws_credit;
USE dws_credit;
CREATE TABLE IF NOT EXISTS dws_channel_daily (channel STRING, apply_count INT, approved_count INT, rejected_count INT, approval_rate DECIMAL(5,2), disbursement_count INT, disbursement_amount DECIMAL(14,2), unique_users INT) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS dws_contract_daily (contract_no STRING, user_id BIGINT, disbursement_amount DECIMAL(12,2), loan_term INT, total_periods INT, paid_periods INT, overdue_periods INT, pending_periods INT, total_due_amount DECIMAL(14,2), total_paid_amount DECIMAL(14,2), total_overdue_amount DECIMAL(14,2), max_overdue_days INT, contract_status STRING) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;

INSERT OVERWRITE TABLE dws_channel_daily PARTITION(dt='${dt}')
SELECT a.channel, COUNT(DISTINCT a.apply_id), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), SUM(CASE WHEN a.approval_result='REJECTED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT a.apply_id),2), COUNT(DISTINCT d.contract_no), NVL(SUM(d.disbursement_amount),0), COUNT(DISTINCT a.user_id)
FROM dwd_credit.dwd_fact_loan_apply a LEFT JOIN dwd_credit.dwd_fact_loan_disbursement d ON a.apply_id=d.apply_id AND d.dt='${dt}' WHERE a.dt='${dt}' GROUP BY a.channel;

INSERT OVERWRITE TABLE dws_contract_daily PARTITION(dt='${dt}')
SELECT d.contract_no, d.user_id, d.disbursement_amount, d.loan_term, COUNT(r.schedule_id), SUM(CASE WHEN r.status='PAID' THEN 1 ELSE 0 END), SUM(CASE WHEN r.status='OVERDUE' THEN 1 ELSE 0 END), SUM(CASE WHEN r.status='PENDING' THEN 1 ELSE 0 END), SUM(r.due_total), SUM(CASE WHEN r.status='PAID' THEN NVL(r.actual_pay_amount,0) ELSE 0 END), SUM(CASE WHEN r.status='OVERDUE' THEN r.due_total ELSE 0 END), MAX(r.overdue_days), CASE WHEN MAX(r.overdue_days)=0 AND SUM(CASE WHEN r.status='PENDING' THEN 1 ELSE 0 END)=0 THEN 'SETTLED' WHEN MAX(r.overdue_days)=0 THEN 'NORMAL' WHEN MAX(r.overdue_days)<=30 THEN 'M1' WHEN MAX(r.overdue_days)<=60 THEN 'M2' ELSE 'M3+' END
FROM dwd_credit.dwd_fact_loan_disbursement d JOIN dwd_credit.dwd_fact_repayment r ON d.contract_no=r.contract_no AND r.dt='${dt}' WHERE d.dt='${dt}' GROUP BY d.contract_no, d.user_id, d.disbursement_amount, d.loan_term;
