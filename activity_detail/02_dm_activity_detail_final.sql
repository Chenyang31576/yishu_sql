-- =====================================================================
-- DM层：O2O活动明细最终表 - 维度关联 + 后处理逻辑
-- 完整版：100%还原原始SQL的所有维度关联和特殊规则
-- =====================================================================
-- 功能：
--   1. 从DWS表读取已标准化的数据
--   2. 关联11张维度表
--   3. 执行后处理逻辑：地域/分支映射、折扣率分级、GTS系数计算等
--   4. 检测脏数据、去重、最终输出70个字段
-- =====================================================================


INSERT OVERWRITE TABLE dwp_dev.dm_o2o_activity_detail_da PARTITION (ds)
SELECT
    t.brand,
    t.platform,
    t.order_month,
    t.order_date,
    t.order_id,
    t.order_create_time,
    t.order_finish_time,
    t.order_type,
    t.activity_type,
    t.activity_name,
    t.collect_coupon_name,
    t.coupon_threshold,
    t.coupon_face_value,
    t.channel_name,
    t.store_name,
    t.collect_province,
    t.collect_city,
    t.collect_upc,
    t.price,
    t.sales_volume,
    t.activity_gmv,
    t.activity_expense,
    t.activity_expense_with_tax,
    t.coupon_name,
    -- 美团平台的coupon_type（原版逻辑：可口可乐基于activity_type正则匹配，科赴/其他品牌基于coupon_discount）
    CASE 
        -- 可口可乐美团特殊规则（原版逻辑）
        WHEN t.platform = '美团' AND t.brand = '可口可乐' THEN 
            CASE 
                WHEN (t.activity_type REGEXP '冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|柠檬道|爆锐耐力|阳光|酷儿|水动乐') THEN '品牌券'
                WHEN t.activity_type LIKE '%运%' AND t.activity_type NOT REGEXP '冰露|纯悦|芬达|可乐|雪碧|咖世家|魔爪|美汁源|醒目|小宇宙|粗粮王|乔雅|淳茶舍|怡泉|柠檬道|爆锐耐力|阳光|酷儿|水动乐' THEN '运费券'
                WHEN t.coupon_group LIKE '%加%购%' THEN '加价购'
                WHEN t.coupon_group LIKE '%第%件%' THEN '第n件优惠'
                WHEN t.coupon_group LIKE 'n件优惠%' OR t.coupon_group LIKE '%N件优惠%' THEN 'n件优惠'
                WHEN t.coupon_group LIKE '%单品折扣%' OR t.coupon_group LIKE '%折扣%' THEN '单品折扣'
                WHEN t.coupon_group LIKE '%件%折%' OR t.coupon_group LIKE '%X件优惠%' THEN 'X件N折'
                ELSE '联合券'
            END
        -- 科赴美团特殊规则（原版逻辑）
        WHEN t.platform = '美团' AND t.brand = '科赴' AND t.coupon_discount != 'Others' THEN 
            CASE 
                WHEN t.coupon_group LIKE '%券%' AND t.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(t.coupon_discount AS DECIMAL(38, 18)) >= 0.4 THEN 'co-invest'
                WHEN t.coupon_group LIKE '%券%' AND t.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(t.coupon_discount AS DECIMAL(38, 18)) <= 0.4 AND t.activity_type REGEXP '大宝|OB|艾惟诺|李施德林|可伶可俐|强生|科赴|强生婴儿|露得清|城野医生|强生美肌|露比黏登|嗳呵' THEN 'coupon-brand'
                WHEN (t.coupon_group LIKE '%运%' OR t.activity_type LIKE '%运%') THEN 'Shipment'
                WHEN (t.coupon_group LIKE 'n件优惠%' OR t.coupon_group LIKE '%N件优惠%' OR t.coupon_group LIKE '%加价购%' OR t.coupon_group LIKE '%折扣%' OR t.coupon_group LIKE '%件%折%') THEN 'Others'
                ELSE 'coupon-joint' 
            END  
        -- 其他品牌美团特殊规则（原版逻辑）
        WHEN t.platform = '美团' AND t.brand NOT IN ('科赴','可口可乐') AND t.coupon_discount != 'Others' THEN
            CASE 
                WHEN (t.coupon_group LIKE '%运%' OR t.activity_type LIKE '%运费%') THEN '运费券'
                WHEN t.coupon_group REGEXP '折扣|单品折扣|折扣品|单品秒杀' THEN '单品折扣'
                WHEN t.coupon_group REGEXP 'N件优惠|第N件优惠|X件N折|多件多折|X件优惠' THEN '多件多折'
                WHEN t.coupon_group REGEXP '加价购|加购价' THEN '加价购'
                WHEN (t.coupon_group LIKE '%券%' AND t.create_coupon_type LIKE '%自建%') 
                    OR (t.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(t.coupon_discount AS DECIMAL(38, 18)) >= 0.69 AND t.brand_name IS NOT NULL AND t.coupon_name NOT LIKE '%运%') THEN '品牌券'
                WHEN (t.coupon_group LIKE '%券%' AND (t.coupon_discount REGEXP '^-?[0-9]+(\.[0-9]+)?$' AND CAST(t.coupon_discount AS DECIMAL(38, 18)) < 0.66)) THEN '混补券'
                WHEN t.coupon_group LIKE '%券%' THEN '联合券'
                ELSE t.coupon_group
            END
        WHEN t.platform = '美团' AND t.coupon_discount = 'Others' THEN 'Others'
        ELSE t.coupon_type
    END AS coupon_type,
    t.upc,
    t.product_name,
    t.sub_brand,
    t.category1,
    t.category2,
    t.vender_name,
    t.shop_type,
    t.standard_city AS city,
    t.province,
    CASE   WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('华润万家','苏果') THEN '东铪'
           WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('家家悦') THEN '东区'
           WHEN t.brand = '科赴' AND t.tier2 IN ('NKA','BNM') AND shop_type != '闪电仓' THEN t.tier2
           WHEN t.brand = '圣农' AND t.province IN ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN '南部大区'
           WHEN t.brand = '圣农' AND t.shop_type = 'NKA' THEN 'NKA'
           WHEN t.brand = '圣农' AND t.province NOT IN ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN 'NKA'
           ELSE t.area
    END AS area,
    t.coupon_group,
    t.expense_party,
    t.expense_group,
    t.coupon_discount,
    t.coupon_discount_rate,
    t.gts_activity_gmv,
    t.tier1,
    t.tier2,
    t.tier3,
    t.collect_product_name,
    t.discounted_sales_num,
    t.sales_order_num,
    t.activity_attribution,
    t.settlement_entity,
    t.create_coupon_type,
    t.standard_province,
    t.standard_province_code,
    t.standard_city1 AS standard_city,
    t.standard_city_code,
    t.product_line,
    t.shop_type_1,
    CASE   WHEN t.platform = '京东到家' THEN t.activity_gmv
           WHEN t.platform != '京东到家'
                AND t.activity_gmv = MAX(t.activity_gmv) OVER (PARTITION BY t.platform,t.order_date,t.order_id,t.order_type,t.standard_city,t.store_name,t.upc,t.activity_gmv)
                AND ROW_NUMBER() OVER (PARTITION BY t.platform,t.order_date,t.order_id,t.order_type,t.standard_city,t.store_name,t.upc,t.activity_gmv ORDER BY t.activity_gmv DESC) = 1 THEN t.activity_gmv
           ELSE 0
    END AS activity_gmv_remove_dup,
    t.size,
    t.lowest_price,
    t.highest_price,
    t.promotion_price,
    t.flavor,
    t.launch_date,
    t.product_role,
    t.packaging,
    t.is_main_push_product,
    t.sub_sidiary,
    t.category3,
    t.mt_sub_brand,
    CASE WHEN REGEXP_REPLACE(t.collect_product_name, '\\s', '') LIKE 
         CONCAT('%', REGEXP_REPLACE(mt_sub_brand, '[\\(（].*?[\\)）\\-\\s]', ''), '%') THEN 0 ELSE 1 
    END AS is_dirty_data,
    t.campaign_name,
    t.is_sdc,
    CASE   WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('华润万家','苏果') THEN '南京'
           WHEN t.brand = '太太乐' AND t.province = '安徽' AND t.vender_name IN ('家家悦') THEN '烟台'
           WHEN t.brand = '圣农' AND t.province IN ('福建') AND t.vender_name IN ('大润发') THEN t.branch_name                    
           WHEN t.brand = '圣农' AND t.province IN ('广东','广西','云南','贵州','海南') AND t.vender_name IN ('大润发') THEN '广东省区'
           WHEN t.brand = '圣农' AND t.shop_type = 'NKA' THEN 'NKA'
           WHEN t.brand = '圣农' AND t.province NOT IN ('广东','广西','云南','贵州','福建','海南') AND t.vender_name IN ('大润发') THEN 'NKA'
           ELSE t.branch_name
    END AS branch_name,
    CASE 
        WHEN t.brand = '科赴' AND t.collect_upc IN ('6934523161488','6934523161501','6917878071121','312547781305','6907376374039','9300607310009','312547700207','312547781350') THEN NULL
        ELSE t.brand 
    END AS brand_filter_condition,
    t.brand_bear_pct,
    t.ds
FROM (
    SELECT  t1.brand,
            t1.platform,
            t1.order_month,
            t1.order_date,
            t1.order_id,
            t1.order_create_time,
            t1.order_finish_time,
            t1.order_type,
            t1.activity_type,
            t1.activity_name,
            t1.collect_coupon_name,
            t1.coupon_threshold,
            t1.coupon_face_value,
            t1.channel_name,
            t1.store_name,
            t1.collect_province,
            t1.collect_city,
            t1.collect_upc,
            t1.price,
            t1.sales_volume,
            CASE WHEN t1.platform = '多点' AND t1.brand = '科赴' AND t1.rsp > 0 THEN t1.sales_volume * t1.rsp ELSE t1.activity_gmv END AS activity_gmv,
            t1.activity_expense,
            t1.activity_expense_with_tax,
            t1.coupon_name,
            t1.coupon_type,
            t1.upc,
            t1.product_name,
            t1.sub_brand,
            t1.category1,
            t1.category2,
            t1.vender_name,
            t1.shop_type,
            t1.standard_city,
            t1.province,
            t1.area,
            t1.branch_name,
            t1.coupon_group,
            t1.expense_party,
            t1.expense_group,
            t1.coupon_discount,
            CAST((
                CASE 
                    -- 科赴品牌的券力度规则（20档）
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '1.00' AND t1.coupon_discount >= '0.975' THEN '100%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.975' AND t1.coupon_discount >= '0.925' THEN '95%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.925' AND t1.coupon_discount >= '0.875' THEN '90%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.875' AND t1.coupon_discount >= '0.825' THEN '85%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.825' AND t1.coupon_discount >= '0.775' THEN '80%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.775' AND t1.coupon_discount >= '0.725' THEN '75%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.725' AND t1.coupon_discount >= '0.675' THEN '70%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.675' AND t1.coupon_discount >= '0.625' THEN '65%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.625' AND t1.coupon_discount >= '0.575' THEN '60%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.575' AND t1.coupon_discount >= '0.525' THEN '55%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.525' AND t1.coupon_discount >= '0.475' THEN '50%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.475' AND t1.coupon_discount >= '0.425' THEN '45%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.425' AND t1.coupon_discount >= '0.375' THEN '40%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.375' AND t1.coupon_discount >= '0.325' THEN '35%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.325' AND t1.coupon_discount >= '0.275' THEN '30%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.275' AND t1.coupon_discount >= '0.225' THEN '25%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.225' AND t1.coupon_discount >= '0.175' THEN '20%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.175' AND t1.coupon_discount >= '0.125' THEN '15%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.125' AND t1.coupon_discount >= '0.075' THEN '10%'
                    WHEN t1.brand = '科赴' AND t1.coupon_discount < '0.075' AND t1.coupon_discount >= '0' THEN '5%'
                    -- 其他品牌的券力度规则（5档）
                    WHEN t1.brand != '科赴' AND t1.coupon_discount < '0.6' THEN '6折以下'
                    WHEN t1.brand != '科赴' AND t1.coupon_discount >= '0.6' AND t1.coupon_discount < '0.7' THEN '6～7折'
                    WHEN t1.brand != '科赴' AND t1.coupon_discount >= '0.7' AND t1.coupon_discount < '0.8' THEN '7～8折'
                    WHEN t1.brand != '科赴' AND t1.coupon_discount >= '0.8' AND t1.coupon_discount < '0.9' THEN '8～9折'
                    WHEN t1.brand != '科赴' AND t1.coupon_discount >= '0.9' THEN '9折以上'
                    WHEN t1.coupon_discount = 'Others' THEN 'Others'
                END
            ) AS STRING) AS coupon_discount_rate,
            CASE 
                WHEN t1.brand = '科赴' THEN COALESCE(gts_d.product_gts * t1.sales_volume, 0)
                ELSE t1.activity_gmv * gts.gts_coefficient
            END AS gts_activity_gmv,
            t1.tier1,
            t1.tier2,
            t1.tier3,
            t1.collect_product_name,
            t1.discounted_sales_num,
            t1.sales_order_num,
            t1.activity_attribution,
            t1.settlement_entity,
            t1.create_coupon_type,
            t1.standard_province,
            t1.standard_province_code,
            t1.standard_city1,
            t1.standard_city_code,
            t1.product_line,
            t1.shop_type_1,
            t1.size,
            t1.lowest_price,
            t1.highest_price,
            t1.promotion_price,
            t1.flavor,
            t1.launch_date,
            t1.product_role,
            t1.packaging,
            t1.is_main_push_product,
            t1.sub_sidiary,
            t1.category3,
            t1.mt_sub_brand,
            t1.campaign_name,
            IF(vt.collect_store_name IS NOT NULL, 1, 0) AS is_sdc,
            NULL AS brand_bear_pct,
            t1.ds
    FROM (
        SELECT  t1.brand,
                t1.platform,
                t1.order_month,
                t1.order_date,
                t1.order_id,
                t1.order_create_time,
                t1.order_finish_time,
                t1.order_type,
                CASE   WHEN t1.platform = '美团' AND t1.brand = '可口可乐' AND t1.coupon_group NOT LIKE '%券%' THEN t1.coupon_name_non_coupon
                       ELSE t1.activity_type
                END AS activity_type,
                t1.activity_name,
                CASE WHEN t1.platform = '美团' THEN t1.activity_type
                     WHEN t1.platform IN ('饿了么', '淘鲜达') THEN NULL
                     WHEN t1.platform IN ('京东', '多点') THEN t1.coupon_name
                     ELSE t1.coupon_name 
                END AS collect_coupon_name,
                t1.coupon_threshold,
                t1.coupon_face_value,
                t1.channel_name,
                t1.store_name,
                t1.collect_province AS collect_province,
                t1.collect_city AS collect_city,
                t1.upc_code AS collect_upc,
                t1.price,
                t1.sales_volume,
                t1.activity_gmv,
                t1.activity_expense,
                t1.activity_expense * 1.06 AS activity_expense_with_tax,
                -- coupon_name: 根据平台和coupon_group重新计算（完整还原原版逻辑）
                CASE
                    -- 美团平台规则
                    WHEN t1.platform = '美团' THEN
                        CASE
                            WHEN t1.coupon_group LIKE '%券%' THEN CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                            WHEN t1.coupon_group LIKE '%单品减运%' OR t1.coupon_group LIKE '%单品减运费%' THEN '单品减运'
                            WHEN t1.coupon_group LIKE '%N件优惠%' OR t1.coupon_group LIKE '%第N件优惠%' OR t1.coupon_group LIKE '%X件N折%' OR t1.coupon_group LIKE '%X件优惠%' THEN '多件多折'
                            WHEN t1.coupon_group LIKE '%加价购%' OR t1.coupon_group LIKE '%加购价%' THEN '加价购'
                            WHEN t1.coupon_group LIKE '%折扣%' OR t1.coupon_group LIKE '%单品折扣%' OR t1.coupon_group LIKE '%折扣品%' OR t1.coupon_group LIKE '%单品秒杀%' THEN '单品特价'
                            ELSE t1.coupon_group
                        END
                    -- 饿了么平台规则
                    WHEN t1.platform = '饿了么' THEN
                        CASE
                            WHEN t1.coupon_group IN ('品牌联盟券', '超级品牌券', '商品满减券', '商品满减促销') THEN CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                            WHEN t1.coupon_group LIKE '%第N件折扣%' OR t1.coupon_group LIKE '%第N件特价%' THEN '多件多折'
                            WHEN t1.coupon_group = '配送费满减券' THEN '单品减运'
                            WHEN t1.coupon_group IN ('买返购物金', '全能买返消费金') THEN '买返购物金'
                            WHEN t1.coupon_group IN ('单品特价', '单品特价券', '单品一口价') THEN '单品特价'
                            WHEN t1.coupon_group = '一起赚' THEN '一起赚'
                            WHEN t1.coupon_group = '顺手买' THEN '顺手买'
                            WHEN t1.coupon_group = '随心配' THEN '随心配'
                            ELSE t1.coupon_group
                        END
                    -- 京东到家平台规则
                    WHEN t1.platform = '京东到家' THEN
                        CASE
                            WHEN t1.coupon_group IN ('优惠券', '满减', '共享促销员') THEN CONCAT('满',t1.coupon_threshold,'减',t1.coupon_face_value)
                            WHEN t1.coupon_group IN ('单品减运', '运费券') THEN '单品减运'
                            WHEN t1.coupon_group = '秒杀' THEN '单品特价'
                            WHEN t1.coupon_group = '共享促销员' THEN '共享促销员'
                            ELSE t1.coupon_group
                        END
                    -- 淘鲜达平台规则
                    WHEN t1.platform = '淘鲜达' THEN
                        CASE
                            WHEN t1.coupon_group IN ('商品券', '淘鲜达新商品券', '联合品牌券', '三方混补联合品牌券', '三方混补商品券') THEN CONCAT('满', t1.coupon_threshold, '减', t1.coupon_face_value)
                            WHEN t1.coupon_group = '单品买赠' THEN '单品买赠'
                            WHEN t1.coupon_group = '品牌买返购物金' THEN '买返购物金'
                            WHEN t1.coupon_group = '品牌福袋' THEN '品牌福袋'
                            WHEN t1.coupon_group = '单品一口价' THEN '单品特价'
                            WHEN t1.coupon_group = '联合品牌运费' THEN '单品减运'
                            ELSE t1.coupon_group
                        END
                    -- 多点平台规则
                    WHEN t1.platform = '多点' THEN
                        CASE
                            WHEN t1.coupon_group IN ('满减券', '现金券', '联合券', '品牌券') THEN CONCAT('满', t1.coupon_threshold, '减', t1.coupon_face_value)
                            WHEN t1.coupon_group = '折扣券' THEN '单品特价'
                            ELSE t1.coupon_group
                        END
                    -- 默认情况
                    ELSE t1.coupon_group
                END AS coupon_name,
                t1.coupon_type,
                t3.upc,
                t3.product_name,
                t3.sub_brand,
                t3.category1,
                t3.category2,
                CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.vender_name, vender_kefu.vender_name)
                       ELSE t4.vender_name
                END AS vender_name,
                CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.shop_type, vender_kefu.shop_type)
                       WHEN t1.brand = '圣农' AND t5.province IN ('广东','广西','云南','贵州','福建','海南') AND t4.vender_name = '大润发' THEN '客营'
                       ELSE t4.shop_type
                END AS shop_type,
                t5.standard_city,
                t5.province,
                t5.area,
                t5.branch_name,
                t1.coupon_group,
                t1.expense_party,
                t1.expense_group,
                t1.coupon_name_non_coupon,
                t1.coupon_discount,
                CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier1, vender_kefu.tier1)
                       ELSE t4.tier1
                END AS tier1,
                CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier2, vender_kefu.tier2)
                       ELSE t4.tier2
                END AS tier2,
                CASE   WHEN t1.brand = '科赴' THEN COALESCE(sdc_vender.tier3, vender_kefu.tier3)
                       ELSE t4.tier3
                END AS tier3,
                t1.collect_product_name,
                t1.discounted_sales_num,
                t1.sales_order_num,
                t1.activity_attribution,
                t1.settlement_entity,
                t1.create_coupon_type,
                t5.standard_province,
                t5.standard_province_code,
                t5.standard_city1,
                t5.standard_city_code,
                t3.product_line,
                t3.rsp,
                CASE   WHEN t1.brand = '科赴' THEN vender_kefu.shop_type_1
                       ELSE t4.shop_type_1
                END AS shop_type_1,
                t3.size,
                t3.lowest_price,
                t3.highest_price,
                t3.promotion_price,
                t3.flavor,
                t3.launch_date,
                t3.product_role,
                t3.packaging,
                t3.is_main_push_product,
                t3.sub_sidiary,
                t3.category3,
                t3.mt_sub_brand,
                t1.campaign_name,
                t6.brand_name,
                t1.ds
        FROM (SELECT * FROM dwp_dev.dwd_activity_multi_platform_basic_full_d WHERE ds BETWEEN '${bizdate_start}' AND '${bdp.system.bizdate}') t1
        LEFT JOIN   (
                        SELECT  brand, collect_upc, upc, product_name, sub_brand, category1, category2, product_line,
                                COALESCE(rsp, 0) AS rsp, size, lowest_price, highest_price, promotion_price, flavor,
                                launch_date, product_role, packaging, is_main_push_product, sub_sidiary, category3, mt_sub_brand
                        FROM    dwp_prd.dim_t_datatable_product_info
                    ) t3 ON t1.brand = t3.brand AND t1.upc_code = t3.collect_upc
        LEFT JOIN   (
                        SELECT  DISTINCT brand, platform, TRIM(collect_vender_name) AS collect_vender_name, TRIM(vender_name) AS vender_name,
                                COALESCE(shop_type, '') AS shop_type, COALESCE(tier1, '') AS tier1, COALESCE(tier2, '') AS tier2,
                                COALESCE(tier3, '') AS tier3, COALESCE(shop_type_1, '') AS shop_type_1 
                        FROM    dwp_prd.dim_t_datatable_vender_type
                        WHERE   brand != '科赴'
                    ) t4 ON t1.brand = t4.brand AND t1.platform = t4.platform AND TRIM(t1.channel_name) = TRIM(t4.collect_vender_name)
        LEFT JOIN   (
                        SELECT  DISTINCT brand, platform, TRIM(collect_vender_name) AS collect_vender_name, TRIM(vender_name) AS vender_name,
                                COALESCE(shop_type, '') AS shop_type, COALESCE(shop_type_1, '') AS shop_type_1, COALESCE(tier1, '') AS tier1,
                                COALESCE(tier2, '') AS tier2, COALESCE(tier3, '') AS tier3, '2025' AS order_year
                        FROM    dwp_prd.dim_t_datatable_vender_type
                        WHERE   brand = '科赴'
                        UNION ALL
                        SELECT  brand, platform, collected_vender_name AS collect_vender_name, standard_vender_name AS vender_name,
                                vender_type AS shop_type, '' AS shop_type_1, tier_1 AS tier1, tier_2 AS tier2, tier_3 AS tier3, order_year
                        FROM    dwp_prd.dim_t_datatable_vender_type_kefu
                    ) vender_kefu ON t1.brand = vender_kefu.brand AND t1.platform = vender_kefu.platform
                                     AND t1.channel_name = vender_kefu.collect_vender_name AND SUBSTR(t1.ds, 1, 4) = vender_kefu.order_year
        LEFT JOIN   (
                        SELECT  brand, city, standard_city, province, area, standard_province, standard_province_code, standard_city1,
                                standard_city_code, branch_name
                        FROM    dwp_prd.dim_t_datatable_city_area
                    ) t5 ON t1.brand = t5.brand AND t1.collect_city = t5.city
        LEFT JOIN   (
                        SELECT  brand, platform, order_month, collect_store_name, collect_province, collect_city, collect_vender_name,
                                vender_name, shop_type, tier1, tier2, tier3
                        FROM    dwp_prd.dim_t_datatable_sdc_vender_type
                        WHERE   brand = '科赴'
                    ) sdc_vender ON t1.brand = sdc_vender.brand AND t1.platform = sdc_vender.platform
                                    AND t1.channel_name = sdc_vender.collect_vender_name
                                    AND SUBSTR(TO_CHAR(TO_DATE(t1.ds, 'yyyymmdd'), 'yyyymmdd'), 1, 6) = sdc_vender.order_month
        LEFT JOIN   dwp_prd.dim_marketing_brand_id_name t6 ON t1.activity_type = t6.brand_name
    ) t1
    LEFT JOIN   dwp_prd.dim_t_datatable_kefu_gts_list gts ON t1.brand = gts.brand AND t1.sub_brand = gts.sub_brand
    LEFT JOIN   (
                    SELECT  DISTINCT brand, platform, order_month, collect_city, collect_store_name
                    FROM    dwp_prd.dim_t_datatable_sdc_vender_type
                ) vt ON t1.brand = vt.brand AND t1.platform = vt.platform
                         AND SUBSTR(TO_CHAR(TO_DATE(t1.ds, 'yyyymmdd'), 'yyyymmdd'), 1, 6) = vt.order_month
                         AND t1.collect_city = vt.collect_city AND t1.store_name = vt.collect_store_name
    LEFT JOIN   dwp_prd.ods_upload_excel_product_gts_mon_detail gts_d ON REPLACE(SUBSTR(t1.ds, 1, 6), '-', '') = gts_d.mon
                         AND t1.upc = gts_d.upc
) t;
