--odps sql 
--********************************************************************--
--author: 陈扬
--create time: 2025-12-04 10:22:12
--pm:
--prd: 
--comment: 
--********************************************************************--

INSERT OVERWRITE TABLE rpt_supply_shining_vender_upc_gmv_week_inc_d PARTITION(ws)

-- 去年同期sku按天聚合
WITH last_year AS (
    SELECT 
        platform,
        brand,
        standard_city_name,
        vender_name,
        store_id,
        upc,
        collect_upc,
        MAX(is_create) AS is_create,
        is_mand_sales,
        -- 去年同期周几
        WEEKDAY(to_date(ds,'yyyymmdd')) +1  AS week_day,
        -- -- 去年同期周号
        -- concat(to_char(DATE_ADD(to_date(ds,'yyyymmdd'),-1*WEEKDAY(to_date(ds,'yyyymmdd'))+6),'yyyy')--本周末对应的年
        -- ,'-',weekofyear(DATE_ADD(to_date(ds,'yyyymmdd'),-1*WEEKDAY(to_date(ds,'yyyymmdd'))+6)) -- 本周末对应的周号
        -- ) as ws,
        ds
    FROM 
        dwp_prd.dwd_supply_multi_platform_shining_store_detail_fill_inc_d

    WHERE
    -- 通过计算周号取去年同周
    concat(
        to_char(DATE_ADD(to_date(ds,'yyyymmdd'), -1*WEEKDAY(to_date(ds,'yyyymmdd'))+6), 'yyyy'),
        '-',
        weekofyear(DATE_ADD(to_date(ds,'yyyymmdd'), -1*WEEKDAY(to_date(ds,'yyyymmdd'))+6))
    )
    =
    concat(
        CAST(
            CAST(
                to_char(DATE_ADD(to_date('${bizdate}','yyyymmdd'), -1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6), 'yyyy')
            AS INT) - 1 AS STRING
        ),
        '-',
        weekofyear(DATE_ADD(to_date('${bizdate}','yyyymmdd'), -1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6))
    )


    GROUP BY 
        platform,
        brand,
        standard_city_name,
        vender_name,
        store_id,
        upc,
        collect_upc,
        is_mand_sales,
        ds
)

-- 本周sku按天聚合
,wk_sku AS (
    SELECT 
        platform,
        brand,
        area,
        branch_name,
        sub_brand_combine,
        sub_brand,
        standard_province_name,
        standard_city_name,
        vender_name,
        store_id,
        upc,
        collect_upc,
        product_name,
        -- product_line,
        -- select_sku_tags,

        MAX(is_create) as is_create,
        MAX(is_online) as is_online,
        MAX(is_exist) as is_exist,
        MAX(is_quantity) as is_quantity,
        is_mand_sales,
        -- 本周SKU可售（出勤）时长占比
        MAX(CAST(CASE WHEN COALESCE(REPLACE(onsale_proportion,'%',''),'') = '' 
                THEN NULL
                ELSE CAST(REPLACE(onsale_proportion,'%','') AS DECIMAL(38,4)) / 100
            END AS DECIMAL(38,4))
        ) AS onsale_proportion_rate,
        -- 本周周几
        WEEKDAY(TO_DATE(ds, 'yyyymmdd'))+1 AS week_day,
        -- -- 本周周号
        -- concat(to_char(DATE_ADD(to_date(ds,'yyyymmdd'),-1*WEEKDAY(to_date(ds,'yyyymmdd'))+6),'yyyy')--本周末对应的年
        -- ,'-',weekofyear(DATE_ADD(to_date(ds,'yyyymmdd'),-1*WEEKDAY(to_date(ds,'yyyymmdd'))+6)) -- 本周末对应的周号
        -- ) as ws,
        ds
    FROM 
        dwp_prd.dwd_supply_multi_platform_shining_store_detail_fill_inc_d 
    
    where ds>=to_char(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))),'yyyymmdd') -- 本周
    and ds<=to_char(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6),'yyyymmdd')

    GROUP BY 
        platform,
        brand,
        area,
        branch_name,
        sub_brand_combine,
        sub_brand,
        standard_province_name,
        standard_city_name,
        vender_name,
        store_id,
        upc,
        collect_upc,
        product_name,
        is_mand_sales,
        ds
),


-- 基期数据
base_sku AS (
    SELECT
        a.platform,
        a.brand,
        a.area,
        a.branch_name,
        a.sub_brand_combine,
        a.sub_brand,
        a.standard_province_name,
        a.standard_city_name,
        a.vender_name,
        a.store_id,
        a.upc,
        a.collect_upc,
        a.product_name,

        MAX(a.is_create) AS is_create, 
        MAX(a.is_online) AS is_online,
        MAX(a.is_exist) AS is_exist,
        MAX(a.is_quantity) AS is_quantity,
        a.is_mand_sales,
        -- 基期SKU可售（出勤）时长占比
        MAX(CAST(CASE WHEN COALESCE(REPLACE(a.onsale_proportion,'%',''),'') = '' 
                THEN NULL
                ELSE CAST(REPLACE(a.onsale_proportion,'%','') AS DECIMAL(38,4)) / 100
            END AS DECIMAL(38,4))
        ) AS onsale_proportion_rate,
        
        -- 基期周几
        WEEKDAY(TO_DATE(a.ds, 'yyyymmdd'))+1 AS week_day,
        -- -- 基期周号
        -- concat(to_char(DATE_ADD(to_date(a.ds,'yyyymmdd'),-1*WEEKDAY(to_date(a.ds,'yyyymmdd'))+6),'yyyy')
        -- ,'-',weekofyear(DATE_ADD(to_date(a.ds,'yyyymmdd'),-1*WEEKDAY(to_date(a.ds,'yyyymmdd'))+6))
        -- ) as ws,
        a.ds
    FROM dwp_prd.dwd_supply_multi_platform_shining_store_detail_fill_inc_d a

    JOIN dwp_prd.dim_shining_brand_basic_date b
        ON a.brand = b.brand                     -- 匹配品牌
        AND a.platform = b.platform              -- 匹配平台
        AND a.ds >= b.start_time                 -- 日期 >= 基期开始
        AND a.ds <= b.end_time                   -- 日期 <= 基期结束

    WHERE a.ds BETWEEN (SELECT MIN(start_time) FROM dwp_prd.dim_shining_brand_basic_date) 
                    AND (SELECT MAX(end_time) FROM dwp_prd.dim_shining_brand_basic_date)
          -- 分区裁剪：限制扫描日期范围，避免全表扫描

    GROUP BY
        a.platform,
        a.brand,
        a.area,
        a.branch_name,
        a.sub_brand_combine,
        a.sub_brand,
        a.standard_province_name,
        a.standard_city_name,
        a.vender_name,
        a.store_id,
        a.upc,
        a.collect_upc,
        a.product_name,
        a.is_mand_sales,
        a.ds
)

-- 合并当周和基期SKU数据
,sku_combined AS (
    SELECT 
        s.platform,
        s.brand,
        s.area,
        s.branch_name,
        s.sub_brand_combine,
        s.sub_brand,
        s.standard_province_name,
        s.standard_city_name,
        s.vender_name,
        s.store_id,
        s.upc,
        s.collect_upc,
        s.product_name,
        s.is_mand_sales,
        MAX(s.is_create_wk) AS is_create_wk,
        MAX(s.is_online_wk) AS is_online_wk,
        MAX(s.is_exist_wk) AS is_exist_wk,
        MAX(s.is_quantity_wk) AS is_quantity_wk,
        MAX(s.onsale_proportion_rate_wk) AS onsale_proportion_rate_wk,
        MAX(s.is_create_base) AS is_create_base,
        MAX(s.is_online_base) AS is_online_base,
        MAX(s.is_exist_base) AS is_exist_base,
        MAX(s.is_quantity_base) AS is_quantity_base,
        MAX(s.onsale_proportion_rate_base) AS onsale_proportion_rate_base,
        s.ws,
        s.week_day,
        s.ds
    FROM (
        SELECT 
            c.platform,
            c.brand,
            c.area,
            c.branch_name,
            c.sub_brand_combine,
            c.sub_brand,
            c.standard_province_name,
            c.standard_city_name,
            c.vender_name,
            c.store_id,
            c.upc,
            c.collect_upc,
            c.product_name,
            c.is_mand_sales,
            c.is_create AS is_create_wk,
            c.is_online AS is_online_wk,
            c.is_exist AS is_exist_wk,
            c.is_quantity AS is_quantity_wk,
            c.onsale_proportion_rate AS onsale_proportion_rate_wk,
            0 AS is_create_base,
            0 AS is_online_base,
            0 AS is_exist_base,
            0 AS is_quantity_base,
            NULL AS onsale_proportion_rate_base,
            c.ws,
            c.week_day,
            c.ds
        FROM wk_sku c
        
        UNION ALL
        
        SELECT 
            b.platform,
            b.brand,
            b.area,
            b.branch_name,
            b.sub_brand_combine,
            b.sub_brand,
            b.standard_province_name,
            b.standard_city_name,
            b.vender_name,
            b.store_id,
            b.upc,
            b.collect_upc,
            b.product_name,
            b.is_mand_sales,
            0 AS is_create_wk,
            0 AS is_online_wk,
            0 AS is_exist_wk,
            0 AS is_quantity_wk,
            NULL AS onsale_proportion_rate_wk,
            b.is_create AS is_create_base,
            b.is_online AS is_online_base,
            b.is_exist AS is_exist_base,
            b.is_quantity AS is_quantity_base,
            b.onsale_proportion_rate AS onsale_proportion_rate_base,
            b.ws,
            b.week_day,
            b.ds
        FROM base_sku b
    ) s
    GROUP BY 
        s.platform,
        s.brand,
        s.area,
        s.branch_name,
        s.sub_brand_combine,
        s.sub_brand,
        s.standard_province_name,
        s.standard_city_name,
        s.vender_name,
        s.store_id,
        s.upc,
        s.collect_upc,
        s.product_name,
        s.is_mand_sales,
        s.ws,
        s.week_day,
        s.ds
)

-- 当周gmv
,wk_gmv AS 
(
    SELECT  platform
            ,brand
            ,COALESCE(standard_city1,'未知') AS city_name
            ,upc
            ,vender_name
            ,SUM(gmv) AS gmv
    FROM    dwp_prd.dws_o2o_sales_d 

    WHERE   ds >= TO_CHAR(DATE_ADD(TO_DATE('${bizdate}','yyyymmdd'),-1 * WEEKDAY(TO_DATE('${bizdate}','yyyymmdd'))),'yyyy-mm-dd') -- 本周
    AND     ds <= TO_CHAR(DATE_ADD(TO_DATE('${bizdate}','yyyymmdd'),-1 * WEEKDAY(TO_DATE('${bizdate}','yyyymmdd')) + 6),'yyyy-mm-dd')
    
    GROUP BY brand
             ,platform
             ,upc
             ,vender_name
             ,standard_city1
)
-- 基期gmv
,base_gmv AS 
(
    SELECT  a.platform
            ,a.brand
            ,COALESCE(a.standard_city1,'未知') AS city_name
            ,a.vender_name
            ,a.upc
            ,SUM(a.gmv) AS gmv
    FROM    dwp_prd.dim_shining_brand_basic_date f

    JOIN    dwp_prd.dws_o2o_sales_d a
    ON      a.brand = f.brand -- 匹配品牌
    AND     a.platform = f.platform -- 匹配平台
    AND     a.ds >= TO_CHAR(TO_DATE(f.start_time,'yyyymmdd'), 'yyyy-mm-dd') -- 日期 >= 基期开始
    AND     a.ds <= TO_CHAR(TO_DATE(f.end_time,'yyyymmdd'), 'yyyy-mm-dd') -- 日期 <= 基期结束

    WHERE   a.ds BETWEEN (
                SELECT TO_CHAR(TO_DATE(MIN(start_time),'yyyymmdd'), 'yyyy-mm-dd')
                FROM    dwp_prd.dim_shining_brand_basic_date
            )  AND (
                SELECT  TO_CHAR(TO_DATE(MAX(end_time),'yyyymmdd'), 'yyyy-mm-dd')
                FROM    dwp_prd.dim_shining_brand_basic_date
            )  -- 分区裁剪：限制扫描日期范围，避免全表扫描

    GROUP BY a.brand
             ,a.platform
             ,a.vender_name
             ,a.upc
             ,a.standard_city1
)

,byday as(
    SELECT 
        s.platform,
        s.brand,
        s.area,
        s.branch_name,
        s.sub_brand_combine,
        s.sub_brand,
        s.standard_province_name,
        s.standard_city_name,
        s.vender_name,
        s.store_id,
        s.upc,
        s.collect_upc,
        s.product_name,
        s.is_mand_sales,
        s.is_create_wk,
        s.is_online_wk,
        s.is_exist_wk,
        s.is_quantity_wk,
        s.onsale_proportion_rate_wk,
        s.is_create_base,
        s.is_online_base,
        s.onsale_proportion_rate_base,
        
        -- 当周目标做功SKU数
        COUNT(DISTINCT IF(s.is_create_wk IS NOT NULL, s.collect_upc, NULL)) AS sku_doing_num_w, 
        -- 当周建品SKU天数
        COUNT(DISTINCT IF(s.is_create_wk = 1, s.collect_upc, NULL)) AS sku_create_doing_num_w,
        -- 当周上架SKU天数
        COUNT(DISTINCT IF(s.is_create_wk = 1 AND s.is_exist_wk = 1, s.collect_upc, NULL)) AS sku_listing_doing_num_w,
        -- 当周SKU在线数
        COUNT(DISTINCT IF(s.is_online_wk = 1, s.collect_upc, NULL)) AS sku_online_doing_num_w,
        -- 当周新增建品SKU在线数
        COUNT(DISTINCT IF(s.is_create_wk = 1 AND l.is_create = 0 AND s.is_online_wk = 1, s.collect_upc, NULL)) AS sku_first_create_online_doing_num_w,
        -- 当周出勤目标做功SKU数
        SUM(CASE WHEN s.onsale_proportion_rate_wk IS NOT NULL THEN 1 ELSE 0 END) AS sku_can_sale_doing_num_w,
        -- 当周SKU售罄数
        COUNT(DISTINCT IF(s.is_create_wk = 1 AND s.is_exist_wk = 1 AND s.is_quantity_wk = 0, s.collect_upc, NULL)) AS sku_sale_out_doing_num_w, 
        -- 当周SKU可售（出勤）时长占比
        SUM(s.onsale_proportion_rate_wk) AS sku_can_sale_time_rate_w,
        -- 当周新增建品SKU可售（出勤）时长占比
        SUM(CASE WHEN s.is_create_wk = 1 AND l.is_create = 0 THEN COALESCE(s.onsale_proportion_rate_wk, 0) ELSE 0 END) AS sku_first_create_can_sale_time_rate_w,

        -- 基期SKU可售（出勤）时长占比
        SUM(s.onsale_proportion_rate_base) AS sku_can_sale_time_rate_base_w,
        -- 基期新增建品SKU可售（出勤）时长占比 
        SUM(CASE WHEN s.is_create_wk = 1 AND COALESCE(s.is_create_base, 1) = 0 THEN COALESCE(s.onsale_proportion_rate_wk, 0) ELSE 0 END) AS sku_first_create_can_sale_time_rate_base_w,
        -- 基期SKU在线数
        COUNT(DISTINCT IF(s.is_online_base = 1, s.collect_upc, NULL)) AS sku_online_doing_num_base_w,
        -- 基期新增建品SKU在线数
        COUNT(DISTINCT IF(s.is_create_wk = 1 AND COALESCE(s.is_create_base, 1) = 0 AND s.is_online_wk = 1, s.collect_upc, NULL)) AS sku_first_create_online_doing_num_base_w,
        
        s.ws,
        s.week_day,
        s.ds
    FROM sku_combined s

    LEFT JOIN last_year l  --去年同期
        ON s.platform = l.platform
        AND s.brand = l.brand
        AND s.standard_city_name = l.standard_city_name
        AND s.store_id = l.store_id
        AND s.vender_name = l.vender_name
        AND s.upc = l.upc
        AND s.collect_upc = l.collect_upc
        AND s.week_day = l.week_day

    GROUP BY 
        s.platform,
        s.brand,
        s.area,
        s.branch_name,
        s.sub_brand_combine,
        s.sub_brand,
        s.standard_province_name,
        s.standard_city_name,
        s.vender_name,
        s.store_id,
        s.upc,
        s.collect_upc,
        s.product_name,
        s.is_mand_sales,
        s.is_create_wk,
        s.is_online_wk,
        s.is_exist_wk,
        s.is_quantity_wk,
        s.onsale_proportion_rate_wk,
        s.is_create_base,
        s.is_online_base,
        s.onsale_proportion_rate_base,
        s.ws,
        s.week_day,
        s.ds
)



SELECT 
    b.platform,
    b.brand,
    a.area,
    a.branch_name,
    a.sub_brand_combine,
    a.sub_brand,
    a.standard_province_name,
    b.city_name AS standard_city_name,
    b.vender_name,
    b.upc,
    a.collect_upc,
    a.product_name,
    d.product_type,
    d.convert_upc,
    -- a.product_line,
    -- a.select_sku_tags,
    a.is_mand_sales,

    -- 当周目标做功SKU数
    SUM(a.sku_doing_num_w) AS sku_doing_num_w,
    -- 当周建品SKU天数
    SUM(a.sku_create_doing_num_w) AS sku_create_doing_num_w,
    -- 当周上架SKU天数
    SUM(a.sku_listing_doing_num_w) AS sku_listing_doing_num_w,
    -- 当周SKU在线数
    SUM(a.sku_online_doing_num_w) AS sku_online_doing_num_w,
    -- 当周新增建品SKU在线数
    SUM(a.sku_first_create_online_doing_num_w) AS sku_first_create_online_doing_num_w,
    -- 当周出勤目标做功SKU数
    SUM(a.sku_can_sale_doing_num_w) AS sku_can_sale_doing_num_w,
    -- 当周SKU售罄数
    SUM(a.sku_sale_out_doing_num_w) AS sku_sale_out_doing_num_w,  
    -- 当周SKU可售（出勤）时长占比
    SUM(a.sku_can_sale_time_rate_w) AS sku_can_sale_time_rate_w,
    -- 当周新增建品SKU可售（出勤）时长占比
    SUM(a.sku_first_create_can_sale_time_rate_w) AS sku_first_create_can_sale_time_rate_w,


    -- 基期SKU可售（出勤）时长占比
    SUM(a.sku_can_sale_time_rate_base_w) AS sku_can_sale_time_rate_base_w,
    -- 基期新增建品SKU可售（出勤）时长占比 
    SUM(a.sku_first_create_can_sale_time_rate_base_w) AS sku_first_create_can_sale_time_rate_base_w,
    -- 基期SKU在线数
    SUM(a.sku_online_doing_num_base_w) AS sku_online_doing_num_base_w,
    -- 基期新增建品SKU在线数
    SUM(a.sku_first_create_online_doing_num_base_w) AS sku_first_create_online_doing_num_base_w,

    -- 当周交易总额
    max(b.gmv) as gmv, 
    -- 基期当周交易总额
    max(f.gmv) as base_gmv,
    max(g.brand_gmv) as brand_gmv,  
    -- 本周周号
    concat(to_char(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6),'yyyy')--本周末对应的年
    ,'-',weekofyear(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6)) -- 本周末对应的周号
    ) as ws

from wk_gmv b

LEFT JOIN byday a
    ON a.platform = b.platform
    AND a.brand = b.brand
    AND a.upc = b.upc
    AND a.standard_city_name = b.city_name
    AND a.vender_name = b.vender_name

LEFT JOIN base_gmv f 
    ON b.platform = f.platform
    AND b.brand = f.brand
    AND b.upc = f.upc
    AND b.city_name = f.city_name
    AND b.vender_name = f.vender_name

LEFT JOIN dwp_prd.dim_shining_msl_detail d
    ON b.platform = d.platform
    AND b.brand = d.brand
    AND a.collect_upc = d.upc
LEFT JOIN (
  SELECT 
     platform
    ,brand
    ,SUM(gmv) as brand_gmv
  FROM wk_gmv
  GROUP BY 
     platform
    ,brand
) g
on b.platform = g.platform
and b.brand = g.brand
GROUP BY 
    b.platform,
    b.brand,
    a.area,
    a.branch_name,
    a.sub_brand_combine,
    a.sub_brand,
    a.standard_province_name,
    b.city_name,
    b.vender_name,
    b.upc,
    a.collect_upc,
    a.product_name,
    a.is_mand_sales,
    d.product_type,
    d.convert_upc, 
    concat(to_char(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6),'yyyy')--本周末对应的年
    ,'-',weekofyear(DATE_ADD(to_date('${bizdate}','yyyymmdd'),-1*WEEKDAY(to_date('${bizdate}','yyyymmdd'))+6)) -- 本周末对应的周号
    )
;
