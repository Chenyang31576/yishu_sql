-- =====================================================
-- 多点
-- =====================================================
WITH duodian_data AS (
    SELECT  -- 基础字段(透传)
            a.brand
            ,a.platform
            ,a.order_month
            ,a.order_date
            ,a.order_id
            ,a.order_create_time
            ,a.order_finish_time
            ,a.order_type
            ,a.activity_type
            ,a.activity_name
            ,a.coupon_name AS collect_coupon_name
            -- 券门槛/面额(透传)
            ,CAST(a.coupon_threshold AS DECIMAL(38,18)) AS coupon_threshold
            ,CAST(a.coupon_face_value AS DECIMAL(38,18)) AS coupon_face_value
            -- 基础字段(透传)
            ,a.channel_name
            ,a.store_name
            ,a.province AS collect_province
            ,a.city AS collect_city
            ,a.upc_code AS collect_upc
            ,a.price
            ,a.sales_volume
            ,a.activity_gmv
            ,a.activity_expense
            -- 券名称(业务逻辑)
            ,a.coupon_name
            -- 券类型(业务逻辑)
            ,CASE WHEN a.brand = '科赴'
                      AND (a.channel_name LIKE '%麦德龙%'
                      OR a.channel_name LIKE '%西格蕾%') THEN 'co-invest'
                  WHEN a.brand = '科赴'
                      AND (a.activity_name LIKE '%联合%'
                      OR a.activity_name LIKE '%现金%') THEN 'coupon-joint'
                  ELSE 'coupon-brand'
            END AS coupon_type
            ,a.coupon_group
            ,a.expense_party
            ,a.expense_group
            ,a.coupon_name_non_coupon
            -- 券折扣(指标计算)
            ,CAST(CASE   
                WHEN a.brand = '科赴' AND COALESCE(a.coupon_threshold, 0) <> 0 
                    THEN a.coupon_face_value / a.coupon_threshold
                WHEN a.brand = '科赴' AND COALESCE(a.coupon_threshold, 0) = 0 
                    THEN 1
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NOT NULL AND a.coupon_threshold <> 0 
                    THEN 1 - (a.coupon_face_value / a.coupon_threshold)
                WHEN a.brand <> '科赴' AND COALESCE(a.coupon_threshold, 0) = 0 
                    THEN 1
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NULL THEN 
                    CASE WHEN COALESCE(a.activity_gmv, 0) = 0 THEN 1
                         ELSE 1 - (a.activity_expense / a.activity_gmv)
                    END
                ELSE NULL
            END AS STRING) AS coupon_discount
            ,a.collect_product_name
            ,a.discounted_sales_num
            ,a.sales_order_num
            ,a.activity_attribution
            ,a.settlement_entity
            ,a.create_coupon_type
            ,NULL AS campaign_name
            ,NULL AS brand_bear_pct
            ,a.ds
    FROM    (
                -- 子查询：字段重命名 + 数据清洗 + 预计算
                SELECT  brand_partner AS brand
                        ,'多点' AS platform
                        ,order_month
                        ,order_date
                        ,order_id
                        ,order_create_time
                        ,order_finish_time
                        ,NULL AS order_type
                        ,coupon_type2 AS activity_type
                        ,coupon_batch_name AS activity_name
                        ,coupon_batch_desc AS coupon_name
                        -- 券门槛(数据清洗-正则提取)
                        ,CASE WHEN coupon_batch_desc RLIKE '满.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'满(\\d+(\\.\\d+)?)',1)  AS INT)
                              WHEN coupon_batch_desc RLIKE '.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'(\\d+(\\.\\d+)?)减',1) AS INT)
                              WHEN coupon_batch_desc RLIKE '.*现金券' THEN 0
                              WHEN coupon_batch_desc RLIKE '.*无门槛券' THEN 0
                              ELSE 0
                        END AS coupon_threshold
                        -- 券面额(数据清洗-正则提取)
                        ,CASE WHEN coupon_batch_desc RLIKE '满.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'减(\\d+(\\.\\d+)?)',1) AS INT)
                              WHEN coupon_batch_desc RLIKE '.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'减(\\d+(\\.\\d+)?)',1) AS INT)
                              WHEN coupon_batch_desc RLIKE '.*现金券' 
                                  THEN REGEXP_EXTRACT(coupon_batch_desc,'([\\d]+(\\.\\d+)?)元',1) 
                              WHEN coupon_batch_desc RLIKE '.*无门槛券' 
                                  THEN REGEXP_EXTRACT(coupon_batch_desc,'([\\d]+(\\.\\d+)?)元',1)  
                              ELSE 0
                        END AS coupon_face_value
                        ,channel_name
                        ,store_name
                        ,NULL AS province
                        ,city
                        ,bar_code AS upc_code
                        ,price
                        ,sales_num AS sales_volume
                        ,original_price AS activity_gmv
                        ,brand_bear_amount AS activity_expense
                        ,sheet_name AS coupon_group
                        ,NULL AS expense_party
                        ,NULL AS expense_group
                        ,NULL AS coupon_name_non_coupon
                        ,sku_name AS collect_product_name
                        ,0 AS discounted_sales_num
                        ,0 AS sales_order_num
                        ,NULL AS activity_attribution
                        ,NULL AS settlement_entity
                        ,NULL AS create_coupon_type
                        ,ds
                FROM    dwp_prd.dwd_dmall_activity_detail_info_d
                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
            ) a
)

-- =====================================================
-- 最终输出
-- =====================================================
SELECT  brand
        ,platform
        ,order_month
        ,order_date
        ,order_id
        ,order_create_time
        ,order_finish_time
        ,order_type
        ,activity_type
        ,activity_name
        ,collect_coupon_name
        ,coupon_threshold
        ,coupon_face_value
        ,channel_name
        ,store_name
        ,collect_province
        ,collect_city
        ,collect_upc
        ,price
        ,sales_volume
        ,activity_gmv
        ,activity_expense
        ,activity_expense * 1.06 as activity_expense_with_tax
        ,coupon_name
        ,coupon_type
        ,coupon_group
        ,expense_party
        ,expense_group
        ,coupon_name_non_coupon
        ,coupon_discount
        ,collect_product_name
        ,discounted_sales_num
        ,sales_order_num
        ,activity_attribution
        ,settlement_entity
        ,create_coupon_type
        ,campaign_name
        ,brand_bear_pct
        ,ds
FROM    duodian_data

