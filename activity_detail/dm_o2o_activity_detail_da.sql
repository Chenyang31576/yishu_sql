--@extra_output=
--@exclude_input=dwp_prd.ods_upload_excel_product_gts_mon_detail
--@exclude_input=dwp_prd.dim_shop_code_info
--@exclude_input=dwp_prd.dim_marketing_brand_id_name
--@exclude_input=dwp_prd.dim_t_datatable_sdc_vender_type
--@exclude_input=dwp_prd.dim_t_datatable_vender_type_kefu
--@exclude_input=dwp_prd.dwd_mt_activity_detail_info_d
--@exclude_input=dwp_prd.dwd_ele_activity_detail_info_d
--@exclude_input=dwp_prd.dwd_dmall_activity_detail_info_d
--@exclude_input=dwp_prd.dwd_jddj_activity_detail_info_d
--@exclude_input=dwp_prd.dwd_txd_activity_detail_info_d
--@exclude_input=dwp_prd.dim_t_datatable_elm_kefu_coupon_discount_list
--@exclude_input=dwp_prd.dim_t_datatable_kefu_gts_list
--@exclude_input=dwp_prd.dim_t_datatable_coca_coupon_info
--@exclude_input=dwp_prd.dim_t_datatable_sdc_vender_type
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

INSERT OVERWRITE TABLE dm_o2o_activity_detail_da PARTITION (ds)
SELECT  t.brand -- 品牌方
        ,t.platform -- 平台
        ,t.order_month -- 账单归属月
        ,t.order_date -- 订单日期
        ,t.order_id -- 订单号id
        ,t.order_create_time -- 订单创建时间
        ,t.order_finish_time -- 订单完成时间
        ,t.order_type -- 订单类型
        ,t.activity_type -- 活动类型
        ,t.activity_name -- 活动名称
        ,t.collect_coupon_name -- 采集券名称
        ,t.coupon_threshold -- 券门槛
        ,t.coupon_face_value -- 券面额
        ,t.channel_name -- 商户名称
        ,t.store_name -- 门店名称
        ,t.collect_province -- 采集省份
        ,t.collect_city -- 采集城市
        ,t.collect_upc -- 采集upc
        ,t.price -- 商品单价
        ,t.sales_volume -- 商品数量
        ,t.activity_gmv
        ,t.activity_expense -- 活动费用
        ,t.activity_expense_with_tax -- 活动费用
        ,t.coupon_name -- 券名称
        ,t.coupon_type -- 券类型
        ,t.upc -- 标准upc
        ,t.product_name -- 标准商品名称
        ,t.sub_brand -- 标准子品牌
        ,t.category1 -- 品类1
        ,t.category2 -- 品类2
        ,t.vender_name -- 标准商家名称
        ,t.shop_type -- 店铺类型
        ,t.standard_city AS city -- 标准城市
        ,t.province -- 省份
        ,CASE   WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('华润万家','苏果') THEN '东铪'
                    WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('家家悦') THEN '东区'
                    WHEN t.brand = '科赴' AND t.tier2 IN ('NKA','BNM') AND shop_type != '闪电仓' THEN t.tier2
                    -- WHEN t.brand='科赴' and t.tier2 in ('NKA','BNM') AND t.tier2 !='新供给'  then t.tier2 -- 原活动表逻辑
                    WHEN t.brand = '圣农' AND t.province IN ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN '南部大区'
                    WHEN t.brand = '圣农' AND t.shop_type = 'NKA' THEN 'NKA'
                    WHEN t.brand = '圣农' AND t.province NOT IN ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN 'NKA'
                    ELSE t.area
                    END AS area
        ,t.coupon_group
        ,t.expense_party
        ,t.expense_group
        ,t.coupon_discount
        ,t.coupon_discount_rate
        ,t.gts_activity_gmv
        ,t.tier1
        ,t.tier2
        ,t.tier3
        ,t.collect_product_name
        ,t.discounted_sales_num
        ,t.sales_order_num
        ,t.activity_attribution
        ,t.settlement_entity
        ,t.create_coupon_type
        ,t.standard_province
        ,t.standard_province_code
        ,t.standard_city1 AS standard_city
        ,t.standard_city_code
        ,t.product_line
        ,t.shop_type_1
        ,CASE   WHEN t.platform = '京东到家' THEN t.activity_gmv
                
                WHEN t.platform != '京东到家'
                    AND t.activity_gmv = MAX(t.activity_gmv) OVER (PARTITION BY t.platform,t.order_date,t.order_id,t.order_type,t.standard_city,t.store_name,t.upc,t.activity_gmv )
                    AND ROW_NUMBER() OVER (PARTITION BY t.platform,t.order_date,t.order_id,t.order_type,t.standard_city,t.store_name,t.upc,t.activity_gmv ORDER BY t.activity_gmv DESC ) = 1 THEN t.activity_gmv
                ELSE 0
        END AS activity_gmv_remove_dup
        ,t.size
        ,t.lowest_price
        ,t.highest_price
        ,t.promotion_price
        ,t.flavor
        ,t.launch_date
        ,t.product_role
        ,t.packaging
        ,t.is_main_push_product
        ,t.sub_sidiary
        ,t.category3
        ,t.mt_sub_brand
        ,CASE WHEN regexp_replace(t.collect_product_name, '\\s', '') LIKE 
        CONCAT('%', regexp_replace(mt_sub_brand, '[\\(（].*?[\\)）\\-\\s]', ''), '%') THEN 0 ELSE 1 END AS is_dirty_data
        ,t.campaign_name
        ,t.is_sdc
        ,CASE   WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('华润万家','苏果') THEN '南京'
                WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('家家悦') THEN '烟台'
                WHEN t.brand = '圣农'   AND t.province in ('福建') AND t.vender_name IN ('大润发') THEN t.branch_name                    
                WHEN t.brand = '圣农'   AND t.province in ('广东','广西','云南','贵州','海南') AND t.vender_name IN ('大润发') THEN '广东省区'
                WHEN t.brand = '圣农'   AND t.shop_type = 'NKA'  THEN 'NKA'
                WHEN t.brand = '圣农'   AND t.province not in ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN 'NKA'
                ELSE t.branch_name
                END AS branch_name
        ,CASE 
            WHEN t.brand = '科赴' and collect_upc in ('6934523161488','6934523161501','6917878071121','312547781305','6907376374039','9300607310009','312547700207','312547781350') THEN NULL
            ELSE t.brand 
         END AS brand_filter_condition
        ,t.brand_bear_pct
        ,t.ds
        FROM    (
            SELECT  t.brand -- 品牌方
                    ,t.platform -- 平台
                    ,t.order_month -- 账单归属月
                    ,t.order_date -- 订单日期
                    ,t.order_id -- 订单号id
                    ,t.order_create_time -- 订单创建时间
                    ,t.order_finish_time -- 订单完成时间
                    ,t.order_type -- 订单类型
                    ,CASE   WHEN t.platform = '美团'
                                AND t.brand = '可口可乐'
                                AND t.coupon_group NOT LIKE '%券%' THEN t.coupon_name_non_coupon
                            ELSE t.activity_type
                    END AS activity_type -- 活动类型
                    ,t.activity_name -- 活动名称
                    ,t.collect_coupon_name -- 采集券名称
                    ,t.coupon_threshold -- 券门槛
                    ,t.coupon_face_value -- 券面额
                    ,t.channel_name -- 商户名称
                    ,t.store_name -- 门店名称
                    ,t.collect_province -- 采集省份
                    ,t.collect_city -- 采集城市
                    ,t.collect_upc -- 采集upc
                    ,t.price -- 商品单价
                    ,t.sales_volume -- 商品数量
                    ,CASE WHEN t.platform = '多点' AND t.brand = '科赴' and t.rsp>0 THEN t.sales_volume * t.rsp ELSE t.activity_gmv END AS activity_gmv
                    ,t.activity_expense -- 活动费用
                    ,t.activity_expense_with_tax -- 活动费用
                    ,t.coupon_name -- 券名称
                    ,t.coupon_type -- 券类型
                    ,t.upc -- 标准upc
                    ,t.product_name -- 标准商品名称
                    ,t.sub_brand -- 标准子品牌
                    ,t.category1 -- 品类1
                    ,t.category2 -- 品类2
                    ,t.vender_name -- 标准商家名称
                    ,t.shop_type -- 店铺类型
                    ,t.standard_city -- 标准城市
                    ,t.province -- 省份
                    ,t.area -- 一级大区
                    ,t.branch_name --分公司
                    ,t.coupon_group
                    ,t.expense_party
                    ,t.expense_group
                    ,t.coupon_discount
                    ,CAST((
    CASE 
        -- 科赴品牌的券力度规则
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '1.00'
            AND t.coupon_discount >= '0.975' THEN '100%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.975'
            AND t.coupon_discount >= '0.925' THEN '95%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.925'
            AND t.coupon_discount >= '0.875' THEN '90%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.875'
            AND t.coupon_discount >= '0.825' THEN '85%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.825'
            AND t.coupon_discount >= '0.775' THEN '80%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.775'
            AND t.coupon_discount >= '0.725' THEN '75%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.725'
            AND t.coupon_discount >= '0.675' THEN '70%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.675'
            AND t.coupon_discount >= '0.625' THEN '65%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.625'
            AND t.coupon_discount >= '0.575' THEN '60%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.575'
            AND t.coupon_discount >= '0.525' THEN '55%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.525'
            AND t.coupon_discount >= '0.475' THEN '50%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.475'
            AND t.coupon_discount >= '0.425' THEN '45%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.425'
            AND t.coupon_discount >= '0.375' THEN '40%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.375'
            AND t.coupon_discount >= '0.325' THEN '35%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.325'
            AND t.coupon_discount >= '0.275' THEN '30%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.275'
            AND t.coupon_discount >= '0.225' THEN '25%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.225'
            AND t.coupon_discount >= '0.175' THEN '20%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.175'
            AND t.coupon_discount >= '0.125' THEN '15%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.125'
            AND t.coupon_discount >= '0.075' THEN '10%'
        WHEN t.brand = '科赴'
            AND t.coupon_discount < '0.075'
            AND t.coupon_discount >= '0' THEN '5%'
        WHEN t.brand != '科赴'
            AND t.coupon_discount < '0.6' THEN '6折以下'
        WHEN t.brand != '科赴'
            AND t.coupon_discount >= '0.6'
            AND t.coupon_discount < '0.7' THEN '6～7折'
        WHEN t.brand != '科赴'
            AND t.coupon_discount >= '0.7'
            AND t.coupon_discount < '0.8' THEN '7～8折'
        WHEN t.brand != '科赴'
            AND t.coupon_discount >= '0.8'
            AND t.coupon_discount < '0.9' THEN '8～9折'
        WHEN t.brand != '科赴'
            AND t.coupon_discount >= '0.9' THEN '9折以上'
        WHEN t.coupon_discount = 'Others' THEN 'Others'
    END
) AS STRING) AS coupon_discount_rate
                    ,case 
                        -- when T.platform='多点' then T.sales_volume*T.rsp * gts.gts_coefficient 
                        when T.brand='科赴' then COALESCE(gts_d.product_gts * T.sales_volume,0)
                        else t.activity_gmv * gts.gts_coefficient 
                     end as gts_activity_gmv
                    ,t.tier1
                    ,t.tier2
                    ,t.tier3
                    ,t.collect_product_name
                    ,t.discounted_sales_num
                    ,t.sales_order_num
                    ,t.activity_attribution
                    ,t.settlement_entity
                    ,t.create_coupon_type
                    ,t.standard_province
                    ,t.standard_province_code
                    ,t.standard_city1
                    ,t.standard_city_code
                    ,t.product_line
                    ,t.shop_type_1
                    ,t.size
                    ,t.lowest_price
                    ,t.highest_price
                    ,t.promotion_price
                    ,t.flavor
                    ,t.launch_date
                    ,t.product_role
                    ,t.packaging
                    ,t.is_main_push_product
                    ,t.sub_sidiary
                    ,t.category3
                    ,t.mt_sub_brand
                    ,t.campaign_name
                    ,if(vt.collect_store_name is not null,1,0) as is_sdc --是否闪电仓(1是，0否)
                    ,t.brand_bear_pct
                    ,t.ds
            FROM    (
                        SELECT  t1.brand -- 品牌方
                                ,t1.platform -- 平台
                                ,t1.order_month -- 账单归属月
                                ,t1.order_date -- 订单日期
                                ,t1.order_id -- 订单号id
                                ,t1.order_create_time -- 订单创建时间
                                ,t1.order_finish_time -- 订单完成时间
                                ,t1.order_type -- 订单类型
                                ,t1.activity_type -- 活动类型
                                ,t1.activity_name -- 活动名称
                                ,CASE WHEN t1.platform = '美团' THEN t1.activity_type
                                WHEN t1.platform IN ('饿了么', '淘鲜达') THEN NULL
                                WHEN t1.platform  IN ('京东', '多点') THEN t1.coupon_name
                                ELSE t1.coupon_name 
                                END AS collect_coupon_name
                                ,t1.coupon_threshold -- 券门槛
                                ,t1.coupon_face_value -- 券面额
                                ,t1.channel_name -- 商户名称
                                ,t1.store_name -- 门店名称
                                ,t1.province AS collect_province -- 采集省份
                                ,t1.city AS collect_city -- 采集城市
                                ,t1.upc_code AS collect_upc -- 采集upc
                                ,t1.price -- 商品单价
                                ,t1.sales_volume -- 商品数量
                                ,t1.activity_gmv -- 活动gmv
                                ,t1.activity_expense -- 活动费用
                                ,t1.activity_expense * 1.06 AS activity_expense_with_tax -- 活动费用
                                -- 美团平台规则
                                ,CASE
                                WHEN t1.platform = '美团' THEN
                                    CASE
                                    WHEN t1.coupon_group LIKE '%券%' THEN
                                    CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                                    WHEN t1.coupon_group LIKE '%单品减运%'
                                        OR t1.coupon_group LIKE '%单品减运费%' THEN
                                    '单品减运'
                                    WHEN t1.coupon_group LIKE '%N件优惠%'
                                        OR t1.coupon_group LIKE '%第N件优惠%'
                                        OR t1.coupon_group LIKE '%X件N折%'
                                        OR t1.coupon_group LIKE '%X件优惠%' THEN
                                    '多件多折'
                                    WHEN t1.coupon_group LIKE '%加价购%'
                                        OR t1.coupon_group LIKE '%加购价%' THEN
                                    '加价购'
                                    WHEN t1.coupon_group LIKE '%折扣%'
                                        OR t1.coupon_group LIKE '%单品折扣%'
                                        OR t1.coupon_group LIKE '%折扣品%'
                                        OR t1.coupon_group LIKE '%单品秒杀%' THEN
                                    '单品特价'
                                    ELSE t1.coupon_group
                                    END -- 饿了么平台规则
                                    WHEN t1.platform = '饿了么' THEN
                                    CASE
                                    WHEN t1.coupon_group IN ('品牌联盟券', '超级品牌券', '商品满减券', '商品满减促销') THEN
                                    CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                                    WHEN t1.coupon_group LIKE '%第N件折扣%'
                                        OR t1.coupon_group LIKE '%第N件特价%' THEN
                                    '多件多折'
                                    WHEN t1.coupon_group = '配送费满减券' THEN
                                    '单品减运'
                                    WHEN t1.coupon_group IN ('买返购物金', '全能买返消费金') THEN
                                    '买返购物金'
                                    WHEN t1.coupon_group IN ('单品特价', '单品特价券', '单品一口价') THEN
                                    '单品特价'
                                    WHEN t1.coupon_group = '一起赚' THEN
                                    '一起赚'
                                    WHEN t1.coupon_group = '顺手买' THEN
                                    '顺手买'
                                    WHEN t1.coupon_group = '随心配' THEN
                                    '随心配'
                                    ELSE t1.coupon_group
                                    END -- 京东到家平台规则
                                    WHEN t1.platform = '京东到家' THEN
                                    CASE
                                    WHEN t1.coupon_group IN ('优惠券', '满减', '共享促销员') THEN
                                    CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                                    WHEN t1.coupon_group IN ('单品减运', '运费券') THEN
                                    '单品减运'
                                    WHEN t1.coupon_group = '秒杀' THEN
                                    '单品特价'
                                    WHEN t1.coupon_group = '共享促销员' THEN
                                    '共享促销员'
                                    ELSE t1.coupon_group
                                    END -- 淘鲜达平台规则
                                    WHEN t1.platform = '淘鲜达' THEN
                                    CASE
                                    WHEN t1.coupon_group IN ('商品券', '淘鲜达新商品券', '联合品牌券', '三方混补联合品牌券', '三方混补商品券') THEN
                                    CONCAT('满', t1.coupon_threshold, '减', t1.coupon_face_value)
                                    WHEN t1.coupon_group = '单品买赠' THEN
                                    '单品买赠'
                                    WHEN t1.coupon_group = '品牌买返购物金' THEN
                                    '买返购物金'
                                    WHEN t1.coupon_group = '品牌福袋' THEN
                                    '品牌福袋'
                                    WHEN t1.coupon_group = '单品一口价' THEN
                                    '单品特价'
                                    WHEN t1.coupon_group = '联合品牌运费' THEN
                                    '单品减运'
                                    ELSE t1.coupon_group
                                    END -- 多点平台规则
                                    WHEN t1.platform = '多点' THEN
                                    CASE
                                    WHEN t1.coupon_group IN ('满减券', '现金券', '联合券', '品牌券') THEN
                                    CONCAT('满', t1.coupon_threshold, '减', t1.coupon_face_value)
                                    WHEN t1.coupon_group = '折扣券' THEN
                                    '单品特价'
                                    ELSE t1.coupon_group
                                    END -- 默认情况
                                    ELSE coupon_group
                                    END AS coupon_name--券名称
                                ,CASE  WHEN (t1.activity_type REGEXP '冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|芬达|柠檬道|爆锐耐力|阳光|芬达|小宇宙|酷儿|醒目|水动乐')
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "品牌券"
                                        WHEN t1.activity_type LIKE "%运%"
                                            AND t1.activity_type REGEXP '[^冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|芬达|柠檬道|爆锐耐力|阳光|芬达|小宇宙|酷儿|醒目|水动乐]'
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "运费券"
                                        WHEN t1.coupon_group LIKE "%加%购%"
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "加价购"
                                        WHEN t1.coupon_group LIKE "%第%件%"
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "第n件优惠"
                                        WHEN (t1.coupon_group LIKE "n件优惠%"
                                            OR t1.coupon_group LIKE "%N件优惠%")
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "n件优惠"
                                        WHEN (t1.coupon_group LIKE "%单品折扣%"
                                            OR t1.coupon_group LIKE "%折扣%")
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "单品折扣"
                                        WHEN (t1.coupon_group LIKE "%件%折%" OR t1.coupon_group LIKE '%X件优惠%')
                                            AND t1.brand = '可口可乐'
                                            AND t1.platform = '美团' THEN "X件N折"
                                       WHEN t1.brand = '可口可乐' AND t1.platform IN ('饿了么', '京东到家') THEN t1.coupon_type
                                       WHEN t1.brand != '可口可乐' THEN t1.coupon_type
                                        ELSE "联合券"
                                END AS coupon_type -- 券类型
                                ,t3.upc -- 标准upc
                                ,t3.product_name -- 标准商品名称
                                ,t3.sub_brand -- 标准子品牌
                                ,t3.category1 -- 品类1
                                ,t3.category2 -- 品类2
                                ,CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.vender_name,vender_kefu.vender_name) 
                                        ELSE t4.vender_name
                                END AS vender_name -- 标准商家名称 
                                ,CASE   WHEN t1.brand = '科赴' THEN  COALESCE(sdc_vender.shop_type,vender_kefu.shop_type)
                                        when t1.brand='圣农' AND t5.province in('广东','广西','云南','贵州','福建','海南') and t4.vender_name='大润发' then '客营'
                                        ELSE t4.shop_type
                                END AS shop_type -- 店铺类型
                                ,t5.standard_city -- 标准城市
                                ,t5.province -- 省份
                                ,t5.area -- 一级大区
                                ,t5.branch_name --分公司
                                ,t1.coupon_group
                                ,t1.expense_party
                                ,t1.expense_group
                                ,t1.coupon_name_non_coupon
                                ,t1.coupon_discount
                                ,CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier1,vender_kefu.tier1)
                                        ELSE t4.tier1
                                END AS tier1
                                ,CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier2,vender_kefu.tier2)
                                        ELSE t4.tier2
                                END AS tier2
                                ,CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier3,vender_kefu.tier3)
                                        ELSE t4.tier3
                                END AS tier3
                                ,t1.collect_product_name
                                ,t1.discounted_sales_num
                                ,t1.sales_order_num
                                ,t1.activity_attribution
                                ,t1.settlement_entity
                                ,t1.create_coupon_type
                                ,t5.standard_province
                                ,t5.standard_province_code
                                ,t5.standard_city1
                                ,t5.standard_city_code
                                ,t3.product_line
                                ,t3.rsp
                                ,CASE   WHEN t1.brand = '科赴' THEN vender_kefu.shop_type_1
                                        ELSE t4.shop_type_1
                                END AS shop_type_1 -- 店铺类型
                                ,t3.size
                                ,t3.lowest_price
                                ,t3.highest_price
                                ,t3.promotion_price
                                ,t3.flavor
                                ,t3.launch_date
                                ,t3.product_role
                                ,t3.packaging
                                ,t3.is_main_push_product
                                ,t3.sub_sidiary
                                ,t3.category3
                                ,t3.mt_sub_brand
                                ,t1.campaign_name
                                ,t1.brand_bear_pct
                                ,t1.ds
                        FROM    (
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
                                ) t1
                        LEFT JOIN   (
                                        SELECT  brand
                                                ,collect_upc
                                                ,upc
                                                ,product_name
                                                ,sub_brand
                                                ,category1
                                                ,category2
                                                ,product_line
                                                ,COALESCE(rsp,0) AS rsp
                                                ,size
                                                ,lowest_price
                                                ,highest_price
                                                ,promotion_price
                                                ,flavor
                                                ,launch_date
                                                ,product_role
                                                ,packaging
                                                ,is_main_push_product
                                                ,sub_sidiary
                                                ,category3
                                                ,mt_sub_brand
                                        FROM    dwp_prd.dim_t_datatable_product_info
                                    ) t3
                        ON      t1.brand = t3.brand
                        AND     t1.upc_code = t3.collect_upc
                        LEFT JOIN   (
                                        SELECT  distinct 
                                                 brand
                                                ,platform
                                                ,trim(collect_vender_name) as collect_vender_name
                                                ,trim(vender_name) as vender_name
                                                ,COALESCE(shop_type,'') AS shop_type
                                                ,COALESCE(tier1,'') AS tier1
                                                ,COALESCE(tier2,'') AS tier2
                                                ,COALESCE(tier3,'') AS tier3
                                                ,COALESCE(shop_type_1,'')   AS shop_type_1 
                                        FROM    dwp_prd.dim_t_datatable_vender_type
                                        WHERE   brand != '科赴'
                                    ) t4
                        ON      t1.brand = t4.brand
                        AND     t1.platform = t4.platform
                        AND     TRIM(t1.channel_name) = TRIM(t4.collect_vender_name) --科赴需要根据销售年份去归属维度展示
                        LEFT JOIN   (
                                        SELECT  distinct 
                                                 brand
                                                ,platform
                                                ,trim(collect_vender_name) as collect_vender_name
                                                ,trim(vender_name) as vender_name
                                                ,COALESCE(shop_type,'') AS shop_type
                                                ,COALESCE(shop_type_1,'')   as shop_type_1 
                                                ,COALESCE(tier1,'') AS tier1
                                                ,COALESCE(tier2,'') AS tier2
                                                ,COALESCE(tier3,'') AS tier3
                                                ,'2025' AS order_year
                                        FROM    dwp_prd.dim_t_datatable_vender_type
                                        WHERE   brand = '科赴'
                                        UNION ALL
                                        SELECT  brand
                                                ,platform
                                                ,collected_vender_name AS collect_vender_name
                                                ,standard_vender_name AS vender_name
                                                ,vender_type AS shop_type
                                                ,'' AS shop_type_1
                                                ,tier_1 AS tier1
                                                ,tier_2 AS tier2
                                                ,tier_3 AS tier3
                                                ,order_year
                                        FROM    dwp_prd.dim_t_datatable_vender_type_kefu
                                    ) vender_kefu
                        ON      t1.brand = vender_kefu.brand
                        AND     t1.platform = vender_kefu.platform
                        AND     t1.channel_name = vender_kefu.collect_vender_name
                        AND     IF(substr(t1.ds,1,4) > '2025','2025',substr(t1.ds,1,4)) = vender_kefu.order_year
                        LEFT JOIN   (
                                        SELECT  brand
                                                ,city
                                                ,standard_city
                                                ,province
                                                ,area
                                                ,standard_province
                                                ,standard_province_code
                                                ,standard_city1
                                                ,standard_city_code
                                                ,branch_name
                                        FROM    dwp_prd.dim_t_datatable_city_area
                                    ) t5
                        ON      t1.brand = t5.brand
                        AND     t1.city = t5.city
                        LEFT JOIN (
                            SELECT brand,platform,order_month,collect_store_name,collect_province,collect_city,collect_vender_name,vender_name,shop_type,tier1,tier2,tier3
                            FROM  dwp_prd.dim_t_datatable_sdc_vender_type
                            where brand ='科赴') sdc_vender
                            ON t1.brand = sdc_vender.brand
                            and t1.platform = sdc_vender.platform
                            and t1.channel_name = sdc_vender.collect_vender_name
                            and substr(to_char(to_date(t1.ds,'yyyymmdd'),'yyyymmdd'),1,6) = sdc_vender.order_month
                    ) t
            LEFT JOIN dwp_prd.dim_t_datatable_kefu_gts_list gts
            ON      t.brand = gts.brand
            AND     t.sub_brand = gts.sub_brand
            LEFT JOIN (
                SELECT DISTINCT brand,platform,order_month,collect_city,collect_store_name
                from dwp_prd.dim_t_datatable_sdc_vender_type
            ) vt
            ON t.brand = vt.brand
            AND t.platform = vt.platform
            AND substr(to_char(to_date(t.ds,'yyyymmdd'),'yyyymmdd'),1,6) = vt.order_month
            AND t.collect_city = vt.collect_city
            AND t.store_name = vt.collect_store_name
            left join dwp_prd.ods_upload_excel_product_gts_mon_detail gts_d 
            on REPLACE(substr(t.ds,1,6),'-','') = gts_d.mon 
            and t.upc = gts_d.upc
        ) t
