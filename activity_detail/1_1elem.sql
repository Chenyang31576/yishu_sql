-- =====================================================
-- 饿了么
-- =====================================================
WITH elem_data AS (
    SELECT  /*+ MAPJOIN(t2,t3) */
            t1.brand
            ,t1.platform
            ,t1.order_month
            ,t1.order_date
            ,t1.order_id
            ,t1.order_create_time
            ,t1.order_finish_time
            ,t1.order_type
            ,t1.activity_type
            ,t1.activity_name
            ,t1.collect_coupon_name
            -- 券门槛 
            ,CAST(CASE WHEN t1.brand = '科赴' THEN t2.coupon_threshold
                       ELSE t1.extracted_threshold
            END AS DECIMAL(38,18)) AS coupon_threshold
            -- 券面额 
            ,CAST(CASE WHEN t1.brand = '科赴' THEN t2.coupon_face_value
                       ELSE t1.extracted_face_value
            END AS DECIMAL(38,18)) AS coupon_face_value
            ,t1.channel_name
            ,t1.store_name
            ,t1.collect_province
            ,t1.collect_city
            ,t1.collect_upc
            ,t1.price
            ,t1.sales_volume
            ,t1.activity_gmv
            ,t1.activity_expense
            -- 券名称 
            ,CONCAT('满',
                CASE WHEN t1.brand = '科赴' THEN t2.coupon_threshold
                     ELSE t1.extracted_threshold
                END,
                '减',
                CASE WHEN t1.brand = '科赴' THEN t2.coupon_face_value
                     ELSE t1.extracted_face_value
                END) AS coupon_name
            -- 券类型 
            ,CASE WHEN t1.brand = '可口可乐' THEN 
                    CASE WHEN t1.coupon_group = '超级品牌券' THEN '品牌券'
                         WHEN t1.coupon_group = '单品特价' THEN '单品折扣'
                         WHEN t1.coupon_group = '品牌联盟券' THEN '联合券'
                         WHEN t1.coupon_group = '全能买返消费金' THEN '买返消费金'
                         WHEN t1.coupon_group IN ('商品满减券','商品满减促销') THEN '品牌券'
                         ELSE '联合券'
                    END
                  WHEN t1.brand = '科赴' THEN 
                    CASE WHEN t1.coupon_group = '超级品牌券' THEN 'co-invest'
                         WHEN t1.coupon_group = '商品满减券' THEN 'coupon-brand'
                         WHEN t1.coupon_group = '单品特价' THEN 'Others'
                         WHEN t1.coupon_group = '品牌联盟券' THEN 'coupon-joint'
                         WHEN t1.coupon_group = '买返购物金' THEN 'Others'
                         WHEN t1.coupon_group = '全能买返消费金' THEN 'Others'
                         WHEN t1.coupon_group = '配送费满减券' THEN 'Shipment'
                         WHEN t1.coupon_group = '顺手买' THEN 'Others'
                         ELSE 'Others'
                    END
                  WHEN t1.brand NOT IN ('科赴','可口可乐') THEN 
                    CASE WHEN t1.coupon_group = '配送费满减券' THEN '运费券'
                         WHEN t1.coupon_group IN ('第N件折扣','第N件特价') THEN '多件多折'
                         WHEN t1.coupon_group LIKE '买返' THEN '买返购物金'
                         WHEN t1.coupon_group LIKE '单品' THEN '单品特价'
                         WHEN t1.coupon_group = '一起赚' THEN '一起赚'
                         WHEN t1.coupon_group = '顺手买' THEN '顺手买'
                         WHEN t1.coupon_group = '随心配' THEN '随心配'
                         WHEN t1.coupon_group = '超级品牌券' THEN '混补券'
                         WHEN t1.coupon_group IN ('商品满减券','商品满减促销券') THEN '品牌券'
                         WHEN t1.coupon_group = '品牌联盟券' THEN '联合券'
                         ELSE t1.coupon_group
                    END
                  ELSE '未知品牌或规则'
            END AS coupon_type
            ,t1.coupon_group
            ,t3.expense_party
            ,t3.expense_group
            ,t1.coupon_name_non_coupon
            -- 券折扣 
            ,CAST(CASE
                WHEN t1.brand = '科赴' AND t1.coupon_group IN ('商品满减券','品牌联盟券','超级品牌券') THEN
                    CASE WHEN COALESCE(t2.coupon_threshold, 0) <> 0 
                         THEN t2.coupon_face_value / t2.coupon_threshold
                         ELSE 1
                    END
                WHEN t1.brand != '科赴' THEN
                    CASE WHEN COALESCE(t1.extracted_threshold, 0) > 0 
                         THEN 1 - (t1.extracted_face_value / t1.extracted_threshold)
                         WHEN COALESCE(t1.activity_gmv, 0) = 0 
                         THEN 1
                         ELSE 1 - (t1.activity_expense / t1.activity_gmv)
                    END
                ELSE 'Others'
            END AS STRING) AS coupon_discount
            ,t1.collect_product_name
            ,t1.discounted_sales_num
            ,t1.sales_order_num
            ,t1.activity_attribution
            ,t1.settlement_entity
            ,t1.create_coupon_type
            ,t1.campaign_name
            ,t1.brand_bear_pct
            ,t1.ds
    FROM    (
                --  字段重命名 + 数据清洗 + 预计算
                SELECT  brand_partner AS brand
                        ,'饿了么' AS platform
                        ,NULL AS order_month
                        ,bill_date AS order_date
                        ,order_number AS order_id
                        ,order_time AS order_create_time
                        ,biz_time AS order_finish_time
                        ,order_type
                        ,activity_type
                        ,activity_name
                        ,NULL AS collect_coupon_name
                        ,CASE WHEN channel_name IS NULL OR channel_name = '' 
                              THEN REGEXP_REPLACE(store_name,'[\(（].*?[\)）]','')
                              ELSE channel_name
                        END AS channel_name
                        ,store_name
                        ,province AS collect_province
                        ,city AS collect_city
                        ,upc_code AS collect_upc
                        ,price
                        ,sales_num AS sales_volume
                        ,original_amount AS activity_gmv
                        ,subsidy_amount AS activity_expense
                        ,activity_type AS coupon_group
                        ,NULL AS coupon_name_non_coupon
                        ,NULL AS collect_product_name
                        ,0 AS discounted_sales_num
                        ,0 AS sales_order_num
                        ,NULL AS activity_attribution
                        ,NULL AS settlement_entity
                        ,NULL AS create_coupon_type
                        ,NULL AS campaign_name
                        ,NULL AS brand_bear_pct
                        ,CAST(regexp_extract(replace(activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS INT) AS extracted_threshold
                        ,CAST(regexp_extract(replace(activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) AS INT) AS extracted_face_value
                        ,ds
                FROM    dwp_prd.dwd_ele_activity_detail_info_d
                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
            ) t1
 
    LEFT JOIN dwp_prd.dim_t_datatable_elm_kefu_coupon_discount_list t2
    ON      t1.brand = t2.brand
    AND     t1.activity_name = t2.activity_name

    LEFT JOIN (
                SELECT  DISTINCT activity_name
                        ,order_month
                        ,brand
                        ,expense_group
                        ,expense_party
                        ,standard_province
                FROM    dwp_prd.dim_t_datatable_coca_coupon_info
            ) t3
    ON      TO_CHAR(TO_DATE(t1.order_date,'yyyy-mm-dd'),'yyyymm') = t3.order_month
    AND     t1.brand = t3.brand
    AND     NULLIF(t1.activity_name,'-') = NULLIF(t3.activity_name,'-')
    AND     t1.collect_province = t3.standard_province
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
        ,activity_expense * 1.06 AS activity_expense_with_tax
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
FROM    elem_data