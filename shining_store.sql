-- =====================================================
-- 表名: dws_supply_shining_store_summary_inc_d
-- 功能: 门店级别的必分销品SKU指标汇总表（增量）
-- 说明: 从dws_supply_shining_store_upc_group_status_summary_inc_d表按门店维度聚合必分销品的商品状态指标
-- 数据范围: 仅限必分销品(is_mand_sales=1)
-- 数据来源: dws_supply_shining_store_upc_group_status_summary_inc_d (已按选品标签组聚合)
-- =====================================================

INSERT OVERWRITE TABLE dwp_dev.dws_supply_shining_store_summary_inc_d PARTITION(ds,brand_md5)
SELECT
    -- ============================================================================
    -- 第一层：平台和品牌维度
    -- ============================================================================
    platform,                                            -- 平台
    brand,                                               -- 品牌
    sub_brand_combine,                                   -- 汇总子品牌
    area,                                                -- 区域代码

    -- ============================================================================
    -- 第二层：地域维度
    -- ============================================================================
    province_name,                                       -- 省份名称
    province_code,                                       -- 省份编码
    city_name,                                           -- 城市名称
    city_code,                                           -- 城市编码

    -- ============================================================================
    -- 第三层：渠道和供应商维度
    -- ============================================================================
    branch_name,                                         -- 分公司
    shop_type,                                           -- 店铺类型
    vender_name,                                         -- 供应商名称/门店品牌

    -- ============================================================================
    -- 第四层：门店维度
    -- ============================================================================
    store_id,                                            -- 门店唯一标识ID
    store_code,                                          -- 品牌+平台+门店唯一标识
    store_name,                                          -- 门店名称
    store_address,                                       -- 门店详细地址
    store_lng,                                           -- 门店经度
    store_lat,                                           -- 门店纬度
    is_monitored_store,                                  -- 是否监控门店

    -- ============================================================================
    -- 第五层：商品SKU指标（当日快照）
    -- ============================================================================
    cast(sum(msg_tag_num) as int) AS sku_doing_num,                                    -- 当日必分销品SKU数
    cast(sum(CASE WHEN onsale_proportion_rate_tag_max is not null THEN 1 ELSE 0 END) as int) AS sku_attendance_doing_num,          -- 当日出勤必分销品SKU数
    cast(sum(is_create) as int) AS sku_create_doing_num,                  -- 当日已建品SKU数
    cast(sum(is_quantity_not_exist) as int) AS sku_stock_not_listed_num,  -- 当日有库存未上架SKU数
    cast(sum(is_no_quantity_not_exist) as int) AS sku_no_stock_not_listed_num,  -- 当日无库存未上架SKU数
    cast(sum(is_exist) as int) AS sku_listing_doing_num,                  -- 当日已上架SKU数
    cast(sum(is_online) as int) AS sku_online_doing_num,                  -- 当日在线SKU数
    max(onsale_proportion_rate_tag_max) AS sku_can_sale_time_rate,                           -- 当日可销售时间占比
    cast(sum(is_sale_out) as int) AS sku_sale_out_doing_num,              -- 当日售罄SKU数
    cast(sum(is_sold) as int) AS sku_moving_sale_doing_num,               -- 当日动销SKU数
    cast(sum(is_picture_info_complete) as int) AS sku_pic_complete_num,  -- 当日图片完整SKU数
    cast(sum(CASE WHEN stock_level = '低库存' THEN 1 ELSE 0 END) as int) AS sku_low_stock_num,             -- 当日低库存SKU数
    '' as select_sku_tags,
    MAX(CASE WHEN COALESCE(product_line,'') <> '' THEN product_line END),
    ds,
    md5(brand)
FROM dwp_dev.dws_supply_shining_store_upc_group_status_summary_inc_d

WHERE ds >= CASE
            WHEN WEEKDAY(to_date('${bizdate}', 'yyyymmdd')) = 6  -- 传入日期是周六
            THEN to_char(dateadd(to_date('${bizdate}', 'yyyymmdd'), -6, 'dd'), 'yyyymmdd')  -- 本周一
            ELSE '${bizdate}'  -- 传入日期
        END
    AND ds <= '${bizdate}'  -- 昨日（无论是否周日，结束日期都是昨日）
    -- AND is_mand_sales = 1                                  -- 数据范围限定：仅必分销品

-- 按门店维度分组
GROUP BY
    -- 第一层：平台和品牌维度
    platform,
    brand,
    sub_brand_combine,
    area,

    -- 第二层：地域维度
    province_name,
    province_code,
    city_name,
    city_code,

    -- 第三层：渠道和供应商维度
    branch_name,
    shop_type,
    vender_name,

    -- 第四层：门店维度
    store_id,
    store_code,
    store_name,
    store_address,
    store_lng,
    store_lat,
    is_monitored_store,
    ds
;


