-- =====================================================
-- CTE: 子查询(清洗+重命名+关联) -> 外层(业务逻辑+指标计算)
-- =====================================================
WITH txd_data AS (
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
            -- 券门槛(业务逻辑)
            ,CAST(CASE WHEN a.brand = '科赴' THEN b.coupon_threshold
                       ELSE a.extracted_threshold
            END AS DECIMAL(38,18)) AS coupon_threshold
            -- 券面额(业务逻辑)
            ,CAST(CASE WHEN a.brand = '科赴' THEN b.coupon_face_value
                       ELSE a.extracted_face_value
            END AS DECIMAL(38,18)) AS coupon_face_value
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
            -- 券名称(业务逻辑)
            ,CONCAT('满',
                CASE WHEN a.brand = '科赴' THEN b.coupon_threshold
                     ELSE a.extracted_threshold
                END,
                '减',
                CASE WHEN a.brand = '科赴' THEN b.coupon_face_value
                     ELSE a.extracted_face_value
                END) AS coupon_name
            -- 券类型(业务逻辑)
            ,CASE WHEN a.brand = '科赴' THEN 
                    CASE WHEN a.activity_type = '联合品牌券' THEN 'coupon-joint'
                         WHEN a.activity_type LIKE '%三方混补联合品牌券%' OR a.activity_type LIKE '%三方混补商品券%' THEN 'co-invest'
                         WHEN a.activity_type LIKE '%淘鲜达新商品券%' THEN 'coupon-brand'
                         WHEN a.activity_type LIKE '%商品券%' THEN 'coupon-joint'
                         WHEN a.activity_type LIKE '%运%' THEN 'Shipment'
                         ELSE 'Others' 
                    END 
                  ELSE 
                    CASE WHEN a.activity_type LIKE '%运%' THEN '运费券'
                         WHEN a.activity_type = '单品买赠' THEN '单品买赠'
                         WHEN a.activity_type = '品牌买返购物金' THEN '买返购物金'
                         WHEN a.activity_type = '品牌福袋' THEN '品牌福袋'
                         WHEN a.activity_type = '单品一口价' THEN '单品特价'
                         WHEN a.activity_type IN ('联合品牌券', '商品券') THEN '联合券'
                         WHEN a.activity_type LIKE '%三方混补%' THEN '混补券'
                         WHEN a.activity_type LIKE '%淘鲜达新商品券%' THEN '品牌券'
                         ELSE a.activity_type
                    END
            END AS coupon_type
            ,a.coupon_group
            ,a.expense_party
            ,a.expense_group
            ,a.coupon_name_non_coupon
            -- 券折扣(指标计算)
            ,CAST(CASE 
                WHEN a.brand = '科赴'
                    AND a.activity_type IN ('联合品牌券')
                    OR a.activity_type LIKE '%三方混补联合品牌券%'
                    OR a.activity_type LIKE '%三方混补商品券%'
                    OR a.activity_type LIKE '%淘鲜达新商品券%'
                    OR a.activity_type LIKE '%运%'
                    OR a.activity_type LIKE '%商品券%' THEN
                    CASE WHEN COALESCE(b.coupon_threshold, 0) <> 0 
                         THEN b.coupon_face_value / b.coupon_threshold
                         ELSE 1
                    END
                WHEN a.brand != '科赴' THEN 
                    CASE WHEN COALESCE(a.extracted_threshold, 0) > 0 
                         THEN 1 - (a.extracted_face_value / a.extracted_threshold)
                         WHEN COALESCE(a.extracted_threshold, 0) = 0 THEN 1
                         ELSE CASE WHEN COALESCE(a.activity_gmv, 0) = 0 THEN 1
                                   ELSE 1 - (a.activity_expense / a.activity_gmv)
                              END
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
                        ,CASE WHEN ds >= '20240101' AND brand_partner IN ('圣农') THEN '饿了么' 
                              WHEN ds >= '20250701' AND brand_partner IN ('太太乐','上好佳','好来') THEN '饿了么' 
                              WHEN ds >= '20250801' AND brand_partner IN ('优诺','雪花','雀巢','科赴') THEN '饿了么' 
                              ELSE '淘鲜达' 
                        END AS platform
                        ,order_month
                        ,order_date
                        ,main_order_number AS order_id
                        ,order_time AS order_create_time
                        ,biz_time AS order_finish_time
                        ,order_type
                        ,activity_type_name AS activity_type
                        ,activity_name
                        ,NULL AS coupon_name
                        ,company_name AS channel_name
                        ,store_name
                        ,province
                        ,city
                        ,bar_code AS upc_code
                        ,price
                        ,sales_num AS sales_volume
                        ,original_amount AS activity_gmv
                        ,subsidy_amount AS activity_expense
                        ,activity_type_name AS coupon_group
                        ,NULL AS expense_party
                        ,NULL AS expense_group
                        ,NULL AS coupon_name_non_coupon
                        ,NULL AS collect_product_name
                        ,0 AS discounted_sales_num
                        ,0 AS sales_order_num
                        ,NULL AS activity_attribution
                        ,NULL AS settlement_entity
                        ,NULL AS create_coupon_type
                        -- 预计算：从activity_name提取券门槛和券面额
                        ,CAST(regexp_extract(replace(activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS INT) AS extracted_threshold
                        ,CAST(regexp_extract(replace(activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) AS INT) AS extracted_face_value
                        ,ds
                FROM    dwp_prd.dwd_txd_activity_detail_info_d
                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
            ) a
    LEFT JOIN dwp_prd.dim_t_datatable_elm_kefu_coupon_discount_list b
    ON      a.brand = b.brand
    AND     a.activity_name = b.activity_name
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
FROM    txd_data