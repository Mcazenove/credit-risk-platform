CREATE DATABASE IF NOT EXISTS ads_credit;
USE ads_credit;
CREATE TABLE IF NOT EXISTS ads_loan_funnel_daily (apply_count INT, apply_user_count INT, approved_count INT, rejected_count INT, approval_rate DECIMAL(5,2), first_loan_approval_rate DECIMAL(5,2), disbursement_count INT, disbursement_amount DECIMAL(14,2), approval_to_disb_rate DECIMAL(5,2), avg_approval_minutes INT) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS ads_overdue_analysis (total_contracts INT, normal_contracts INT, m1_contracts INT, m2_contracts INT, m3_plus_contracts INT, m1_rate DECIMAL(5,2), m2_rate DECIMAL(5,2), m3_plus_rate DECIMAL(5,2), total_overdue_rate DECIMAL(5,2)) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;
CREATE TABLE IF NOT EXISTS ads_approval_rate_pivot (dimension_type STRING, dimension_value STRING, apply_count INT, approved_count INT, approval_rate DECIMAL(5,2)) PARTITIONED BY (dt STRING) ROW FORMAT DELIMITED FIELDS TERMINATED BY '	' STORED AS TEXTFILE;

INSERT OVERWRITE TABLE ads_loan_funnel_daily PARTITION(dt='${dt}')
SELECT COUNT(DISTINCT a.apply_id), COUNT(DISTINCT a.user_id), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), SUM(CASE WHEN a.approval_result='REJECTED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT a.apply_id),2), 0, disb.cnt, disb.amt, ROUND(disb.cnt*100.0/NULLIF(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END),0),2), ROUND(AVG(a.apply_to_approval_minutes),0)
FROM dwd_credit.dwd_fact_loan_apply a CROSS JOIN (SELECT COUNT(*) AS cnt, NVL(SUM(disbursement_amount),0) AS amt FROM dwd_credit.dwd_fact_loan_disbursement WHERE dt='${dt}') disb WHERE a.dt='${dt}' GROUP BY disb.cnt, disb.amt;

INSERT OVERWRITE TABLE ads_overdue_analysis PARTITION(dt='${dt}')
SELECT COUNT(DISTINCT contract_no), SUM(CASE WHEN contract_status IN ('NORMAL','SETTLED') THEN 1 ELSE 0 END), SUM(CASE WHEN contract_status='M1' THEN 1 ELSE 0 END), SUM(CASE WHEN contract_status='M2' THEN 1 ELSE 0 END), SUM(CASE WHEN contract_status='M3+' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN contract_status='M1' THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT contract_no),2), ROUND(SUM(CASE WHEN contract_status='M2' THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT contract_no),2), ROUND(SUM(CASE WHEN contract_status='M3+' THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT contract_no),2), ROUND(SUM(CASE WHEN contract_status IN ('M1','M2','M3+') THEN 1 ELSE 0 END)*100.0/COUNT(DISTINCT contract_no),2)
FROM dws_credit.dws_contract_daily WHERE dt='${dt}';

INSERT OVERWRITE TABLE ads_approval_rate_pivot PARTITION(dt='${dt}')
SELECT * FROM (
SELECT 'channel', a.channel, COUNT(1), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(1),2) FROM dwd_credit.dwd_fact_loan_apply a WHERE a.dt='${dt}' GROUP BY a.channel
UNION ALL
SELECT 'age_group', p.age_group, COUNT(1), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(1),2) FROM dwd_credit.dwd_fact_loan_apply a JOIN dwd_credit.dwd_user_credit_profile p ON a.user_id=p.user_id AND p.dt='${dt}' WHERE a.dt='${dt}' GROUP BY p.age_group
UNION ALL
SELECT 'education', p.education, COUNT(1), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(1),2) FROM dwd_credit.dwd_fact_loan_apply a JOIN dwd_credit.dwd_user_credit_profile p ON a.user_id=p.user_id AND p.dt='${dt}' WHERE a.dt='${dt}' GROUP BY p.education
UNION ALL
SELECT 'city', p.city, COUNT(1), SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END), ROUND(SUM(CASE WHEN a.approval_result='APPROVED' THEN 1 ELSE 0 END)*100.0/COUNT(1),2) FROM dwd_credit.dwd_fact_loan_apply a JOIN dwd_credit.dwd_user_credit_profile p ON a.user_id=p.user_id AND p.dt='${dt}' WHERE a.dt='${dt}' GROUP BY p.city
) t;
