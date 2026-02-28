--odps sql 
--********************************************************************--
--author: 陈扬
--create time: 2026-02-27 17:58:30
--pm:
--prd: 
--comment: 多平台活动明细数据整合层
--********************************************************************--

-- ============================================================================================
-- 【SQL概述】
-- 目标表：dwd_activity_multi_platform_basic_full_d（多平台活动明细宽表）
-- 整合美团、饿了么、多点、京东到家、淘鲜达5个平台的促销活动数据
--
-- 【CTE结构】
-- mt_info      → 美团数据清洗层
-- mt_data      → 美团数据关联层
-- elem_data    → 饿了么数据处理
-- jddj_data    → 京东到家数据处理
-- txd_data     → 淘鲜达数据处理
-- duodian_data → 多点数据处理
--
-- 【UNION ALL输出顺序】美团 → 饿了么 → 京东到家 → 淘鲜达 → 多点
-- ============================================================================================


INSERT OVERWRITE TABLE dwd_activity_multi_platform_basic_full_d PARTITION(ds)

-- CTE1：mt_info - 美团数据清洗层
-- 原表：dwp_prd.dwd_mt_activity_detail_info_d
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
        CASE 
            WHEN t.order_date < '2025-06-01' THEN t.original_price 
            ELSE t.original_price / t.discounted_sales_num 
        END AS price,
        CASE 
            WHEN t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.discounted_sales_num
            ELSE t.sales_order_num
        END AS sales_volume,
        t.activity_gmv,
        t.activity_expense,
        t.coupon_group,
        t.expense_party,
        CAST(((CASE
                WHEN t.brand = '科赴' AND t.coupon_group LIKE '%券%' AND t.coupon_threshold <> 0 THEN t.coupon_face_value / t.coupon_threshold
                WHEN t.brand = '科赴' AND t.coupon_group LIKE '%券%' AND t.coupon_threshold = 0 THEN 1
                WHEN t.brand = '科赴' AND NOT CAST(t.coupon_threshold AS STRING) REGEXP '^-?[0-9]+(\.[0-9]+)?$' THEN t.activity_expense / t.activity_gmv
                -- 其他品牌规则
                WHEN t.brand != '科赴' AND (t.coupon_threshold IS NOT NULL AND t.coupon_threshold <> 0) THEN 1 - (t.coupon_face_value / t.coupon_threshold)
                WHEN t.brand != '科赴' AND t.coupon_threshold = 0 THEN 1
                WHEN t.brand != '科赴' AND t.coupon_threshold IS NULL THEN 
                    -- 处理除零错误
                    IF(
                        (CASE 
                            WHEN t.order_type = '逆向' AND t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.original_price * -1 * t.discounted_sales_num
                            WHEN t.order_type = '正向' AND t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.original_price * t.discounted_sales_num
                            WHEN t.order_type = '逆向' AND t.brand IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN t.original_price * -1 * t.sales_order_num
                            WHEN t.order_type = '正向' AND t.brand IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN t.original_price * t.sales_order_num
                            ELSE 0
                        END) = 0, 
                        NULL, 
                        1 - (t.activity_expense / 
                            (CASE 
                                WHEN t.order_type = '逆向' AND t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.original_price * -1 * t.discounted_sales_num
                                WHEN t.order_type = '正向' AND t.brand IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN t.original_price * t.discounted_sales_num
                                WHEN t.order_type = '逆向' AND t.brand IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN t.original_price * -1 * t.sales_order_num
                                WHEN t.order_type = '正向' AND t.brand IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN t.original_price * t.sales_order_num
                                ELSE 0
                            END)
                        )
                    )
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

-- CTE2：mt_data - 美团数据关联层
-- 原表：mt_info
-- 关联表：dim_marketing_brand_id_name, dim_t_datatable_coca_coupon_info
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
            ,CASE 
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
                        WHEN a.brand NOT IN ('科赴','可口可乐') THEN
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
                        ELSE '未知品牌或规则'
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
                -- 关联品牌名称维表（判断券类型用）
                LEFT JOIN dwp_prd.dim_marketing_brand_id_name t2 
                ON t1.activity_type = t2.brand_name 
                -- 关联可口可乐券信息维表（获取费用相关字段）
                -- 关联条件：月份+品牌+活动名+活动类型+省份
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







 
-- CTE3：elem_data - 饿了么数据处理
-- 原表：dwp_prd.dwd_ele_activity_detail_info_d
-- 关联表：dim_t_datatable_elm_kefu_coupon_discount_list, dim_t_datatable_coca_coupon_info
,elem_data AS (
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
            ,CAST(CASE WHEN t1.brand = '科赴' THEN t2.coupon_threshold
                       ELSE t1.extracted_threshold
            END AS DECIMAL(38,18)) AS coupon_threshold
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
            ,CONCAT('满',
                CASE WHEN t1.brand = '科赴' THEN t2.coupon_threshold
                     ELSE t1.extracted_threshold
                END,
                '减',
                CASE WHEN t1.brand = '科赴' THEN t2.coupon_face_value
                     ELSE t1.extracted_face_value
                END) AS coupon_name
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
            ,CAST(CASE
                WHEN t1.brand = '科赴'
                    AND t1.coupon_group IN ('商品满减券','品牌联盟券','超级品牌券')
                    AND t2.coupon_threshold <> 0 THEN
                    t2.coupon_face_value / t2.coupon_threshold
                WHEN t1.brand = '科赴'
                    AND t1.coupon_group IN ('商品满减券','品牌联盟券','超级品牌券')
                    AND t2.coupon_threshold = 0 THEN
                    1
                WHEN t1.brand != '科赴' THEN
                    -- 完全复制原版逻辑，保持 INT/INT 除法行为
                    CASE
                        WHEN (t1.extracted_threshold + 0) > 0 THEN
                            CASE
                                WHEN t1.extracted_threshold = 0 THEN 1
                                ELSE 1 - (t1.extracted_face_value / t1.extracted_threshold)
                            END
                        WHEN (t1.extracted_threshold + 0) = 0 THEN 1
                        ELSE
                            CASE
                                WHEN t1.activity_gmv = 0 THEN 1
                                ELSE 1 - (t1.activity_expense / t1.activity_gmv)
                            END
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
    AND     IF(t1.activity_name='-','',t1.activity_name) = IF(t3.activity_name='-','',t3.activity_name)
    AND     t1.collect_province = t3.standard_province
)

-- CTE4：jddj_data - 京东到家数据处理
-- 原表：dwp_prd.dwd_jddj_activity_detail_info_d
-- 关联表：dim_shop_code_info
,jddj_data AS (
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
            ,CAST(a.coupon_threshold AS DECIMAL(38,18)) AS coupon_threshold
            ,CAST(a.coupon_face_value AS DECIMAL(38,18)) AS coupon_face_value
            ,a.channel_name
            ,a.store_name
            ,a.province AS collect_province
            ,a.city AS collect_city
            ,a.upc_code AS collect_upc
            ,a.price
            ,a.sales_volume
            ,a.activity_gmv
            ,a.activity_expense
            ,a.coupon_name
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
            ,CASE   
                WHEN a.brand = '科赴' AND a.coupon_threshold <> 0 THEN a.coupon_face_value / a.coupon_threshold
                WHEN a.brand = '科赴' AND a.coupon_threshold = 0 THEN 1
                -- 其他品牌规则
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NOT NULL AND a.coupon_threshold <> 0 THEN 1 - (a.coupon_face_value / a.coupon_threshold)
                WHEN a.brand <> '科赴' AND a.coupon_threshold = 0 THEN 1
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NULL THEN 
                    CASE 
                        WHEN a.activity_gmv = 0 OR a.activity_gmv IS NULL THEN 1  -- 防止除以零
                        ELSE 1 - (a.activity_expense / a.activity_gmv)
                    END
                ELSE 'Others'
            END AS coupon_discount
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
                FROM    (
                            SELECT  *
                            FROM    dwp_prd.dwd_jddj_activity_detail_info_d
                            WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
                        ) t1
                LEFT JOIN (
                    SELECT  kone1
                            ,MAX(shop_name) AS shop_name
                    FROM    dwp_prd.dim_shop_code_info 
                    GROUP BY kone1
                ) t2
                ON      t1.k1 = t2.kone1
                LEFT JOIN ( 
                    SELECT  kone2
                            ,MAX(store_name) AS store_name
                    FROM    dwp_prd.dim_shop_code_info 
                    GROUP BY kone2
                ) t3
                ON      t1.k2 = t3.kone2
            ) a
)

-- CTE5：txd_data - 淘鲜达数据处理
-- 原表：dwp_prd.dwd_txd_activity_detail_info_d
-- 关联表：dim_t_datatable_elm_kefu_coupon_discount_list
,txd_data AS (
    SELECT  a.brand
            ,CASE WHEN a.ds >= '20240101' AND a.brand IN ('圣农') THEN '饿了么' 
                  WHEN a.ds >= '20250701' AND a.brand IN ('太太乐','上好佳','好来') THEN '饿了么' 
                  WHEN a.ds >= '20250801' AND a.brand IN ('优诺','雪花','雀巢','科赴') THEN '饿了么' 
                  ELSE '淘鲜达' 
            END AS platform
            ,a.order_month
            ,a.order_date
            ,a.order_id
            ,a.order_create_time
            ,a.order_finish_time
            ,a.order_type
            ,a.activity_type
            ,a.activity_name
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
            -- 券名称(业务逻辑)
            ,CONCAT('满',
                CASE 
                    WHEN a.brand = '科赴' THEN b.coupon_threshold
                    WHEN a.brand != '科赴' THEN a.extracted_threshold
                    ELSE '0'
                END,
                '减',
                CASE 
                    WHEN a.brand != '科赴' THEN a.extracted_face_value
                    ELSE '0'
                END
            ) AS coupon_name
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
            ,CAST(CASE 
                WHEN a.brand = '科赴'
                    AND (a.activity_type = '联合品牌券'
                    OR a.activity_type LIKE '%三方混补联合品牌券%'
                    OR a.activity_type LIKE '%三方混补商品券%'
                    OR a.activity_type LIKE '%淘鲜达新商品券%'
                    OR a.activity_type LIKE '%运%'
                    OR a.activity_type LIKE '%商品券%')
                    AND b.coupon_threshold <> 0 THEN b.coupon_face_value / b.coupon_threshold
                WHEN a.brand = '科赴'
                    AND (a.activity_type = '联合品牌券'
                    OR a.activity_type LIKE '%三方混补联合品牌券%'
                    OR a.activity_type LIKE '%三方混补商品券%'
                    OR a.activity_type LIKE '%淘鲜达新商品券%'
                    OR a.activity_type LIKE '%运%'
                    OR a.activity_type LIKE '%商品券%')
                    AND b.coupon_threshold = 0 THEN 1
                WHEN a.brand != '科赴' THEN 
                    -- 完全复制原版逻辑
                    CASE 
                        WHEN a.extracted_threshold IS NOT NULL AND a.extracted_threshold <> 0 
                            THEN 1 - (a.extracted_face_value / a.extracted_threshold)
                        WHEN a.extracted_threshold = 0 THEN 1
                        ELSE CASE 
                                WHEN a.activity_gmv = 0 OR a.activity_gmv IS NULL THEN 1
                                ELSE 1 - (a.activity_expense / a.activity_gmv)
                             END
                    END
                ELSE 'Others'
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

-- CTE6：duodian_data - 多点数据处理
-- 原表：dwp_prd.dwd_dmall_activity_detail_info_d
-- 关联表：无
,duodian_data AS (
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
            ,CASE   
                WHEN a.brand = '科赴' AND a.coupon_threshold <> 0 THEN a.coupon_face_value / a.coupon_threshold
                WHEN a.brand = '科赴' AND a.coupon_threshold = 0 THEN 1
                -- 其他品牌规则
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NOT NULL AND a.coupon_threshold <> 0 THEN 1 - (a.coupon_face_value / a.coupon_threshold)
                WHEN a.brand <> '科赴' AND a.coupon_threshold = 0 THEN 1
                WHEN a.brand <> '科赴' AND a.coupon_threshold IS NULL THEN 
                    CASE 
                        WHEN a.activity_gmv IS NULL OR a.activity_gmv = 0 THEN 1  -- 处理 gmv 为 0 或 NULL 的情况
                        ELSE 1 - (a.activity_expense / a.activity_gmv)
                    END
                ELSE 'Others'
            END AS coupon_discount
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
                        ,CASE WHEN coupon_batch_desc RLIKE '满.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'满(\\d+(\\.\\d+)?)',1)  AS INT)
                              WHEN coupon_batch_desc RLIKE '.*减' 
                                  THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'(\\d+(\\.\\d+)?)减',1) AS INT)
                              WHEN coupon_batch_desc RLIKE '.*现金券' THEN 0
                              WHEN coupon_batch_desc RLIKE '.*无门槛券' THEN 0
                              ELSE 0
                        END AS coupon_threshold
                        -- 【coupon_face_value 券面额】正则提取规则：
                        -- "满X减Y" / "X减Y" → 提取Y（减后的数字）
                        -- "X元现金券/无门槛券" → 提取X（元前的数字）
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

-- 最终输出：UNION ALL合并5个平台数据
-- 输出顺序：美团 → 饿了么 → 京东到家 → 淘鲜达 → 多点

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
        ,coupon_name AS collect_coupon_name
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
FROM (
    -- 【美团平台数据】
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

    UNION ALL

    -- 【饿了么平台数据】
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

    UNION ALL

    -- 【京东到家平台数据】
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

    UNION ALL

    -- 【淘鲜达平台数据】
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

    UNION ALL

    -- 【多点平台数据】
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
) t