-- Flink SQL: Canal+Kafka -> realtime risk detection
CREATE TABLE canal_transaction (
    txn_id BIGINT, user_id BIGINT, txn_type STRING, txn_amount DECIMAL(12,2),
    txn_time STRING, txn_channel STRING, txn_status STRING,
    device_id STRING, ip_address STRING, contract_no STRING
) WITH (
    'connector' = 'kafka', 'topic' = 'credit_binlog',
    'properties.bootstrap.servers' = 'kafka:9092',
    'properties.group.id' = 'flink_risk_v4',
    'scan.startup.mode' = 'latest-offset', 'format' = 'canal-json'
);

CREATE TABLE risk_alerts (
    alert_time TIMESTAMP(3), rule_id STRING, rule_name STRING,
    user_id BIGINT, risk_level STRING, detail STRING
) WITH ('connector' = 'print');

INSERT INTO risk_alerts
SELECT CURRENT_TIMESTAMP, 'RULE_001', 'LargeAmountAlert', user_id, 'HIGH',
    CONCAT('user=', CAST(user_id AS STRING), ' amount=', CAST(txn_amount AS STRING))
FROM canal_transaction WHERE txn_amount > 50000;
