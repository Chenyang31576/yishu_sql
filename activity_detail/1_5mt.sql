-- =====================================================
-- CTE1：mt_info - 清洗层 + 业务逻辑（2层结构）
-- 子查询：字段重命名 + 数据清洗
-- 外层：CASE WHEN业务逻辑 + 指标计算
-- =====================================================
WITH mt_info AS (
    SELECT 
        t.brand,
        '美团' AS platform,
        t.order_month,
        t.order_date,
        t.order_id,
        t.order_create_time,
        t.order_finish_time,
        t.order_type,
        t.activity_type,
        t.activity_name,
        -- 券名称(业务逻辑)
        CASE 
            WHEN t.brand = '百事食品' THEN 
                CASE 
                    WHEN t.coupon_group LIKE '%券%' THEN CONCAT('满',t.coupon_threshold,'减',t.coupon_face_value)
                    WHEN t.coupon_group LIKE '%折扣%' THEN (
                            CASE 
                                WHEN LENGTH(ROUND((1 - t.activity_expense / t.activity_gmv),2)) > 3 THEN CONCAT('折扣-',CAST(FLOOR(ROUND((1 - t.activity_expense / t.activity_gmv),2) * 100) AS STRING),'折')
                                WHEN LENGTH(ROUND((1 - t.activity_expense / t.activity_gmv),2)) = 3 THEN CONCAT('折扣-',CAST(FLOOR(ROUND((1 - t.activity_expense / t.activity_gmv),2) * 10) AS STRING),'折')
                                ELSE '无折扣'
                            END
                        )
                    WHEN t.coupon_group LIKE '%单品减运费%' OR t.coupon_group LIKE '%单品减运%' THEN '单品减运费'
                    WHEN t.coupon_group LIKE '%N件优惠%' OR t.coupon_group LIKE '%X件优惠%' THEN 'N件优惠'
                    WHEN t.coupon_group LIKE '%加价购%' THEN '加价购'
                    ELSE COALESCE(t.coupon_group,'其他')
                END
            ELSE 
                CASE 
                    WHEN t.coupon_group LIKE '%券%' THEN CONCAT('满',t.coupon_threshold,'减',t.coupon_face_value)
                    WHEN t.coupon_group NOT LIKE '%券%' THEN t.coupon_group
                    ELSE ''
                END
        END AS coupon_name,
        t.coupon_threshold,
        t.coupon_face_value,
        t.channel_name,
        t.store_name,
        t.province,
        t.city,
        t.upc_code,
        -- price(业务逻辑)
        CASE 
            WHEN t.order_date < '2025-06-01' THEN t.original_price 
            ELSE t.original_price / t.discounted_sales_num 
        END AS price,
        -- sales_volume(业务逻辑)
        CASE 
            WHEN t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.discounted_sales_num
            ELSE t.sales_order_num
        END AS sales_volume,
        t.activity_gmv,
        t.activity_expense,
        t.coupon_group,
        t.expense_party,
        -- coupon_discount(业务逻辑)
        CAST(((CASE 
                -- 科赴品牌规则
                WHEN t.brand = '科赴' AND t.coupon_group LIKE '%券%' AND t.coupon_threshold <> 0 THEN t.coupon_face_value / t.coupon_threshold
                WHEN t.brand = '科赴' AND t.coupon_group LIKE '%券%' AND t.coupon_threshold = 0 THEN 1
                WHEN t.brand = '科赴' AND NOT CAST(t.coupon_threshold AS STRING) REGEXP '^-?[0-9]+(\.[0-9]+)?$' THEN t.activity_expense / t.activity_gmv
                -- 其他品牌规则
                WHEN t.brand != '科赴' AND (t.coupon_threshold IS NOT NULL AND t.coupon_threshold <> 0) THEN 1 - (t.coupon_face_value / t.coupon_threshold)
                WHEN t.brand != '科赴' AND t.coupon_threshold = 0 THEN 1
                WHEN t.brand != '科赴' AND t.coupon_threshold IS NULL THEN 
                    IF(COALESCE(t.activity_gmv, 0) = 0, NULL, 1 - (t.activity_expense / t.activity_gmv))
                ELSE 'Others'
            END)) AS STRING) AS coupon_discount,
        t.collect_product_name,
        t.discounted_sales_num,
        t.sales_order_num,
        t.activity_attribution,
        t.settlement_entity,
        t.create_coupon_type,
        t.expense_group,
        t.campaign_name,
        t.ds
    FROM (
            -- 子查询：字段重命名 + 数据清洗（含activity_gmv计算）
            SELECT 
                brand_partner AS brand,
                NULL AS order_month,
                date AS order_date,
                order_number_sha256 AS order_id,
                order_time AS order_create_time,
                settlement_time AS order_finish_time,
                settlement_type AS order_type,
                coupon_name AS activity_type,
                COALESCE(activity_attribution,'-') AS activity_name,
                coupon_threshold,
                coupon_amount AS coupon_face_value,
                retailer_name AS channel_name,
                store_name,
                province,
                city,
                upc_code,
                original_price,
                -- activity_gmv计算(数据清洗)
                CASE 
                    WHEN date < '2025-06-01' THEN
                        CASE 
                            WHEN settlement_type = '逆向' AND brand_partner IN ('可口可乐', '科赴', '百事食品', '青岛啤酒', '太太乐') 
                            THEN original_price * -1 * discounted_sales_num
                            WHEN settlement_type = '正向' AND brand_partner IN ('可口可乐', '科赴', '百事食品', '青岛啤酒', '太太乐') 
                            THEN original_price * discounted_sales_num
                            WHEN settlement_type = '逆向' AND brand_partner IN ('通用磨坊', '亿滋', '好来', '爱茉莉', '佳沛', '海天', '保乐力加', '费列罗', '荷美尔', '养乐多', '雪花啤酒', '佳能', '清风', '蒙牛冰品', '恒顺', '蒙牛低温', '李子园', '露乐', '雪花', '上好佳', '若羽臣', '三养','圣农') 
                            THEN original_price * -1 * sales_order_num 
                            WHEN settlement_type = '正向' AND brand_partner IN ('通用磨坊', '亿滋', '好来', '爱茉莉', '佳沛', '海天', '保乐力加', '费列罗', '荷美尔', '养乐多', '雪花啤酒', '佳能', '清风', '蒙牛冰品', '恒顺', '蒙牛低温', '李子园', '露乐', '雪花', '上好佳', '若羽臣', '三养','圣农') 
                            THEN original_price * sales_order_num
                            WHEN settlement_type = '逆向' THEN original_price * -1 * sales_order_num 
                            WHEN settlement_type = '正向' THEN original_price * sales_order_num
                            ELSE 0  
                        END 
                    WHEN date >= '2025-06-01' THEN 
                        CASE 
                            WHEN settlement_type = '逆向' THEN original_price * -1
                            WHEN settlement_type = '正向' THEN original_price 
                            ELSE original_price  
                        END 
                    ELSE original_price
                END AS activity_gmv,
                subsidy_amount AS activity_expense,
                COALESCE(sheet_name,'为空') AS coupon_group,
                expense_attribution AS expense_party,
                sku_name AS collect_product_name,
                discounted_sales_num,
                sales_order_num,
                COALESCE(activity_attribution,'-') AS activity_attribution,
                settlement_entity,
                create_coupon_type,
                expense_group,
                campaign_name,
                ds
            FROM dwp_prd.dwd_mt_activity_detail_info_d
            WHERE ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
        ) t
),

-- =====================================================
-- CTE2：mt_data - 关联维表 + 业务逻辑计算
-- =====================================================
mt_data AS (
    SELECT  a.brand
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
            ,a.coupon_threshold
            ,a.coupon_face_value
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
            ,a.coupon_name
            -- 券类型(业务逻辑)
            ,CASE 
                -- 可口可乐美团专用规则（独立于coupon_discount）
                WHEN a.brand = '可口可乐' THEN
                    CASE 
                        WHEN a.activity_type REGEXP '冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|芬达|柠檬道|爆锐耐力|阳光|芬达|小宇宙|酷儿|醒目|水动乐' THEN '品牌券'
                        WHEN a.activity_type LIKE '%运%' AND a.activity_type REGEXP '[^冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|芬达|柠檬道|爆锐耐力|阳光|芬达|小宇宙|酷儿|醒目|水动乐]' THEN '运费券'
                        WHEN a.coupon_group LIKE '%加%购%' THEN '加价购'
                        WHEN a.coupon_group LIKE '%第%件%' THEN '第n件优惠'
                        WHEN a.coupon_group LIKE 'n件优惠%' OR a.coupon_group LIKE '%N件优惠%' THEN 'n件优惠'
                        WHEN a.coupon_group LIKE '%单品折扣%' OR a.coupon_group LIKE '%折扣%' THEN '单品折扣'
                        WHEN a.coupon_group LIKE '%件%折%' OR a.coupon_group LIKE '%X件优惠%' THEN 'X件N折'
                        ELSE '联合券'
                    END
                -- 其他品牌依赖coupon_discount
                WHEN a.coupon_discount != 'Others' THEN 
                    CASE   
                        WHEN a.brand = '科赴' THEN  
                            CASE 
                                WHEN a.coupon_group LIKE '%券%' AND a.coupon_discount >= 0.4 THEN 'co-invest'
                                WHEN a.coupon_group LIKE '%券%' AND a.coupon_discount <= 0.4 AND a.activity_type REGEXP '大宝|OB|艾惟诺|李施德林|可伶可俐|强生|科赴|强生婴儿|露得清|城野医生|强生美肌|露比黎登|嗳呵' THEN 'coupon-brand'
                                WHEN (a.coupon_group LIKE '%运%' OR a.activity_type LIKE '%运%') THEN 'Shipment'
                                WHEN (a.coupon_group LIKE 'n件优惠%' OR a.coupon_group LIKE '%N件优惠%' OR a.coupon_group LIKE '%加价购%' OR a.coupon_group LIKE '%折扣%' OR a.coupon_group LIKE '%件%折%') AND a.brand = '科赴' THEN 'Others'
                                ELSE 'coupon-joint' 
                            END  
                        ELSE
                            CASE 
                                WHEN (a.coupon_group LIKE '%运%' OR a.activity_type LIKE '%运费%') THEN '运费券'
                                WHEN a.coupon_group REGEXP '折扣|单品折扣|折扣品|单品秒杀' THEN '单品折扣'
                                WHEN a.coupon_group REGEXP 'N件优惠|第N件优惠|X件N折|多件多折|X件优惠' THEN '多件多折'
                                WHEN a.coupon_group REGEXP '加价购|加购价' THEN '加价购'
                                WHEN (a.coupon_group LIKE '%券%' AND a.create_coupon_type LIKE '%自建%') 
                                    OR (a.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(a.coupon_discount AS DECIMAL(38, 18)) >= 0.69 AND a.brand_name IS NOT NULL AND a.coupon_name NOT LIKE '%运%')
                                    OR a.create_coupon_type = '智能促销' THEN '品牌券'
                                WHEN (a.coupon_group LIKE '%券%' AND (a.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(a.coupon_discount AS DECIMAL(38, 18)) < 0.66)) THEN '混补券'
                                WHEN a.coupon_group LIKE '%券%' THEN '联合券'
                                ELSE a.coupon_group
                            END
                    END
                ELSE 'Others' 
            END AS coupon_type
            ,a.coupon_group
            ,a.expense_party
            ,a.expense_group
            ,a.coupon_name_non_coupon
            ,a.coupon_discount
            ,a.collect_product_name
            ,a.discounted_sales_num
            ,a.sales_order_num
            ,a.activity_attribution
            ,a.settlement_entity
            ,a.create_coupon_type
            ,a.campaign_name
            ,NULL AS brand_bear_pct
            ,a.ds
    FROM    (
                -- 子查询：关联维表 + 字段清洗
                SELECT  t1.brand
                        ,t1.platform
                        ,t1.order_month
                        ,t1.order_date
                        ,t1.order_id
                        ,t1.order_create_time
                        ,t1.order_finish_time
                        ,t1.order_type
                        ,t1.activity_type
                        ,t1.activity_name
                        ,t1.coupon_name
                        ,t1.coupon_threshold
                        ,t1.coupon_face_value
                        ,t1.channel_name
                        ,t1.store_name
                        ,t1.province
                        ,t1.city
                        ,t1.upc_code
                        ,t1.price
                        -- sales_volume正负处理
                        ,CASE WHEN t1.order_type = '正向' THEN t1.sales_volume
                              WHEN t1.order_type = '逆向' THEN t1.sales_volume * -1
                              ELSE t1.sales_volume
                         END AS sales_volume
                        ,t1.activity_gmv
                        ,t1.activity_expense
                        ,t1.coupon_group
                        -- expense_party条件选择
                        ,CASE WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_party
                              ELSE t3.expense_party
                        END AS expense_party
                        -- expense_group条件选择
                        ,CASE WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_group
                              ELSE t3.expense_group
                        END AS expense_group
                        ,NULL AS coupon_name_non_coupon
                        ,t1.coupon_discount
                        ,t1.collect_product_name
                        ,t1.discounted_sales_num
                        ,t1.sales_order_num
                        ,t1.activity_attribution
                        ,t1.settlement_entity
                        ,t1.create_coupon_type
                        ,t1.campaign_name
                        ,t2.brand_name
                        ,t1.ds
                FROM    mt_info t1
                LEFT JOIN dwp_prd.dim_marketing_brand_id_name t2 
                ON t1.activity_type = t2.brand_name 
                LEFT JOIN   (
                                SELECT  DISTINCT order_month
                                        ,brand
                                        ,activity_name
                                        ,activity_type
                                        ,expense_group
                                        ,expense_party
                                        ,standard_province
                                FROM    dwp_prd.dim_t_datatable_coca_coupon_info
                            ) t3
                ON      TO_CHAR(TO_DATE(t1.order_date,'yyyy-mm-dd'),'yyyyMM') = t3.order_month
                AND     t1.brand = t3.brand
                AND     IF(t1.activity_name='-','',t1.activity_name) = IF(t3.activity_name='-','',t3.activity_name)
                AND     t1.activity_type = t3.activity_type
                AND     t1.province = t3.standard_province
                WHERE   t1.coupon_group LIKE '%券%'
                UNION ALL
                SELECT  t1.brand
                        ,t1.platform
                        ,t1.order_month
                        ,t1.order_date
                        ,t1.order_id
                        ,t1.order_create_time
                        ,t1.order_finish_time
                        ,t1.order_type
                        ,t1.activity_type
                        ,t1.activity_name
                        ,t1.coupon_name
                        ,t1.coupon_threshold
                        ,t1.coupon_face_value
                        ,t1.channel_name
                        ,t1.store_name
                        ,t1.province
                        ,t1.city
                        ,t1.upc_code
                        ,t1.price
                        -- sales_volume正负处理
                        ,CASE WHEN t1.order_type = '正向' THEN t1.sales_volume
                              WHEN t1.order_type = '逆向' THEN t1.sales_volume * -1
                              ELSE t1.sales_volume
                         END AS sales_volume
                        ,t1.activity_gmv
                        ,t1.activity_expense
                        ,t1.coupon_group
                        -- expense_party条件选择
                        ,CASE WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_party
                              ELSE t3.expense_party
                        END AS expense_party
                        -- expense_group条件选择
                        ,CASE WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_group
                              ELSE t3.expense_group
                        END AS expense_group
                        ,t3.activity_type AS coupon_name_non_coupon
                        ,t1.coupon_discount
                        ,t1.collect_product_name
                        ,t1.discounted_sales_num
                        ,t1.sales_order_num
                        ,t1.activity_attribution
                        ,t1.settlement_entity
                        ,t1.create_coupon_type
                        ,t1.campaign_name
                        ,t2.brand_name
                        ,t1.ds
                FROM    mt_info t1
                LEFT JOIN dwp_prd.dim_marketing_brand_id_name t2 
                ON t1.activity_type = t2.brand_name 
                LEFT JOIN   (
                                SELECT  DISTINCT order_month
                                        ,brand
                                        ,collect_mechanism_type
                                        ,activity_name
                                        ,activity_type
                                        ,collect_upc
                                        ,expense_group
                                        ,expense_party
                                        ,standard_province
                                FROM    dwp_prd.dim_t_datatable_coca_coupon_info
                            ) t3
                ON      TO_CHAR(TO_DATE(t1.order_date,'yyyy-mm-dd'),'yyyyMM') = t3.order_month
                AND     t1.upc_code = t3.collect_upc
                AND     t1.brand = t3.brand
                AND     IF(t1.activity_name='-','',t1.activity_name) = IF(t3.activity_name='-','',t3.activity_name)
                AND     t1.coupon_group = t3.collect_mechanism_type
                AND     t1.province = t3.standard_province
                WHERE   t1.coupon_group NOT LIKE '%券%'
            ) a
)

-- =====================================================
-- 最终输出（纯透传）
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
FROM    mt_data