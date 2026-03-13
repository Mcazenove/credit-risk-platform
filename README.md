# 互联网金融全链路数据仓库与实时风控预警平台

## 架构
## 架构
```
MySQL业务库
  ├── Sqoop/DataX ──→ HDFS → Hive数仓(ODS→DWD→DWS→ADS) → DataGear大屏
  └── Canal(Binlog) → Kafka → Flink实时风控 → DataGear大屏
```

## 技术栈
Hadoop, Hive, Kafka, Flink 1.17, Canal, MySQL 8.0, DolphinScheduler, DataGear, Docker Compose

## 核心指标
- 业务漏斗: 申请→审批通过率(61.25%)→放款转化率(91.10%)
- 逾期率: M1=0.81%, M2=1.16%, M3+=7.80%, 总逾期率9.77%
- 渠道通过率: APP 63.1%, H5 58.9%, 小程序 63.9%, 线下 59.2%
- 实时风控: 单笔大额交易(>5万)秒级检测

## 快速启动
```bash
docker compose up -d                                    # 启动11个容器
docker compose run --rm hive-metastore /opt/hive/bin/schematool -dbType postgres -initSchema
cd mock-data && python3 generate_data.py                # 生成mock数据
docker exec -i mysql mysql -uroot -proot123 < mock_data.sql
bash scripts/sync/data_sync.sh 2025-05-01               # MySQL→ODS
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/dwd/etl_dwd.sql
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/dws/etl_dws.sql
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/ads/etl_ads.sql
docker exec -it flink-jobmanager /opt/flink/bin/sql-client.sh -f flink-risk/realtime_risk.sql
```

## 技术亮点
1. **数据倾斜调优**: null值预处理+热点Key加盐打散+MapJoin, 跑批从2.5h→30min
2. **Canal+Kafka+Flink实时风控**: Binlog→Kafka→Flink canal-json, 风控延迟从T+1→秒级
3. **规范化数仓**: Kimball维度建模, ODS→DWD→DWS→ADS四层分层, SCD拉链表
