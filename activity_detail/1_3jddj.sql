-- =====================================================
-- CTE: 子查询(清洗+重命名+关联) -> 外层(业务逻辑+指标计算)
-- =====================================================
WITH jddj_data AS (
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
            ,NULL AS activity_expense_with_tax
            -- 券名称(直接透传)
            ,a.coupon_name
            -- 券类型(业务逻辑)
            ,CASE WHEN a.brand = '可口可乐' THEN 
                    CASE WHEN a.activity_type = '单品减运' THEN '单品减运'
                         WHEN a.activity_type = '秒杀' THEN '秒杀'
                         WHEN a.activity_type LIKE '%运费券%' THEN '运费券'
                         WHEN a.coupon_name LIKE '%同花顺%' THEN '同花顺'
                         WHEN a.coupon_name REGEXP '冰露|纯悦|芬达|芬达原味|可乐|可乐原味|雪碧|雪碧原味|咖世家|COSTA|魔爪|美汁源|汁汁桃桃|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|柠檬道|爆锐耐力|阳光|零度|零卡|酷儿|酷儿C|水动乐' THEN '品牌券'
                         ELSE '联合券'
                    END
                  WHEN a.brand = '科赴' THEN 
                    CASE WHEN a.brand_bear_pct != 100 THEN 'co-invest'
                         WHEN a.coupon_name LIKE '%运%' THEN 'Shipment'
                         WHEN a.coupon_name LIKE '%联合%'
                              AND a.coupon_name NOT LIKE '%剔除联合%'
                              AND a.coupon_name NOT LIKE '%剔除%联合%'
                              AND a.coupon_name NOT LIKE '%联合%剔除%' THEN 'coupon-joint'
                         ELSE 'coupon-brand'
                    END
                  WHEN a.brand NOT IN ('可口可乐', '科赴') THEN 
                    CASE WHEN a.activity_type LIKE '%运%' OR a.coupon_name LIKE '%运%' THEN '运费券'
                         WHEN a.activity_type = '秒杀' THEN '单品折扣'
                         WHEN a.activity_type = '共享促销员' THEN '共享促销员'
                         WHEN a.brand_bear_pct != 100 THEN '混补券'
                         WHEN a.brand = '太太乐' AND a.activity_name LIKE '%同花顺%' THEN '混补券'
                         WHEN a.brand != '太太乐' 
                              AND a.coupon_name LIKE '%联合%' 
                              AND a.coupon_name NOT LIKE '%剔除联合%'
                              AND a.coupon_name NOT LIKE '%剔除%联合%' 
                              AND a.coupon_name NOT LIKE '%联合%剔除%' THEN '联合券'
                         WHEN a.brand = '太太乐' AND a.activity_name LIKE '%常规%' THEN '品牌券'
                         WHEN a.brand = '太太乐' THEN '联合券'
                         ELSE '品牌券'
                    END
                  ELSE '未知品牌或规则'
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
            ,a.brand_bear_pct
            ,a.ds
    FROM    (
                -- 子查询：字段重命名 + 数据清洗 + 关联维表
                SELECT  t1.brand_partner AS brand
                        ,'京东到家' AS platform
                        ,t1.order_month
                        ,t1.order_date
                        ,t1.order_id
                        ,t1.order_create_time
                        ,t1.order_finish_time
                        ,NULL AS order_type
                        ,t1.subsidy_type AS activity_type
                        ,t1.session_name AS activity_name
                        ,t1.subsidy_name AS coupon_name
                        ,t1.subsidy_threshold AS coupon_threshold
                        ,t1.subsidy_level AS coupon_face_value
                        ,t2.shop_name AS channel_name
                        ,t3.store_name AS store_name
                        ,NULL AS province
                        ,t1.city
                        ,t1.bar_code AS upc_code
                        ,t1.original_price AS price
                        ,t1.subsidy_num AS sales_volume
                        ,t1.gov AS activity_gmv
                        ,t1.brand_fee AS activity_expense
                        ,t1.subsidy_type AS coupon_group
                        ,NULL AS expense_party
                        ,NULL AS expense_group
                        ,NULL AS coupon_name_non_coupon
                        ,t1.sku_name AS collect_product_name
                        ,0 AS discounted_sales_num
                        ,0 AS sales_order_num
                        ,NULL AS activity_attribution
                        ,NULL AS settlement_entity
                        ,NULL AS create_coupon_type
                        ,t1.brand_bear_pct
                        ,t1.ds
                FROM    dwp_prd.dwd_jddj_activity_detail_info_d t1
                LEFT JOIN (
                    SELECT  kone1
                            ,ANY_VALUE(shop_name) AS shop_name
                    FROM    dwp_prd.dim_shop_code_info 
                    GROUP BY kone1
                ) t2
                ON      t1.k1 = t2.kone1
                LEFT JOIN ( 
                    SELECT  kone2
                            ,ANY_VALUE(store_name) AS store_name
                    FROM    dwp_prd.dim_shop_code_info 
                    GROUP BY kone2
                ) t3
                ON      t1.k2 = t3.kone2
                WHERE   t1.ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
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
        ,activity_expense_with_tax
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
FROM    jddj_data