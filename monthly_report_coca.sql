-- ********************************************************************--
-- author:陈扬
-- create time:2026-01-12 15:38:38
-- ********************************************************************--
-- ********************************************************************--
-- author:lucy
-- create time:2026-01-08 16:44:28
-- ********************************************************************--
-- 整体分析
WITH date_ranges AS (
  SELECT 
    '${本周开始日期}' AS current_start,
    '${本周结束日期}' AS current_end,
    '${上周开始日期}' AS last_start,
    '${上周结束日期}' AS last_end,
    '${基期开始日期}' AS jiqi_start,
    '${基期结束日期}' AS jiqi_end
),
daily_data AS (
  SELECT 
    ds,
    area,
    msl_tag_group,
    province_name,
    city_name,
    vender_name,
    store_id,
    store_name,
    store_address,
    select_tag_group_name,
    upc,
    is_create,
    is_exist,
    is_quantity,
    is_online,
    is_sold,
    CASE WHEN is_online = 1 and onsale_proportion_rate IS NULL THEN 1 ELSE 0 END AS 门店是否闭店,
    CASE 
      WHEN ds BETWEEN (SELECT current_start FROM date_ranges) AND (SELECT current_end FROM date_ranges) THEN 'current'
      WHEN ds BETWEEN (SELECT last_start FROM date_ranges) AND (SELECT last_end FROM date_ranges) THEN 'last'
      WHEN ds BETWEEN (SELECT jiqi_start FROM date_ranges) AND (SELECT jiqi_end FROM date_ranges) THEN 'jiqi'
    END AS period
  FROM dwp_prd.dws_supply_shining_store_upc_summary_inc_d
    -- FROM dwp_dev.dws_supply_shining_store_upc_summary_inc_d
  WHERE (
      (ds BETWEEN (SELECT current_start FROM date_ranges) AND (SELECT current_end FROM date_ranges)) OR
      (ds BETWEEN (SELECT last_start FROM date_ranges) AND (SELECT last_end FROM date_ranges)) OR 
      (ds BETWEEN (SELECT jiqi_start FROM date_ranges) AND (SELECT jiqi_end FROM date_ranges))
    )
    -- AND collect_vender_name != 0
    AND is_mand_sales = 1
    AND brand_md5 = '34914f0c0520583b593fef41034f66ee'
    AND msl_tag LIKE '%选一'
    AND platform = '美团'
),
daily_indicators AS (
  SELECT 
    period,
    area,
    province_name,
    city_name,
    vender_name,
    store_id,
    store_name,
    store_address,
    select_tag_group_name,
    ds,
    upc,
    CASE WHEN is_create = 1 THEN 1 ELSE 0 END AS create_indicator,
    CASE WHEN is_create = 1 AND is_exist = 1 THEN 1 ELSE 0 END AS exist_indicator,
    CASE WHEN is_online = 1 THEN 1 ELSE 0 END AS online_indicator,
    CASE WHEN is_create = 1 AND is_exist = 1 and is_quantity = 0 and has_zaixian = 0 THEN 1 ELSE 0 END AS quantity_indicator,
    CASE WHEN is_sold = 1 THEN 1 ELSE 0 END AS sold_indicator
  FROM (
      SELECT 
        period,
        area,
        province_name,
        city_name,
        vender_name,
        store_id,
        store_name,
        store_address,
        select_tag_group_name,
        is_create,
        is_exist,
        is_online,
        is_sold,
        is_quantity,
        ds,
        upc,
        max(CASE WHEN is_online = 1 THEN 1 ELSE 0 END) OVER (PARTITION BY ds, store_id, msl_tag_group) AS has_zaixian
    FROM daily_data
    GROUP BY 
        period,
        area,
        province_name,
        city_name,
        vender_name,
        store_id,
        store_name,
        store_address,
        select_tag_group_name,
        is_create,
        is_exist,
        is_sold,
        is_quantity,
        is_online,
        ds,
        upc,
        msl_tag_group
  )
),
-- 按天聚合，计算每天每个门店的M选N指标
daily_store_indicators AS (
  SELECT 
    period,
    area,
    province_name,
    city_name,
    vender_name,
    store_id,
    MAX(store_name) AS store_name,  
    MAX(store_address) AS store_address,
    select_tag_group_name,
    ds,
    -- 对于M选N，只要有一个SKU满足条件，就认为当天满足条件
    MAX(create_indicator) AS daily_create_indicator,
    MAX(exist_indicator) AS daily_exist_indicator,
    MAX(online_indicator) AS daily_online_indicator,
    MAX(quantity_indicator) AS daily_quantity_indicator,
    MAX(sold_indicator) AS daily_sold_indicator
  FROM daily_indicators
  GROUP BY 
    period,
    area,
    province_name,
    city_name,
    vender_name,
    store_id,
    store_name,
    store_address,
    select_tag_group_name,
    ds
),
upc_summary AS (
  SELECT 
    period,
    max(area) AS area,
    MAX(province_name) AS province_name,
    MAX(city_name) AS city_name,
    MAX(vender_name) AS vender_name,
    store_id,
    MAX(store_name) AS store_name,  
    MAX(store_address) AS store_address,
    select_tag_group_name,

    -- 计算每个门店在周期内满足条件的天数
    SUM(daily_create_indicator) AS SKU建品天数,
    SUM(daily_exist_indicator) AS SKU上架天数,
    SUM(daily_online_indicator) AS SKU在线天数,
    SUM(daily_quantity_indicator) AS SKU售罄天数,
    SUM(daily_sold_indicator) AS SKU动销天数
  FROM daily_store_indicators
  GROUP BY
    period
    ,store_id
    ,select_tag_group_name
),
city_mapping AS (
  SELECT DISTINCT city_all, ou
  FROM dwp_prd.tmp_lzh_mt_kekoukele_ou
),
combined_data AS (
  SELECT 
    g.*,
    b.ou,
    -- CONCAT(g.area, '|', b.ou, '|', g.vender_name, '|', g.store_id, '|', g.store_name, '|', g.store_address) AS store_key
    CONCAT(g.store_id) AS store_key
  FROM upc_summary g
  LEFT JOIN city_mapping b ON g.city_name = b.city_all
)
SELECT 
  COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) AS 监测门店数,
  COUNT(DISTINCT CASE WHEN period = 'current' AND SKU动销天数 > 0 THEN store_key END) AS 动销门店数,
  
  -- 当前期指标
  SUM(CASE WHEN period = 'jiqi' THEN SKU在线天数 END) AS 8月sku在线数,
  COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) as 8月门店数,

  SUM(CASE WHEN period = 'current' THEN SKU在线天数 END) AS 10月sku在线数,
  COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) as 10月门店数,

  SUM(CASE WHEN period = 'last' THEN SKU在线天数 END) AS 9月sku在线数,
  COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) as 9月门店数,

  SUM(CASE WHEN period = 'current' THEN SKU在线天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) AS SKU在线率,
  SUM(CASE WHEN period = 'current' THEN SKU在线天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'jiqi' THEN SKU在线天数 END) / (COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) * 26 * 31) AS 基期SKU在线率,
  SUM(CASE WHEN period = 'current' THEN SKU在线天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'last' THEN SKU在线天数 END) / (COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) * 26 * 30) AS SKU在线率周环比,

  SUM(CASE WHEN period = 'current' THEN SKU建品天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) AS SKU建品率,
  SUM(CASE WHEN period = 'current' THEN SKU建品天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'jiqi' THEN SKU建品天数 END) / (COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) * 26 * 31) AS 基期SKU建品率,
  SUM(CASE WHEN period = 'current' THEN SKU建品天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'last' THEN SKU建品天数 END) / (COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) * 26 * 30) AS SKU建品率周环比,

  SUM(CASE WHEN period = 'current' THEN SKU上架天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) AS SKU上架率,
  SUM(CASE WHEN period = 'current' THEN SKU上架天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'jiqi' THEN SKU上架天数 END) / (COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) * 26 * 31) AS 基期SKU上架率,
  SUM(CASE WHEN period = 'current' THEN SKU上架天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'last' THEN SKU上架天数 END) / (COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) * 26 * 30) AS SKU上架率周环比,

  SUM(CASE WHEN period = 'current' THEN SKU动销天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) AS SKU动销率,
  SUM(CASE WHEN period = 'current' THEN SKU动销天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'jiqi' THEN SKU动销天数 END) / (COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) * 26 * 31) AS 基期SKU动销率,
  SUM(CASE WHEN period = 'current' THEN SKU动销天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'last' THEN SKU动销天数 END) / (COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) * 26 * 30) AS SKU动销周环比,

  SUM(CASE WHEN period = 'current' THEN SKU售罄天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) AS SKU有货率,
  SUM(CASE WHEN period = 'current' THEN SKU售罄天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'jiqi' THEN SKU售罄天数 END) / (COUNT(DISTINCT CASE WHEN period = 'jiqi' THEN store_key END) * 26 * 31) AS 基期SKU有货率,
  SUM(CASE WHEN period = 'current' THEN SKU售罄天数 END) / (COUNT(DISTINCT CASE WHEN period = 'current' THEN store_key END) * 26 * 31) -
  SUM(CASE WHEN period = 'last' THEN SKU售罄天数 END) / (COUNT(DISTINCT CASE WHEN period = 'last' THEN store_key END) * 26 * 30) AS SKU有货周环比
FROM combined_data;
