# 信贷业务全链路数据仓库与实时风控预警平台

> 基于 Lambda 架构，覆盖从业务数据采集到风控大屏展示的完整链路。
> Docker Compose 一键拉起 11 个容器，开箱即用。

## 项目架构

┌───────────────────────────────────────────────────────────────────┐
│                        DataGear 可视化大屏                         │
│    ┌──────────┐  ┌──────────┐  ┌───────────┐  ┌──────────────┐   │
│    │ 业务漏斗  │  │ 逾期分析  │  │ 渠道对比   │  │ 实时风控告警  │   │
│    └──────────┘  └──────────┘  └───────────┘  └──────────────┘   │
└──────────────────────┬─────────────────────────┬─────────────────┘
                       │                         │
          ┌────────────▼───────────┐   ┌─────────▼──────────┐
          │    离线数仓 (Hive)      │   │  实时计算 (Flink)   │
          │                        │   │                    │
          │  ┌─────┐  ┌─────────┐  │   │  Kafka 实时流水     │
          │  │ ODS │→│   DWD   │  │   │       │            │
          │  └─────┘  └────┬────┘  │   │  Flink Tumbling    │
          │           ┌────▼────┐  │   │  Window 聚合检测    │
          │           │   DWS   │  │   │       │            │
          │           └────┬────┘  │   │  Apache Doris      │
          │           ┌────▼────┐  │   │  (实时结果)         │
          │           │   ADS   │  │   │                    │
          │           └─────────┘  │   └────────────────────┘
          └────────────────────────┘
                       ▲                         ▲
          ┌────────────┴───────────┐   ┌─────────┴──────────┐
          │   Sqoop / DataX 全量    │   │  Canal Binlog 实时  │
          │   增量数据同步           │   │  变更数据捕获       │
          └────────────┬───────────┘   └─────────┬──────────┘
                       │                         │
                ┌──────▼─────────────────────────▼──────┐
                │          MySQL 业务库                   │
                │  用户表 · 贷款申请 · 还款流水 · 逾期记录  │
                └──────────────────────────────────────┘
```

## 技术栈

| 组件 | 技术 | 用途 |
|------|------|------|
| 数据存储 | Hadoop HDFS + Hive | 离线数仓分层存储与查询 |
| 实时采集 | Canal 1.1.7 | 监听 MySQL Binlog，捕获实时变更 |
| 消息队列 | Kafka | 实时数据流传输 |
| 流计算 | Flink 1.17 (Flink SQL) | 实时风控规则检测 |
| 离线同步 | Sqoop / DataX | MySQL → HDFS 全量/增量同步 |
| 业务库 | MySQL 8.0 | 信贷业务源数据 |
| 任务调度 | DolphinScheduler | DAG 任务编排与定时调度 |
| 可视化 | DataGear | 离线报表 + 实时风控大屏 |
| 容器化 | Docker Compose | 11 容器一键部署 |

## 核心业务指标

基于 mock 数据的全链路计算结果：

| 指标 | 数值 | 说明 |
|------|------|------|
| 审批通过率 | 61.25% | 申请 → 审批环节转化 |
| 放款转化率 | 91.10% | 审批通过 → 实际放款 |
| M1 逾期率 | 0.81% | 逾期 1–30 天 |
| M2 逾期率 | 1.16% | 逾期 31–60 天 |
| M3+ 逾期率 | 7.80% | 逾期 60 天以上 |
| 总逾期率 | 9.77% | 全口径逾期 |
| 实时风控延迟 | 秒级 | 单笔 >5 万交易实时检测 |

## 数仓分层设计
```
┌─────────────────────────────────────────────────────────────┐
│  ADS (应用层)                                                │
│  ads_risk_dashboard: 首贷通过率、各期逾期率、渠道转化率         │
├─────────────────────────────────────────────────────────────┤
│  DWS (汇总层)                                                │
│  dws_user_loan_summary: 用户维度贷款汇总                      │
│  dws_overdue_stats: 逾期统计宽表                              │
├─────────────────────────────────────────────────────────────┤
│  DWD (明细层)                                                │
│  dwd_loan_detail: 贷款明细(清洗+标准化)                       │
│  dwd_repay_detail: 还款明细                                  │
│  dwd_user_credit_profile: 用户信用画像宽表                    │
├─────────────────────────────────────────────────────────────┤
│  ODS (原始层)                                                │
│  ods_user_info / ods_loan_apply / ods_repayment              │
│  1:1 镜像业务库，保留原始数据                                  │
└─────────────────────────────────────────────────────────────┘
```

## 技术亮点

### 1. 数据倾斜调优（跑批 150min → 25min）

用户行为宽表与征信维表 Join 时出现严重数据倾斜，定位到两个根因：

- **null 值聚集**：关联字段大量为空，导致所有 null 被分配到同一个 Reducer
- **热点 Key**：少数高频机构 ID 占比过高

解决方案：null 值随机打散预过滤 + 热点 Key 加盐二次聚合 + MapJoin 小表广播，核心跑批任务从 ~150min 优化至 25min 以内（约 6 倍提升）。

### 2. Canal + Kafka + Flink 实时风控

Canal 监听 MySQL Binlog，实时捕获交易流水变更，经 Kafka 缓冲后由 Flink SQL 通过 Tumbling Window 实现大额异常交易的秒级聚合检测，风控响应延迟从 T+1 缩短至秒级。

### 3. 规范化数仓建设

基于 Kimball 维度建模，围绕信贷核心链路（申请 → 审批 → 放款 → 还款 → 逾期）构建用户信用画像宽表与业务漏斗模型。ODS → DWD → DWS → ADS 四层分层，支持 SCD 缓慢变化维处理策略与拉链表设计。

## 快速启动

### 环境要求

- Docker & Docker Compose
- Python 3.8+（生成 mock 数据）
- 建议内存 ≥ 8GB

### 一键部署
```bash
# 1. 克隆项目
git clone https://github.com/Mcazenove/credit-risk-platform.git
cd credit-risk-platform

# 2. 启动所有容器（Hadoop + Hive + MySQL + Kafka + Flink + Canal）
docker compose up -d

# 3. 初始化 Hive Metastore
docker compose run --rm hive-metastore \
  /opt/hive/bin/schematool -dbType postgres -initSchema

# 4. 生成 mock 业务数据
cd mock-data && python3 generate_data.py
docker exec -i mysql mysql -uroot -proot123 < mock_data.sql

# 5. 离线链路：MySQL → ODS → DWD → DWS → ADS
bash scripts/sync/data_sync.sh 2025-05-01
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/dwd/etl_dwd.sql
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/dws/etl_dws.sql
docker exec -i hive-server hive -hivevar dt=2025-05-01 -f sql/ads/etl_ads.sql

# 6. 实时链路：启动 Flink 风控任务
docker exec -it flink-jobmanager \
  /opt/flink/bin/sql-client.sh -f flink-risk/realtime_risk.sql
```

## 目录结构
```
credit-risk-platform/
├── docker-compose.yml                # 11 容器编排
├── hadoop.env                        # Hadoop 环境变量
├── README.md
│
├── config/
│   └── hadoop.env                    # Hadoop 配置
│
├── sql/
│   ├── mysql/
│   │   └── init_tables.sql           # 业务库建表 DDL
│   ├── ods/
│   │   └── create_ods.sql            # ODS 层建表
│   ├── dwd/
│   │   └── etl_dwd.sql              # DWD 层 ETL
│   ├── dws/
│   │   └── etl_dws.sql              # DWS 层聚合
│   └── ads/
│       └── etl_ads.sql              # ADS 层应用指标
│
├── flink-risk/
│   └── realtime_risk.sql             # Flink SQL 实时风控规则
│
├── scripts/
│   ├── sync/
│   │   └── data_sync.sh             # MySQL → ODS 数据同步
│   ├── scheduler/
│   │   └── dolphin_dag.json          # DolphinScheduler DAG 配置
│   └── quality/
│       └── data_quality_check.sh     # 数据质量校验脚本
│
├── mock-data/
│   └── generate_data.py              # Mock 业务数据生成器
│
└── docs/
    └── dashboard.md                  # DataGear 看板配置文档
```

## 配套项目

| 项目 | 说明 | 链接 |
|------|------|------|
| **本项目** | 离线数仓 + 实时风控 | 当前仓库 |
| 数据质量监控 | 血缘追踪 + 质量规则引擎 + 告警 | [data-quality-platform](https://github.com/Mcazenove/data-quality-platform) |

## 作者

米嘉诚 | [302891218@qq.com](mailto:302891218@qq.com)
