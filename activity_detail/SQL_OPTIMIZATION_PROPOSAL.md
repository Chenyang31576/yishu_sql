# O2O活动明细表SQL优化方案

> 文档版本：v1.0  
> 创建日期：2026-01-27  
> 目标表：`dm_o2o_activity_detail_da`

---

## 一、项目背景

### 1.1 业务场景

O2O活动明细表（`dm_o2o_activity_detail_da`）是合印数据平台的核心业务表，汇聚了6大O2O平台（美团、饿了么、多点、淘鲜达、京东到家）的活动营销数据，服务于30+品牌方的日常经营分析、活动效果评估、费用核算等核心业务场景。

### 1.2 现有痛点

| 问题类型 | 具体表现 |
|---------|---------|
| **代码规模** | 单体SQL达1558行，逻辑高度耦合 |
| **维护成本** | 任何微小改动都需理解全局逻辑，改动风险大 |
| **调试困难** | 出错时难以定位问题来源（平台？维度表？后处理？） |
| **扩展性差** | 新增平台或品牌规则需要修改多处代码 |
| **测试困难** | 无法单独验证某一环节的正确性 |

### 1.3 优化必要性

- 降低维护成本，提升开发效率
- 实现问题快速定位与修复
- 支持业务灵活扩展
- 便于数据质量监控

---

## 二、现状分析

### 2.1 原始SQL架构

```
┌─────────────────────────────────────────────────────────────────┐
│                    dm_o2o_activity_detail_da.sql                │
│                         (1558行单体SQL)                          │
├─────────────────────────────────────────────────────────────────┤
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │  美团CTE     │  │  饿了么CTE   │  │  多点CTE     │  ...     │
│  │  (含券名称   │  │  (含券名称   │  │  (含券名称   │          │
│  │   券类型     │  │   券类型     │  │   券类型     │          │
│  │   折扣率)    │  │   折扣率)    │  │   折扣率)    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                 │                 │                   │
│         └────────┬────────┴────────┬────────┘                   │
│                  ▼                 ▼                             │
│         ┌───────────────────────────────────┐                   │
│         │        UNION ALL 合并              │                   │
│         └───────────────┬───────────────────┘                   │
│                         ▼                                        │
│         ┌───────────────────────────────────┐                   │
│         │     关联11张维度表 (内层)          │                   │
│         │  - dim_t_datatable_product_info   │                   │
│         │  - dim_t_datatable_vender_type    │                   │
│         │  - dim_t_datatable_city_area      │                   │
│         │  - ...                            │                   │
│         └───────────────┬───────────────────┘                   │
│                         ▼                                        │
│         ┌───────────────────────────────────┐                   │
│         │     关联3张维度表 (外层)           │                   │
│         │  - dim_t_datatable_kefu_gts_list  │                   │
│         │  - dim_t_datatable_sdc_vender_type│                   │
│         │  - ods_upload_excel_product_gts   │                   │
│         └───────────────┬───────────────────┘                   │
│                         ▼                                        │
│         ┌───────────────────────────────────┐                   │
│         │        后处理逻辑                  │                   │
│         │  - 折扣率分级                      │                   │
│         │  - 地域/分支映射                   │                   │
│         │  - GTS系数计算                     │                   │
│         │  - 去重/脏数据检测                 │                   │
│         └───────────────────────────────────┘                   │
└─────────────────────────────────────────────────────────────────┘
```

### 2.2 数据源依赖

**平台源表（6张）：**
| 平台 | 源表 | 说明 |
|-----|------|-----|
| 美团 | `dwd_mt_activity_detail_info_d` | 有券/无券两个分支 |
| 饿了么 | `dwd_ele_activity_detail_info_d` | 单一分支 |
| 多点 | `dwd_dmall_activity_detail_info_d` | 单一分支 |
| 淘鲜达 | `dwd_txd_activity_detail_info_d` | 含平台切换逻辑 |
| 京东到家 | `dwd_jddj_activity_detail_info_d` | 需关联门店编码表 |

**维度表（11张）：**
| 维度表 | 用途 |
|-------|-----|
| `dim_t_datatable_product_info` | 商品信息（UPC映射、品类、RSP等） |
| `dim_t_datatable_vender_type` | 商家类型（非科赴品牌） |
| `dim_t_datatable_vender_type_kefu` | 商家类型（科赴品牌历史） |
| `dim_t_datatable_city_area` | 城市-区域映射 |
| `dim_t_datatable_sdc_vender_type` | 闪电仓商家类型 |
| `dim_t_datatable_kefu_gts_list` | GTS系数 |
| `dim_t_datatable_elm_kefu_coupon_discount_list` | 饿了么/淘鲜达券信息 |
| `dim_t_datatable_coupon_info_coca` | 可口可乐费用归属 |
| `dim_shop_code_info` | 京东到家门店编码 |
| `dim_marketing_brand_id_name` | 品牌ID-名称映射 |
| `ods_upload_excel_product_gts_mon_detail` | 科赴GTS明细 |

---

## 三、优化目标

### 3.1 核心目标
> **数据结果与原版100%一致** —— 这是不可妥协的底线

### 3.2 架构目标
- **分层解耦**：将单体SQL拆分为DWD层 + DM层
- **职责分离**：平台特殊逻辑在DWD层，维度关联和后处理在DM层
- **标准化输出**：DWD层输出统一的38字段结构

### 3.3 工程目标
- **可维护**：修改某平台逻辑只需改对应CTE
- **可测试**：可单独验证DWD层或DM层的正确性
- **可扩展**：新增平台只需新增CTE并加入UNION ALL

---

## 四、架构设计

### 4.1 分层架构总览

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           优化后架构                                     │
├─────────────────────────────────────────────────────────────────────────┤
│                                                                          │
│  ┌────────────────────────────────────────────────────────────────┐     │
│  │                    01层 (DWD层)                                 │     │
│  │              dwd_activity_multi_platform_basic_full_d          │     │
│  │                        (531行)                                  │     │
│  ├────────────────────────────────────────────────────────────────┤     │
│  │  职责：                                                         │     │
│  │  ✓ 6个平台数据抽取与标准化                                      │     │
│  │  ✓ 平台特殊字段映射（activity_gmv计算、sales_volume计算）       │     │
│  │  ✓ 券名称、券类型计算（平台&品牌特殊规则）                      │     │
│  │  ✓ 折扣率计算                                                   │     │
│  │  ✓ 输出统一的38字段结构                                         │     │
│  └────────────────────────────────────────────────────────────────┘     │
│                                    │                                     │
│                                    ▼                                     │
│  ┌────────────────────────────────────────────────────────────────┐     │
│  │                    02层 (DM层)                                  │     │
│  │                 dm_o2o_activity_detail_da                       │     │
│  │                        (364行)                                  │     │
│  ├────────────────────────────────────────────────────────────────┤     │
│  │  职责：                                                         │     │
│  │  ✓ 关联11张维度表（商品、商家、城市等）                         │     │
│  │  ✓ 后处理逻辑（地域映射、折扣率分级、GTS计算）                  │     │
│  │  ✓ 数据质量处理（脏数据检测、GMV去重）                          │     │
│  │  ✓ 输出最终的76字段结构                                         │     │
│  └────────────────────────────────────────────────────────────────┘     │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### 4.2 数据流转关系

```
源表层                    DWD层                         DM层
─────────────────────────────────────────────────────────────────────────
                                                        
dwd_mt_activity   ──┐                                   
                    │     ┌─────────────────────┐      ┌─────────────────┐
dwd_ele_activity  ──┼────▶│  dwd_activity_      │─────▶│  dm_o2o_        │
                    │     │  multi_platform_    │      │  activity_      │
dwd_dmall_activity──┤     │  basic_full_d       │      │  detail_da      │
                    │     │                     │      │                 │
dwd_txd_activity  ──┤     │  (38字段)           │      │  (76字段)       │
                    │     └─────────────────────┘      └─────────────────┘
dwd_jddj_activity ──┘              │                          │
                                   │                          │
                           ┌───────┴───────┐          ┌───────┴───────┐
                           │ 关联维度表:    │          │ 关联维度表:    │
                           │ - coupon_info │          │ - product_info│
                           │ - shop_code   │          │ - vender_type │
                           │ - elm_kefu    │          │ - city_area   │
                           └───────────────┘          │ - gts_list    │
                                                      │ - sdc_vender  │
                                                      └───────────────┘
```

---

## 五、详细方案

### 5.1 01层（DWD层）设计

#### 5.1.1 功能定位

DWD层负责从6个平台源表抽取数据，完成平台特殊逻辑处理，输出统一结构的基础明细数据。

#### 5.1.2 平台CTE拆分策略

| CTE名称 | 源表 | 特殊处理 |
|--------|------|---------|
| `mt_coupon_data` | dwd_mt_activity_detail_info_d | 有券分支，百事食品特殊券名称 |
| `mt_no_coupon_data` | dwd_mt_activity_detail_info_d | 无券分支，关联coupon_info_coca |
| `eleme_data` | dwd_ele_activity_detail_info_d | 关联elm_kefu_coupon_discount_list |
| `duodian_data` | dwd_dmall_activity_detail_info_d | REGEXP_EXTRACT解析券门槛/面额 |
| `taoxianda_data` | dwd_txd_activity_detail_info_d | 平台切换逻辑（圣农→饿了么） |
| `jddj_data` | dwd_jddj_activity_detail_info_d | 关联dim_shop_code_info |

#### 5.1.3 字段标准化规则

**sales_volume 计算规则（按平台）：**
```sql
-- 美团：特定品牌优先用discounted_sales_num
CASE 
    WHEN brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') 
        AND discounted_sales_num IS NOT NULL THEN discounted_sales_num
    WHEN sales_order_num IS NOT NULL THEN sales_order_num
    ELSE 1
END

-- 饿了么/多点/淘鲜达：使用sales_num
COALESCE(sales_num, 1)

-- 京东到家：使用subsidy_num
COALESCE(subsidy_num, 1)
```

**activity_gmv 计算规则（美团平台）：**
```sql
CASE 
    WHEN date < '2025-06-01' THEN
        CASE 
            WHEN settlement_type = '逆向' AND brand IN (特定品牌) 
                THEN original_price * -1 * discounted_sales_num
            WHEN settlement_type = '正向' AND brand IN (特定品牌) 
                THEN original_price * discounted_sales_num
            ...
        END 
    WHEN date >= '2025-06-01' THEN 
        CASE 
            WHEN settlement_type = '逆向' THEN original_price * -1
            WHEN settlement_type = '正向' THEN original_price 
            ELSE original_price  
        END 
END
```

#### 5.1.4 输出字段清单（38字段）

| # | 字段名 | 类型 | 说明 |
|---|-------|------|-----|
| 1 | brand | STRING | 品牌 |
| 2 | platform | STRING | 平台 |
| 3 | order_month | STRING | 账单归属月 |
| 4 | order_date | STRING | 订单日期 |
| 5 | order_id | STRING | 订单号 |
| 6 | order_create_time | STRING | 订单创建时间 |
| 7 | order_finish_time | STRING | 订单完成时间 |
| 8 | order_type | STRING | 订单类型 |
| 9 | activity_type | STRING | 活动类型 |
| 10 | activity_name | STRING | 活动名称 |
| 11 | collect_coupon_name | STRING | 采集券名称 |
| 12 | coupon_threshold | DECIMAL | 券门槛 |
| 13 | coupon_face_value | DECIMAL | 券面额 |
| 14 | channel_name | STRING | 商户名称 |
| 15 | store_name | STRING | 门店名称 |
| 16 | collect_province | STRING | 采集省份 |
| 17 | collect_city | STRING | 采集城市 |
| 18 | collect_upc | STRING | 采集UPC |
| 19 | price | DECIMAL | 商品单价 |
| 20 | sales_volume | BIGINT | 商品数量 |
| 21 | activity_gmv | DECIMAL | 活动GMV |
| 22 | activity_expense | DECIMAL | 活动费用 |
| 23 | coupon_name | STRING | 券名称 |
| 24 | coupon_type | STRING | 券类型 |
| 25 | upc_code | STRING | UPC编码 |
| 26 | coupon_group | STRING | 券分组 |
| 27 | expense_party | STRING | 费用归属方 |
| 28 | expense_group | STRING | 费用分组 |
| 29 | coupon_discount | STRING | 折扣率 |
| 30 | coupon_name_non_coupon | STRING | 非券名称 |
| 31 | collect_product_name | STRING | 采集商品名称 |
| 32 | discounted_sales_num | BIGINT | 优惠销量 |
| 33 | sales_order_num | BIGINT | 订单销量 |
| 34 | activity_attribution | STRING | 活动归属 |
| 35 | settlement_entity | STRING | 结算主体 |
| 36 | create_coupon_type | STRING | 建券类型 |
| 37 | campaign_name | STRING | 活动名称 |
| 38 | rsp | DECIMAL | RSP值 |

---

### 5.2 02层（DM层）设计

#### 5.2.1 功能定位

DM层负责关联维度表、执行后处理逻辑、输出最终的业务宽表。

#### 5.2.2 维度关联策略

**内层关联（5张表）：**

| 维度表 | 别名 | 关联条件 | 取值字段 |
|-------|------|---------|---------|
| dim_t_datatable_product_info | t3 | `brand + upc_code = collect_upc` | upc, product_name, sub_brand, category1/2/3, rsp, size, flavor, product_line等 |
| dim_t_datatable_vender_type (非科赴) | t4 | `brand + platform + channel_name` | vender_name, shop_type, tier1/2/3, shop_type_1 |
| dim_t_datatable_vender_type_kefu (科赴) | vender_kefu | `brand + platform + channel_name + year` | 同t4 |
| dim_t_datatable_city_area | t5 | `brand + collect_city = city` | standard_city, province, area, branch_name等 |
| dim_t_datatable_sdc_vender_type | sdc_vender | `brand + platform + channel_name + order_month` | vender_name, shop_type, tier1/2/3 |

**外层关联（3张表）：**

| 维度表 | 别名 | 关联条件 | 取值字段 |
|-------|------|---------|---------|
| dim_t_datatable_kefu_gts_list | gts | `brand + sub_brand` | gts_coefficient |
| dim_t_datatable_sdc_vender_type | vt | `brand + platform + order_month + collect_city + store_name` | 用于is_sdc判断 |
| ods_upload_excel_product_gts_mon_detail | gts_d | `mon + upc` | product_gts |

#### 5.2.3 后处理逻辑

**1. 折扣率分级（coupon_discount_rate）：**
```sql
-- 科赴品牌：20档（5%~100%）
WHEN brand = '科赴' AND coupon_discount < '1.00' AND coupon_discount >= '0.975' THEN '100%'
WHEN brand = '科赴' AND coupon_discount < '0.975' AND coupon_discount >= '0.925' THEN '95%'
...

-- 其他品牌：5档
WHEN brand != '科赴' AND coupon_discount < '0.6' THEN '6折以下'
WHEN brand != '科赴' AND coupon_discount >= '0.6' AND coupon_discount < '0.7' THEN '6～7折'
...
```

**2. 地域/分支特殊映射（area/branch_name）：**
```sql
-- 太太乐安徽特殊处理
WHEN brand = '太太乐' AND province = '安徽' AND vender_name IN ('华润万家','苏果') THEN '东铪'/'南京'
WHEN brand = '太太乐' AND province = '安徽' AND vender_name IN ('家家悦') THEN '东区'/'烟台'

-- 圣农大润发特殊处理
WHEN brand = '圣农' AND province IN ('广东','广西','云南','贵州','福建','海南') AND vender_name = '大润发' THEN '南部大区'/'广东省区'

-- 科赴NKA/BNM处理
WHEN brand = '科赴' AND tier2 IN ('NKA','BNM') AND shop_type != '闪电仓' THEN tier2
```

**3. GTS计算（gts_activity_gmv）：**
```sql
CASE 
    WHEN brand = '科赴' THEN COALESCE(gts_d.product_gts * sales_volume, 0)
    ELSE activity_gmv * gts.gts_coefficient
END
```

**4. GMV去重（activity_gmv_remove_dup）：**
```sql
CASE 
    WHEN platform = '京东到家' THEN activity_gmv  -- 京东到家不去重
    WHEN activity_gmv = MAX(activity_gmv) OVER (PARTITION BY platform,order_date,order_id,order_type,standard_city,store_name,upc,activity_gmv)
         AND ROW_NUMBER() OVER (...) = 1 THEN activity_gmv
    ELSE 0
END
```

---

## 六、逻辑对照说明

### 6.1 逻辑归属划分原则

| 逻辑类型 | 归属层 | 原因 |
|---------|-------|-----|
| 平台字段映射 | 01层 | 每个平台源表字段名不同 |
| sales_volume计算 | 01层 | 依赖平台特定字段 |
| activity_gmv计算 | 01层 | 美团有日期+订单类型的复杂逻辑 |
| 券名称/券类型计算 | 01层 | 百事食品、科赴、可口可乐各有特殊规则 |
| 折扣率基础计算 | 01层 | 科赴与其他品牌计算公式不同 |
| 维度表关联 | 02层 | 统一关联，避免在每个CTE中重复 |
| 折扣率分级 | 02层 | 基于01层计算结果的二次加工 |
| 地域/分支映射 | 02层 | 依赖维度表关联结果 |
| GTS计算 | 02层 | 依赖维度表的gts_coefficient |
| 脏数据检测/去重 | 02层 | 最终输出前的数据质量处理 |

### 6.2 关联表条件完整对照

| 关联表 | 02文件条件 | 原版条件 | 一致性 |
|-------|-----------|---------|-------|
| t3 (product_info) | `brand + upc_code = collect_upc` | `brand + upc_code = collect_upc` | ✅ |
| t4 (vender_type) | `brand + platform + TRIM(channel_name)` | `brand + platform + TRIM(channel_name)` | ✅ |
| vender_kefu | `brand + platform + channel_name + SUBSTR(ds,1,4)` | `brand + platform + channel_name + SUBSTR(ds,1,4)` | ✅ |
| t5 (city_area) | `brand + collect_city = city` | `brand + city = city` | ⚠️ 字段名不同但语义一致 |
| sdc_vender | `brand + platform + channel_name + order_month` | `brand + platform + channel_name + order_month` | ✅ |
| gts | `brand + sub_brand` | `brand + sub_brand` | ✅ |
| vt | `brand + platform + order_month + collect_city + store_name` | `brand + platform + order_month + collect_city + store_name` | ✅ |
| gts_d | `REPLACE(SUBSTR(ds,1,6),'-','') + upc` | `REPLACE(SUBSTR(ds,1,6),'-','') + upc` | ✅ |

---

## 七、实施与验证

### 7.1 部署步骤

```
步骤1：创建DWD层目标表
────────────────────────────────────────
CREATE TABLE IF NOT EXISTS dwp_dev.dwd_activity_multi_platform_basic_full_d (
    brand STRING,
    platform STRING,
    ...（38个字段）
) PARTITIONED BY (ds STRING);

步骤2：运行01层SQL，写入DWD表
────────────────────────────────────────
执行 01_dwd_activity_multi_platform_basic_full_d.sql
验证数据量是否与各平台源表汇总一致

步骤3：运行02层SQL，写入DM表
────────────────────────────────────────
执行 02_dm_activity_detail_final.sql
验证数据量是否与原版dm_o2o_activity_detail_da一致

步骤4：数据一致性验证
────────────────────────────────────────
执行验证脚本，对比新旧表各维度数据
```

### 7.2 数据验证方案

**验证项1：数据量对比**
```sql
-- 新表
SELECT ds, COUNT(*) AS cnt FROM dwp_dev.dm_o2o_activity_detail_da GROUP BY ds;
-- 原表
SELECT ds, COUNT(*) AS cnt FROM dwp_prd.dm_o2o_activity_detail_da GROUP BY ds;
```

**验证项2：核心指标对比**
```sql
-- 按品牌、平台汇总对比
SELECT brand, platform, 
       SUM(activity_gmv) AS total_gmv,
       SUM(activity_expense) AS total_expense,
       COUNT(DISTINCT order_id) AS order_cnt
FROM 新表/原表
WHERE ds = 'xxx'
GROUP BY brand, platform;
```

**验证项3：抽样明细对比**
```sql
-- 随机抽取1000条记录，逐字段对比
SELECT * FROM 新表 WHERE ds = 'xxx' ORDER BY RAND() LIMIT 1000;
SELECT * FROM 原表 WHERE ds = 'xxx' AND order_id IN (...) ;
```

### 7.3 回滚策略

若发现数据问题：
1. 停止新版SQL调度
2. 恢复原版SQL调度
3. 清理DWD中间表数据
4. 排查问题后重新部署

---

## 八、风险与注意事项

### 8.1 已知风险点

| 风险 | 说明 | 应对措施 |
|-----|------|---------|
| 中间表数据残留 | DWD表可能存在历史脏数据 | 部署前清理目标分区 |
| 环境混淆 | dev/prd表名称相似 | 明确标注表schema |
| 参数依赖 | ${bizdate_start}范围过大 | 确认调度参数配置 |

### 8.2 环境配置

| 环境 | DWD表 | DM表 |
|-----|-------|------|
| 开发环境 | `dwp_dev.dwd_activity_multi_platform_basic_full_d` | `dwp_dev.dm_o2o_activity_detail_da` |
| 生产环境 | `dwp_prd.dwd_activity_multi_platform_basic_full_d` | `dwp_prd.dm_o2o_activity_detail_da` |

### 8.3 参数配置说明

| 参数 | 说明 | 示例值 |
|-----|------|-------|
| `${bdp.system.bizdate}` | 业务日期 | 20260126 |
| `${bizdate_start}` | 数据起始日期 | 与bizdate相同（单日）或更早（回刷） |

---

## 附录

### A. 文件清单

| 文件名 | 说明 | 行数 |
|-------|------|------|
| `01_dwd_activity_multi_platform_basic_full_d.sql` | DWD层SQL | 531行 |
| `02_dm_activity_detail_final.sql` | DM层SQL | 364行 |
| `dm_o2o_activity_detail_da.sql` | 原版SQL（参考） | 1558行 |

### B. 版本历史

| 版本 | 日期 | 修改内容 |
|-----|------|---------|
| v1.0 | 2026-01-27 | 初始版本 |

---

*文档结束*
