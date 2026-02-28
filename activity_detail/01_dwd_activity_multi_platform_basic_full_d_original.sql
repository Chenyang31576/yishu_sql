-- ********************************************************************--
-- author:陈扬
-- create time:2026-02-03 18:18:01
-- ********************************************************************--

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
            WHEN brand = '百事食品' THEN 
                CASE 
                    WHEN t.coupon_group LIKE '%券%' THEN CONCAT('满',t.coupon_threshold,'减',t.coupon_face_value)
                    WHEN t.coupon_group LIKE '%折扣%' THEN (
                            CASE 
                                WHEN LENGTH(round((1 - t.activity_expense / t.activity_gmv),2)) > 3 THEN CONCAT('折扣-',CAST(FLOOR(round((1 - t.activity_expense / t.activity_gmv),2) * 100) AS STRING),'折')
                                WHEN LENGTH(round((1 - t.activity_expense / t.activity_gmv),2)) = 3 THEN CONCAT('折扣-',CAST(FLOOR(round((1 - t.activity_expense / t.activity_gmv),2) * 10) AS STRING),'折')
                                ELSE '无折扣'
                            END
                        )
                    WHEN (
                            t.coupon_group LIKE '%单品减运费%' OR t.coupon_group LIKE '%单品减运%'
                        ) THEN '单品减运费'
                    WHEN (t.coupon_group LIKE '%N件优惠%' OR t.coupon_group LIKE   '%X件优惠%') THEN 'N件优惠'
                    WHEN t.coupon_group LIKE '%加价购%' THEN '加价购'
                    ELSE COALESCE(t.coupon_group,'其他')
                END
            ELSE 
                CASE 
                    WHEN t.coupon_group LIKE '%券%' THEN 
                        CASE 
                            WHEN brand = '可口可乐' THEN CONCAT('满',t.coupon_threshold,'减',t.coupon_face_value)
                            ELSE CONCAT('满',t.coupon_threshold,'减',t.coupon_face_value)
                        END
                    WHEN t.coupon_group NOT LIKE '%券%' THEN t.coupon_group
                    ELSE ''
                END
        END AS coupon_name, -- 券名称
        t.coupon_threshold,
        t.coupon_face_value,
        t.channel_name,
        t.store_name,
        t.province,
        t.city,
        t.upc_code,
        t.price,
        t.sales_volume,
        t.activity_gmv,
        t.activity_expense,
        t.coupon_group,
        t.expense_party,
        t.coupon_discount,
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
                a.brand_partner AS brand, -- 合印品牌方
                NULL AS order_month, -- 账单归属月
                a.date AS order_date, -- 订单日期
                a.order_number_sha256 AS order_id, -- 订单号
                a.order_time AS order_create_time, -- 订单创建时间
                a.settlement_time AS order_finish_time, -- 订单完成时间
                a.settlement_type AS order_type, -- 订单类型
                a.coupon_name AS activity_type, -- 活动类型
                COALESCE(a.activity_attribution,'-') AS activity_name, -- 活动名称
                a.coupon_threshold, -- 券门槛
                a.coupon_amount AS coupon_face_value, -- 券面额
                a.retailer_name AS channel_name, -- 供应商名称
                a.store_name, -- 门店名称
                a.province, -- 省份
                a.city, -- 城市
                a.upc_code, -- upc_code
                CASE WHEN a.date <'2025-06-01' THEN a.original_price ELSE a.original_price / a.discounted_sales_num END AS price,
                CASE 
                    WHEN a.brand_partner IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN a.discounted_sales_num
                    WHEN a.brand_partner IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN a.sales_order_num
                    ELSE a.sales_order_num
                END AS sales_volume, -- 商品数量
                -- CASE WHEN date < '2025-06-01' THEN
                -- CASE 
                -- WHEN settlement_type = '逆向' AND brand_partner IN ('可口可乐', '科赴', '百事食品', '青岛啤酒', '太太乐') 
                -- THEN original_price * -1 * discounted_sales_num
                -- WHEN settlement_type = '正向' AND brand_partner IN ('可口可乐', '科赴', '百事食品', '青岛啤酒', '太太乐') 
                -- THEN original_price * discounted_sales_num
                -- WHEN settlement_type = '逆向' AND brand_partner IN ('通用磨坊', '亿滋', '好来', '爱茉莉', '佳沛', '海天', '保乐力加', '费列罗', '荷美尔', '养乐多', '雪花啤酒', '佳能', '清风', '蒙牛冰品', '恒顺', '蒙牛低温', '李子园', '露乐', '雪花', '上好佳', '若羽臣', '三养','圣农') 
                -- THEN original_price * -1 * sales_order_num 
                -- WHEN settlement_type = '正向' AND brand_partner IN ('通用磨坊', '亿滋', '好来', '爱茉莉', '佳沛', '海天', '保乐力加', '费列罗', '荷美尔', '养乐多', '雪花啤酒', '佳能', '清风', '蒙牛冰品', '恒顺', '蒙牛低温', '李子园', '露乐', '雪花', '上好佳', '若羽臣', '三养','圣农') 
                -- THEN original_price * sales_order_num
                -- ELSE 0  
                -- END 
                -- ELSE original_price 
                -- END AS activity_gmv
                a.activity_gmv2 as activity_gmv,
                a.subsidy_amount AS activity_expense, -- 活动费用(未税)
                COALESCE(a.sheet_name,'为空') AS coupon_group,
                a.expense_attribution AS expense_party,
                CAST(((CASE 
                        -- 科赴品牌规则
                        WHEN a.brand_partner = '科赴' AND a.sheet_name like '%券%' AND a.coupon_threshold <> 0 THEN a.coupon_amount / a.coupon_threshold
                        WHEN a.brand_partner = '科赴' AND a.sheet_name like '%券%' AND a.coupon_threshold = 0 THEN 1
                        WHEN a.brand_partner = '科赴' AND NOT CAST(a.coupon_threshold AS STRING) REGEXP '^-?[0-9]+(\.[0-9]+)?$'  THEN a.subsidy_amount/a.activity_gmv2
                        -- WHEN a.brand_partner = '科赴' AND a.coupon_threshold IS NULL  THEN a.subsidy_amount/a.activity_gmv2
                        
                        -- 其他品牌规则
                        WHEN a.brand_partner != '科赴' AND (a.coupon_threshold IS NOT NULL AND a.coupon_threshold <> 0) THEN 1 - (a.coupon_amount / a.coupon_threshold)
                        WHEN a.brand_partner != '科赴' AND a.coupon_threshold = 0 THEN 1
                        WHEN a.brand_partner != '科赴' AND a.coupon_threshold IS NULL THEN 
                            -- 处理除零错误
                            IF(
                                (CASE 
                                    WHEN a.settlement_type = '逆向' AND a.brand_partner IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN a.original_price * -1 * a.discounted_sales_num
                                    WHEN a.settlement_type = '正向' AND a.brand_partner IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN a.original_price * a.discounted_sales_num
                                    WHEN a.settlement_type = '逆向' AND a.brand_partner IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN a.original_price * -1 * a.sales_order_num
                                    WHEN a.settlement_type = '正向' AND a.brand_partner IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN a.original_price * a.sales_order_num
                                    ELSE 0
                                END) = 0, 
                                NULL, 
                                1 - (a.subsidy_amount / 
                                    (CASE 
                                        WHEN a.settlement_type = '逆向' AND a.brand_partner IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN a.original_price * -1 * a.discounted_sales_num
                                        WHEN a.settlement_type = '正向' AND a.brand_partner IN ('可口可乐','科赴','百事食品','青岛啤酒','太太乐') THEN a.original_price * a.discounted_sales_num
                                        WHEN a.settlement_type = '逆向' AND a.brand_partner IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN a.original_price * -1 * a.sales_order_num
                                        WHEN a.settlement_type = '正向' AND a.brand_partner IN ('通用磨坊','亿滋','好来','爱茉莉','佳沛','海天','保乐力加','费列罗','荷美尔','养乐多','雪花啤酒','佳能','清风','蒙牛冰品','恒顺','蒙牛低温','李子园','露乐','雪花','上好佳','若羽臣','三养') THEN a.original_price * a.sales_order_num
                                        ELSE 0
                                    END)
                                )
                            )
                        ELSE 'Others'
                    END)) AS STRING) AS coupon_discount,
                a.sku_name AS collect_product_name,
                a.discounted_sales_num,
                a.sales_order_num,
                COALESCE(a.activity_attribution,'-') AS activity_attribution,
                a.settlement_entity,
                a.create_coupon_type,
                a.expense_group,
                a.campaign_name,
                a.ds
            FROM ( select *
                    ,CASE 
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
                                WHEN settlement_type = '逆向' 
		                        THEN original_price * -1 * sales_order_num 
		                        WHEN settlement_type = '正向' 
		                        THEN original_price * sales_order_num
		                        ELSE 0  
	                        END 
                        WHEN date >= '2025-06-01' THEN 
                            CASE 
		                        WHEN settlement_type = '逆向' 
		                        THEN original_price * -1
		                        WHEN settlement_type = '正向' 
		                        THEN original_price 
		                        ELSE original_price  
	                        END 
                        ELSE original_price
                    END AS activity_gmv2
                    FROM dwp_prd.dwd_mt_activity_detail_info_d
                    WHERE ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
                ) a
        ) t
)

,base AS (
     SELECT  a.brand -- 合印品牌方
                                            ,a.platform
                                            ,a.order_month -- 账单归属月
                                            ,a.order_date -- 订单日期
                                            ,a.order_id -- 订单号
                                            ,a.order_create_time -- 订单创建时间
                                            ,a.order_finish_time -- 订单完成时间
                                            ,a.order_type -- 订单类型
                                            ,a.activity_type -- 活动类型
                                            ,a.activity_name -- 活动名称
                                            ,CONCAT('满',CASE
                                            WHEN a.brand = '科赴' THEN  b.coupon_threshold
                                            WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                            ELSE '0'
                                            END,'减',
                                            CASE WHEN a.brand = '科赴' THEN b.coupon_face_value
                                            WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) as int)
                                            ELSE '0'END) as coupon_name -- 券名称
                                            ,CAST(CASE   WHEN a.brand = '科赴' THEN b.coupon_threshold
                                                    ELSE CASE  WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                    ELSE '0'
                                            END
                                            END AS DECIMAL(38,18)) AS coupon_threshold -- 券门槛
                                            ,CAST(CASE   WHEN a.brand = '科赴' THEN b.coupon_face_value
                                                    ELSE CASE WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) as int)
                                                    ELSE '0'
                                            END
                                            END AS DECIMAL(38,18)) coupon_face_value -- 券面额
                                            ,a.channel_name -- 供应商名称
                                            ,a.store_name -- 门店名称
                                            ,a.province -- 省份
                                            ,a.city -- 城市
                                            ,a.upc_code -- upc_code
                                            ,a.price -- 商品单价
                                            ,a.sales_volume -- 商品数量
                                            ,a.activity_gmv -- 活动gmv
                                            ,a.activity_expense -- 活动费用(未税)
                                            ,a.coupon_group
                                            ,t3.expense_party
                                            ,t3.expense_group
                                            ,a.coupon_name_non_coupon
                                            ,CAST((CASE
                                                    WHEN a.brand = '科赴'
                                                        AND (a.coupon_group = '商品满减券'
                                                        OR a.coupon_group = '品牌联盟券'
                                                        OR a.coupon_group = '超级品牌券')
                                                        AND b.coupon_threshold <> 0 THEN
                                                    b.coupon_face_value / b.coupon_threshold
                                                    WHEN a.brand = '科赴'
                                                        AND (a.coupon_group = '商品满减券'
                                                        OR a.coupon_group = '品牌联盟券'
                                                        OR a.coupon_group = '超级品牌券')
                                                        AND b.coupon_threshold = 0 THEN
                                                    1
                                                    WHEN a.brand != '科赴' THEN
                                                    -- 非科赴品牌，从 activity_name 中提取门槛和面额
                                                    CASE
                                                    WHEN ( cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS int) ) + 0 > 0 THEN
                                                    -- 增加对分母是否为零的检查
                                                    CASE
                                                    WHEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS int) = 0 THEN
                                                    1
                                                    ELSE 1 - ( ( cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) AS int) ) / ( cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS int) ) )
                                                    END
                                                    WHEN ( cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) AS int) ) + 0 = 0 THEN
                                                    1 ELSE
                                                    CASE
                                                    WHEN a.activity_gmv = 0 THEN
                                                    1
                                                    ELSE 1 - (a.activity_expense / a.activity_gmv)
                                                    END END
                                                    ELSE 'Others'END) AS STRING) AS coupon_discount
                                            ,CASE   WHEN a.brand = '可口可乐' THEN CASE   WHEN a.brand = '可口可乐' AND a.coupon_group = '超级品牌券' THEN '品牌券'
                                                            WHEN a.brand = '可口可乐' AND a.coupon_group = '单品特价' THEN '单品折扣'
                                                            WHEN a.brand = '可口可乐' AND a.coupon_group = '品牌联盟券' THEN '联合券'
                                                            WHEN a.brand = '可口可乐' AND a.coupon_group = '全能买返消费金' THEN '买返消费金'
                                                            WHEN a.brand = '可口可乐' AND a.coupon_group IN ('商品满减券','商品满减促销') THEN '品牌券'
                                                            ELSE '联合券'
                                                    END
                                                    WHEN a.brand = '科赴' THEN CASE   WHEN a.brand = '科赴' AND a.coupon_group = '超级品牌券' THEN 'co-invest'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '商品满减券' THEN 'coupon-brand'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '单品特价' THEN 'Others'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '品牌联盟券' THEN 'coupon-joint'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '买返购物金' THEN 'Others'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '全能买返消费金' THEN 'Others'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '配送费满减券' THEN 'Shipment'
                                                            WHEN a.brand = '科赴' AND a.coupon_group = '顺手买' THEN 'Others'
                                                            ELSE 'Others'
                                                    END
                                                    WHEN a.brand not in ('科赴','可口可乐') THEN   CASE WHEN a.brand not in ('科赴','可口可乐') and  a.coupon_group = '配送费满减券'  THEN '运费券'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='第N件折扣' or a.coupon_group ='第N件特价')  THEN '多件多折'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group  like '买返')  THEN '买返购物金'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group  like '单品')  THEN '单品特价'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='一起赚')  THEN '一起赚'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='顺手买')  THEN '顺手买'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='随心配')  THEN '随心配'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='超级品牌券')  THEN '混补券'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='商品满减券' or a.coupon_group ='商品满减促销券')  THEN '品牌券'
                                                                                     WHEN a.brand not in ('科赴','可口可乐')  and  (a.coupon_group ='品牌联盟券')  THEN '联合券'
                                                                                     ELSE a.coupon_group
                                                                                     end
                                                    ELSE '未知品牌或规则'
                                            END AS coupon_type
                                            ,a.collect_product_name
                                            ,a.discounted_sales_num
                                            ,a.sales_order_num
                                            ,a.activity_attribution
                                            ,a.settlement_entity
                                            ,a.create_coupon_type
                                            ,null as campaign_name
                                            ,null as brand_bear_pct
                                            ,a.ds
                                    FROM    (
SELECT  brand_partner AS brand -- 合印品牌方
                                                        ,'饿了么' AS platform
                                                        ,NULL AS order_month -- 账单归属月
                                                        ,bill_date AS order_date -- 订单日期
                                                        ,order_number AS order_id -- 订单号
                                                        ,order_time AS order_create_time -- 订单创建时间
                                                        ,biz_time AS order_finish_time -- 订单完成时间
                                                        ,order_type -- 订单类型
                                                        ,activity_type -- 活动类型
                                                        ,activity_name -- 活动名称
                                                        ,NULL AS coupon_name -- 券名称
                                                        ,CASE   WHEN channel_name IS NULL OR channel_name = '' THEN REGEXP_REPLACE(store_name,'[\(（].*?[\)）]','')
                                                                ELSE channel_name
                                                        END AS channel_name -- 供应商名称
                                                        ,store_name -- 门店名称
                                                        ,province -- 省份
                                                        ,city -- 城市
                                                        ,upc_code -- upc_code
                                                        ,price -- 商品单价
                                                        ,sales_num AS sales_volume -- 商品数量
                                                        ,original_amount AS activity_gmv -- 活动gmv
                                                        ,subsidy_amount AS activity_expense -- 活动费用(未税)
                                                        ,activity_type AS coupon_group
                                                        ,NULL AS expense_party
                                                        ,NULL AS expense_group
                                                        ,NULL AS coupon_name_non_coupon
                                                        ,NULL AS collect_product_name
                                                        ,0 AS discounted_sales_num
                                                        ,0 AS sales_order_num
                                                        ,NULL AS activity_attribution
                                                        ,NULL AS settlement_entity
                                                        ,NULL AS create_coupon_type
                                                        ,ds
                                                FROM    dwp_prd.dwd_ele_activity_detail_info_d
                                                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
                                            ) a
                                    LEFT JOIN dwp_prd.dim_t_datatable_elm_kefu_coupon_discount_list b
                                    ON      a.brand = b.brand
                                    AND     a.activity_name = b.activity_name
                                    LEFT JOIN   (
                                                    SELECT  DISTINCT activity_name
                                                            ,order_month
                                                            ,brand
                                                            ,expense_group
                                                            ,expense_party
                                                            ,standard_province
                                                    FROM    dwp_prd.dim_t_datatable_coca_coupon_info
                                                ) t3
                                    ON      TO_CHAR(TO_DATE(a.order_date,'yyyy-mm-dd'),'yyyymm') = t3.order_month
                                    AND     a.brand = t3.brand
                                    AND      IF(a.activity_name='-','',a.activity_name) = IF(t3.activity_name='-','',t3.activity_name)
                                    AND     a.province = t3.standard_province

                                    UNION ALL
                                    SELECT  a.brand -- 合印品牌方
                                            ,a.platform
                                            ,a.order_month -- 账单归属月
                                            ,a.order_date -- 订单日期
                                            ,a.order_id -- 订单号
                                            ,a.order_create_time -- 订单创建时间
                                            ,a.order_finish_time -- 订单完成时间
                                            ,a.order_type -- 订单类型
                                            ,a.activity_type -- 活动类型
                                            ,a.activity_name -- 活动名称
                                            ,a.coupon_name -- 券名称
                                            ,CAST(a.coupon_threshold AS DECIMAL(38,18)) AS coupon_threshold -- 券门槛
                                            ,CAST(a.coupon_face_value AS DECIMAL(38,18)) AS coupon_face_value -- 券面额
                                            ,a.channel_name -- 商户名称
                                            ,a.store_name -- 门店名称
                                            ,a.province -- 省
                                            ,a.city -- 城市
                                            ,a.upc_code -- upc_code
                                            ,a.price -- 商品单价
                                            ,a.sales_volume -- 商品数量
                                            ,a.activity_gmv -- 活动gmv
                                            ,a.activity_expense -- 活动费用
                                            ,a.coupon_group
                                            ,a.expense_party
                                            ,a.expense_group
                                            ,a.coupon_name_non_coupon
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
                                            ,CASE   WHEN a.brand = '科赴'
                                                        AND (a.channel_name LIKE '%麦德龙%'
                                                        OR a.channel_name LIKE '%西格蕾%') THEN 'co-invest'
                                                    WHEN a.brand = '科赴'
                                                        AND (a.activity_name LIKE '%联合%'
                                                        OR a.activity_name LIKE '%现金%') THEN 'coupon-joint'
                                                    ELSE 'coupon-brand'
                                            END AS coupon_type
                                            ,a.collect_product_name
                                            ,a.discounted_sales_num
                                            ,a.sales_order_num
                                            ,a.activity_attribution
                                            ,a.settlement_entity
                                            ,a.create_coupon_type
                                            ,null as campaign_name
                                            ,null as brand_bear_pct
                                            ,a.ds
                                    FROM    (
                                                SELECT  brand_partner AS brand -- 合印品牌方
                                                        ,'多点' AS platform
                                                        ,order_month -- 账单归属月
                                                        ,order_date -- 订单日期
                                                        ,order_id -- 订单号
                                                        ,order_create_time -- 订单创建时间
                                                        ,order_finish_time -- 订单完成时间
                                                        ,NULL AS order_type -- 订单类型
                                                        ,coupon_type2 AS activity_type -- 活动类型
                                                        ,coupon_batch_name AS activity_name -- 活动名称
                                                        ,coupon_batch_desc AS coupon_name -- 券名称
                                                        ,CASE   WHEN coupon_batch_desc RLIKE '满.*减' THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'满(\\d+(\\.\\d+)?)',1) AS INT)
                                                                WHEN coupon_batch_desc RLIKE '.*减' THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'(\\d+(\\.\\d+)?)减',1) AS INT)
                                                                WHEN coupon_batch_desc RLIKE '.*现金券' THEN 0
                                                                WHEN coupon_batch_desc RLIKE '.*无门槛券' THEN 0
                                                                ELSE 0
                                                        END AS coupon_threshold -- 券门槛
                                                        ,CASE   WHEN coupon_batch_desc RLIKE '满.*减' THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'减(\\d+(\\.\\d+)?)',1) AS INT)
                                                                WHEN coupon_batch_desc RLIKE '.*减' THEN CAST(REGEXP_EXTRACT(coupon_batch_desc,'减(\\d+(\\.\\d+)?)',1) AS INT)
                                                                WHEN coupon_batch_desc RLIKE '.*现金券' THEN REGEXP_EXTRACT(coupon_batch_desc,'([\\d]+(\\.\\d+)?)元',1)
                                                                WHEN coupon_batch_desc RLIKE '.*无门槛券' THEN REGEXP_EXTRACT(coupon_batch_desc,'([\\d]+(\\.\\d+)?)元',1)
                                                                ELSE 0
                                                        END AS coupon_face_value -- 券面额
                                                        ,channel_name -- 商户名称
                                                        ,store_name -- 门店名称
                                                        ,NULL AS province -- 省
                                                        ,city -- 城市
                                                        ,bar_code AS upc_code -- upc_code
                                                        ,price -- 商品单价
                                                        ,sales_num AS sales_volume -- 商品数量
                                                        ,original_price AS activity_gmv -- 活动gmv
                                                        ,brand_bear_amount AS activity_expense -- 活动费用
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
                                    UNION ALL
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
                                            ,a.coupon_name
                                            ,a.coupon_threshold
                                            ,a.coupon_face_value
                                            ,a.channel_name
                                            ,a.store_name
                                            ,a.province
                                            ,a.city
                                            ,a.upc_code
                                            ,a.price
                                            ,a.sales_volume
                                            ,a.activity_gmv
                                            ,a.activity_expense
                                            ,a.coupon_group
                                            ,a.expense_party
                                            ,a.expense_group
                                            ,a.coupon_name_non_coupon
                                            ,a.coupon_discount
                                            ,CASE 
                                                WHEN  a.coupon_discount != 'Others' THEN 
                                                    CASE   
                                                        WHEN a.brand = '科赴'  THEN  
                                                            CASE 
                                                                WHEN  a.coupon_group like '%券%'AND a.coupon_discount >= 0.4 THEN 'co-invest'
                                                                WHEN a.coupon_group like'%券%' AND a.coupon_discount <= 0.4 AND a.activity_type REGEXP '大宝|OB|艾惟诺|李施德林|可伶可俐|强生|科赴|强生婴儿|露得清|城野医生|强生美肌|露比黎登|嗳呵' THEN 'coupon-brand'
                                                                WHEN (a.coupon_group LIKE '%运%' OR a.activity_type LIKE '%运%') THEN 'Shipment'
                                                                WHEN (a.coupon_group LIKE 'n件优惠%'OR a.coupon_group LIKE '%N件优惠%'OR a.coupon_group LIKE '%加价购%' OR a.coupon_group LIKE '%折扣%'OR a.coupon_group LIKE '%件%折%')AND a.brand = '科赴' THEN 'Others'
                                                                ELSE 'coupon-joint' 
                                                            END  
                                                        WHEN a.brand NOT IN ('科赴','可口可乐')  THEN
                                                            CASE 
                                                                WHEN (a.coupon_group LIKE '%运%' OR a.activity_type  LIKE '%运费%') THEN '运费券'
                                                                WHEN a.coupon_group REGEXP '折扣|单品折扣|折扣品|单品秒杀' THEN '单品折扣'
                                                                WHEN a.coupon_group REGEXP 'N件优惠|第N件优惠|X件N折|多件多折|X件优惠' THEN '多件多折'
                                                                WHEN a.coupon_group REGEXP '加价购|加购价' THEN '加价购'
                                                                WHEN (coupon_group LIKE '%券%' AND create_coupon_type like '%自建%') 
                                                                    OR (coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(coupon_discount AS DECIMAL(38, 18)) >= 0.69 AND a.brand_name IS NOT NULL AND coupon_name NOT LIKE '%运%' )
                                                                    OR create_coupon_type = '智能促销' THEN '品牌券'
                                                                WHEN (coupon_group LIKE '%券%' AND (coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(coupon_discount AS DECIMAL(38, 18)) < 0.66)) THEN '混补券'
                                                                WHEN coupon_group LIKE '%券%' THEN '联合券'
                                                                ELSE coupon_group
                                                            END
                                                        ELSE '未知品牌或规则' 
                                                    END
                                                ELSE 'Others' 
                                            END  AS coupon_type
                                            ,a.collect_product_name
                                            ,a.discounted_sales_num
                                            ,a.sales_order_num
                                            ,a.activity_attribution
                                            ,a.settlement_entity
                                            ,a.create_coupon_type
                                            ,a.campaign_name
                                            ,null as brand_bear_pct
                                            ,a.ds
                                    FROM    (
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
                                                        ,case when t1.order_type = '正向' then t1.sales_volume
                                                              when t1.order_type = '逆向' then t1.sales_volume * -1
                                                              else t1.sales_volume
                                                         end as sales_volume
                                                        ,t1.activity_gmv
                                                        ,t1.activity_expense
                                                        ,t1.coupon_group
                                                        ,CASE   WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_party
                                                                ELSE t3.expense_party
                                                        END AS expense_party
                                                        ,CASE   WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_group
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
                                                        ,case when t1.order_type = '正向' then t1.sales_volume
                                                              when t1.order_type = '逆向' then t1.sales_volume * -1
                                                              else t1.sales_volume
                                                         end as sales_volume
                                                        ,t1.activity_gmv
                                                        ,t1.activity_expense
                                                        ,t1.coupon_group
                                                        ,CASE   WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_party
                                                                ELSE t3.expense_party
                                                        END AS expense_party
                                                        ,CASE   WHEN t1.order_date >= '2024-01-01' AND t1.order_date <= '2025-01-31' THEN t1.expense_group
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
                                    UNION ALL
                                    SELECT  a.brand -- 合印品牌方
                                            ,a.platform
                                            ,a.order_month -- 账单归属月
                                            ,a.order_date -- 订单日期
                                            ,a.order_id -- 订单号
                                            ,a.order_create_time -- 订单创建时间
                                            ,a.order_finish_time -- 订单完成时间
                                            ,a.order_type -- 订单类型
                                            ,a.activity_type -- 活动类型
                                            ,a.activity_name -- 活动名称
                                            ,CONCAT('满',
                                                CASE 
                                                    WHEN a.brand = '科赴' THEN b.coupon_threshold
                                                    WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                    ELSE '0'
                                                END,
                                                '减',
                                                CASE 
                                                    WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) as int)
                                                    ELSE '0'
                                                END) as coupon_name -- 券名称
                                            ,CAST(CASE   WHEN a.brand = '科赴' THEN b.coupon_threshold
                                                    ELSE CASE WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                    ELSE '0'
                                            END
                                            END AS DECIMAL(38,18)) AS coupon_threshold -- 券门槛
                                            ,CAST(CASE   WHEN a.brand = '科赴' THEN b.coupon_face_value
                                                    ELSE CASE WHEN a.brand != '科赴' THEN cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) as int)
                                                    ELSE '0'
                                            END
                                            END AS DECIMAL(38,18)) coupon_face_value -- 券面额
                                            ,a.channel_name -- 供应商名称
                                            ,a.store_name -- 门店名称
                                            ,a.province -- 省份
                                            ,a.city -- 城市
                                            ,a.upc_code -- upc_code
                                            ,a.price -- 商品单价
                                            ,a.sales_volume -- 商品数量
                                            ,a.activity_gmv -- 活动gmv
                                            ,a.activity_expense -- 活动费用(未税)
                                            ,a.coupon_group
                                            ,a.expense_party
                                            ,a.expense_group
                                            ,a.coupon_name_non_coupon
                                            ,CASE   WHEN a.brand = '科赴'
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
                                                            CASE 
                                                                WHEN (
                                                                cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                                ) + 0 > 0 THEN 
                                                                    1 - (
                                                                        (
                                                                            cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 2) as int)
                                                                        ) / (
                                                                            cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                                        )
                                                                    )
                                                                WHEN (
                                                                    cast(regexp_extract(replace(a.activity_name,'减','-'), '(\\d+)-(\\d+)(?!.*\\d+-\\d+)', 1) as int)
                                                                ) + 0 = 0 THEN 1
                                                                ELSE  CASE 
                                                                        WHEN a.activity_gmv = 0 OR a.activity_gmv IS NULL THEN 1
                                                                        ELSE 1 - (a.activity_expense / a.activity_gmv)
                                                                    END
                                                            END
                                                        ELSE 'Others' END AS coupon_discount
                                            ,CASE  WHEN a.brand ='科赴' THEN 
                                                             CASE WHEN a.activity_type = '联合品牌券'  THEN 'coupon-joint'
                                                             WHEN (a.activity_type LIKE '%三方混补联合品牌券%'OR a.activity_type LIKE '%三方混补商品券%')THEN 'co-invest'
                                                             WHEN a.activity_type LIKE '%淘鲜达新商品券%'  THEN 'coupon-brand'
                                                             WHEN a.activity_type LIKE '%商品券%'THEN 'coupon-joint'
                                                             WHEN a.activity_type LIKE '%运%'THEN 'Shipment'
                                                    ELSE 'Others' 
                                                    END 
                                                    ELSE CASE WHEN a.activity_type LIKE '%运%' THEN '运费券'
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
                                            ,a.collect_product_name
                                            ,a.discounted_sales_num
                                            ,a.sales_order_num
                                            ,a.activity_attribution
                                            ,a.settlement_entity
                                            ,a.create_coupon_type
                                            ,null as campaign_name
                                            ,null as brand_bear_pct
                                            ,a.ds
                                    FROM    (
                                                SELECT  brand_partner AS brand -- 合印品牌方
                                                        -- ,'淘鲜达' AS platform
                                                        ,CASE   WHEN ds >= '20240101' and brand_partner IN ('圣农')  THEN '饿了么' 
                                                                WHEN ds >= '20250701' and brand_partner IN ('太太乐','上好佳','好来')  THEN '饿了么' 
                                                                WHEN ds >= '20250801' and brand_partner IN ('优诺','雪花','雀巢','科赴')  THEN '饿了么' 
                                                                ELSE '淘鲜达' END as platform
                                                        ,order_month -- 账单归属月
                                                        ,order_date -- 订单日期
                                                        ,main_order_number AS order_id -- 订单号
                                                        ,order_time AS order_create_time -- 订单创建时间
                                                        ,biz_time AS order_finish_time -- 订单完成时间
                                                        ,order_type -- 订单类型
                                                        ,activity_type_name AS activity_type -- 活动类型
                                                        ,activity_name -- 活动名称
                                                        ,NULL AS coupon_name -- 券名称
                                                        ,company_name AS channel_name -- 供应商名称
                                                        ,store_name -- 门店名称
                                                        ,province -- 省份
                                                        ,city -- 城市
                                                        ,bar_code AS upc_code -- upc_code
                                                        ,price -- 商品单价
                                                        ,sales_num AS sales_volume -- 商品数量
                                                        ,original_amount AS activity_gmv -- 活动gmv
                                                        ,subsidy_amount AS activity_expense -- 活动费用(未税)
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
                                                        ,ds
                                                FROM    dwp_prd.dwd_txd_activity_detail_info_d
                                                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
                                            ) a
                                    LEFT JOIN dwp_prd.dim_t_datatable_elm_kefu_coupon_discount_list b
                                    ON      a.brand = b.brand
                                    AND     a.activity_name = b.activity_name
                                    UNION ALL
                                    SELECT  brand_partner AS brand -- 合印品牌方
                                            ,'京东到家' AS platform
                                            ,order_month -- 账单归属月
                                            ,order_date -- 订单日期
                                            ,order_id -- 订单号
                                            ,order_create_time -- 订单创建时间
                                            ,order_finish_time -- 订单完成时间
                                            ,NULL AS order_type -- 订单类型
                                            ,subsidy_type AS activity_type -- 活动类型
                                            ,session_name AS activity_name -- 活动名称
                                            ,subsidy_name AS coupon_name -- 券名称
                                            ,subsidy_threshold AS coupon_threshold -- 券门槛
                                            ,subsidy_level AS coupon_face_value -- 券面额
                                            ,t2.shop_name AS channel_name -- 供应商名称
                                            ,t3.store_name AS store_name -- 门店名称
                                            ,NULL AS province -- 省份
                                            ,city -- 城市
                                            ,bar_code AS upc_code -- upc_code
                                            ,original_price AS price -- 商品单价
                                            ,subsidy_num AS sales_volume -- 商品数量
                                            ,gov AS activity_gmv -- 活动gmv
                                            ,brand_fee AS activity_expense -- 活动费用(未税)
                                            ,subsidy_type AS coupon_group
                                            ,NULL AS expense_party
                                            ,NULL AS expense_group
                                            ,NULL AS coupon_name_non_coupon
                                            ,CASE   WHEN t1.brand_partner = '科赴' AND subsidy_threshold <> 0 THEN subsidy_level /subsidy_threshold
                                                    WHEN t1.brand_partner = '科赴' AND subsidy_threshold = 0 THEN 1
                                                    -- 其他品牌规则
                                                    WHEN t1.brand_partner <> '科赴' AND subsidy_threshold IS NOT NULL AND subsidy_threshold <> 0 THEN 1 - (subsidy_level / subsidy_threshold)
                                                    WHEN t1.brand_partner <> '科赴' AND subsidy_threshold= 0 THEN 1
                                                    WHEN t1.brand_partner <> '科赴' AND subsidy_threshold IS NULL THEN CASE 
                                                    WHEN gov = 0 OR gov IS NULL THEN 1  -- 防止除以零
                                                    ELSE 1 - (brand_fee / gov)
                                                END
                                                    ELSE 'Others'
                                            END AS coupon_discount
                                            ,CASE   WHEN t1.brand_partner = '可口可乐' THEN CASE   WHEN t1.brand_partner = '可口可乐' AND t1.subsidy_type = '单品减运' THEN '单品减运'
                                                            WHEN t1.brand_partner = '可口可乐' AND t1.subsidy_type = '秒杀' THEN '秒杀'
                                                            WHEN t1.brand_partner = '可口可乐' AND t1.subsidy_type LIKE '运费券' THEN '运费券'
                                                            WHEN t1.brand_partner = '可口可乐' AND t1.subsidy_name LIKE '%同花顺%' THEN '同花顺'
                                                            WHEN t1.brand_partner = '可口可乐' AND t1.subsidy_name REGEXP '冰露|纯悦|芬达|芬达原味|可乐|可乐原味|雪碧|雪碧原味|咖世家|COSTA|魔爪|美汁源|汁汁桃桃|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|柠檬道|爆锐耐力|阳光|零度|零卡|酷儿|酷儿C|水动乐' THEN '品牌券'
                                                            ELSE '联合券'
                                                    END
                                                    WHEN t1.brand_partner = '科赴' THEN CASE   WHEN t1.brand_partner = '科赴' AND t1.brand_bear_pct != 100 THEN 'co-invest'
                                                            WHEN t1.brand_partner = '科赴' AND t1.subsidy_name LIKE '%运%' THEN 'Shipment'
                                                            WHEN t1.brand_partner = '科赴'
                                                                AND t1.subsidy_name LIKE '%联合%'
                                                                AND t1.subsidy_name NOT LIKE '%剔除联合%'
                                                                AND t1.subsidy_name NOT LIKE '%剔除%联合%'
                                                                AND t1.subsidy_name NOT LIKE '%联合%剔除%' THEN 'coupon-joint'
                                                            ELSE 'coupon-brand'
                                                    END
                                                    WHEN t1.brand_partner NOT IN ('可口可乐', '科赴') THEN CASE WHEN (t1.brand_partner NOT IN ('可口可乐', '科赴') AND (t1.subsidy_type LIKE '%运%' OR t1.subsidy_name LIKE '%运%')) THEN '运费券'
                                                         WHEN (t1.brand_partner NOT IN ('可口可乐', '科赴') AND (t1.subsidy_type = '秒杀' )) THEN '单品折扣'
                                                         WHEN (t1.brand_partner NOT IN ('可口可乐', '科赴') AND (t1.subsidy_type = '共享促销员' )) THEN '共享促销员'
                                                         WHEN (t1.brand_partner NOT IN ('可口可乐', '科赴') AND (t1.brand_bear_pct != 100 )) THEN '混补券'
                                                         WHEN (t1.brand_partner IN ('太太乐') AND (t1.session_name LIKE '%同花顺%')) THEN '混补券'
                                                         WHEN (t1.brand_partner NOT IN ('可口可乐', '科赴') AND (t1.brand_partner !='太太乐' and t1.subsidy_name LIKE '%联合%' AND t1.subsidy_name NOT LIKE '%剔除联合%'AND t1.subsidy_name NOT LIKE '%剔除%联合%' AND t1.subsidy_name NOT LIKE '%联合%剔除%')) THEN '联合券'
                                                         WHEN (t1.brand_partner IN ('太太乐') AND (t1.session_name LIKE '%常规%')) THEN '品牌券'
                                                         WHEN t1.brand_partner ='太太乐' THEN '联合券'
                                                    ELSE '品牌券'
                                                    END
                                                    ELSE '未知品牌或规则'
                                            END AS coupon_type
                                            ,t1.sku_name AS collect_product_name
                                            ,0 AS discounted_sales_num
                                            ,0 AS sales_order_num
                                            ,NULL AS activity_attribution
                                            ,NULL AS settlement_entity
                                            ,NULL AS create_coupon_type
                                            ,null as campaign_name
                                            ,t1.brand_bear_pct
                                            ,ds
                                    FROM    (
                                                SELECT  *
                                                FROM    dwp_prd.dwd_jddj_activity_detail_info_d
                                                WHERE   ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}'
                                            ) t1
                                    LEFT JOIN (
                                        select kone1,any_value(shop_name) as shop_name
                                        from dwp_prd.dim_shop_code_info 
                                        -- where kone2 not in ('-','','\N')
                                        group by kone1
                                    ) t2
                                    ON  t1.k1 = t2.kone1
                                    LEFT JOIN ( 
                                        select kone2,any_value(store_name) as store_name
                                        from dwp_prd.dim_shop_code_info 
                                        -- where kone1 not in ('-','','\N')
                                        group by kone2
                                    ) t3
                                    ON t1.k2 = t3.kone2
)



INSERT OVERWRITE TABLE dwp_prd.dwd_activity_multi_platform_basic_full_d PARTITION(ds)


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
        ,coupon_name as collect_coupon_name
        ,coupon_threshold
        ,coupon_face_value
        ,channel_name
        ,store_name
        ,province as collect_province
        ,city as collect_city
        ,upc_code as collect_upc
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
FROM    base