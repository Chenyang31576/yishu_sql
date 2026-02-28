WITH gmv_table AS (
    SELECT 
        ws
        ,platform
        ,area
        ,branch_name
        ,standard_province_name
        ,standard_city_name
        ,vender_name
        ,sub_brand_combine
        ,sub_brand
        ,upc
        ,convert_upc
        ,product_name
        ,CASE WHEN product_type IS NULL THEN '非必分销品' ELSE product_type END AS product_type
        ,is_mand_sales

        -- 本周数据
        ,sku_online_doing_num_w     --本周在线数
        ,sku_first_create_online_doing_num_w    --本周新增在线数
        ,sku_can_sale_time_rate_w   --本周出勤数
        ,sku_first_create_can_sale_time_rate_w  --本周新增出勤数
        ,gmv        --本周闪耀门店GMV
        ,brand_gmv  --本周全量GMV

        -- 基期数据
        ,sku_can_sale_time_rate_base_w      --本周在线数
        ,sku_first_create_can_sale_time_rate_base_w    --本周新增在线数
        ,sku_online_doing_num_base_w   --本周出勤数
        ,sku_first_create_online_doing_num_base_w  --本周新增出勤数
        ,base_gmv

    FROM
        -- rpt_supply_shining_vender_upc_gmv_week_inc_d
        dwp_prd.rpt_supply_shining_vender_upc_gmv_week_inc_d
    WHERE
        brand = '可口可乐'
        AND (ws = '2025-47' OR ws = '2024-47')
        

),
CurrentDay_gmv AS (
    SELECT 
        platform
        ,area
        ,branch_name
        ,standard_province_name
        ,standard_city_name
        ,vender_name
        ,sub_brand_combine
        ,upc
        ,convert_upc
        ,product_name
        ,product_type
        ,is_mand_sales

        -- 本周数据
        ,SUM(sku_online_doing_num_w) 本周SKU在线数
        ,SUM(sku_first_create_online_doing_num_w) AS 本周对比同期新增建品SKU在线数
        ,SUM(sku_can_sale_time_rate_w) 本周SKU出勤数
        ,SUM(sku_first_create_can_sale_time_rate_w) AS 本周对比同期新增建品SKU出勤数
        ,SUM(gmv) AS 本周总GMV
        ,MAX(brand_gmv) AS 全国GMV

        -- 基期数据
        ,SUM(sku_online_doing_num_base_w)AS 基期SKU在线数
        ,SUM(sku_first_create_online_doing_num_base_w) AS 本周对比基期新增建品SKU在线数
        ,SUM(sku_can_sale_time_rate_base_w)AS 基期SKU出勤数
        ,SUM(sku_first_create_can_sale_time_rate_base_w) AS 本周对比基期新增建品SKU出勤数
        ,SUM(base_gmv) AS 基期总GMV
    FROM
        gmv_table
    WHERE
        ws = '2025-47'
    GROUP BY 
        platform
        ,area
        ,branch_name
        ,standard_province_name
        ,standard_city_name
        ,vender_name
        ,sub_brand_combine
        ,upc
        ,convert_upc
        ,product_name
        ,product_type
        ,is_mand_sales
)
SELECT 
    area
    ,branch_name
    ,standard_province_name
    ,standard_city_name
    ,vender_name
    -- ,sub_brand_combine
    ,upc
    -- ,convert_upc
    -- ,product_name
    -- ,product_type
    ,is_mand_sales
    ,max(全国GMV) as 全国GMV
    ,SUM(本周总GMV) as 本周总GMV
    ,SUM(本周SKU在线数) as 本周SKU在线数
    ,SUM(本周SKU出勤数) as 本周SKU出勤数
    -- ,SUM(同期新增GMV_在线) AS 同期新增GMV_在线
    -- ,SUM(基期新增GMV_在线) AS 基期新增GMV_在线
    -- ,SUM(同期新增GMV_在线) / max(全国GMV) AS 同期新增GMV_在线占比
    -- ,SUM(基期新增GMV_在线) / max(全国GMV) AS 基期新增GMV_在线占比
FROM CurrentDay_gmv
WHERE 
    upc = '4902102035415'
    -- 零售商名称 = '乐购达超市'
--     AND 分公司 = '内蒙古'
--     AND upc = '4902102035415'
GROUP BY 
    area
    ,branch_name
    ,standard_province_name
    ,standard_city_name
    ,vender_name
    -- ,sub_brand_combine
    ,upc
    ,is_mand_sales
;