SELECT 
    a.brand
    ,a.platform
    ,a.province_brand
    ,a.province_platform
    ,a.city_brand
    ,a.city_platform
    ,a.brand_poi_id
    ,a.mt_poi_id
    ,CASE WHEN a.brand = '雀巢' THEN b.brand_store_name ELSE a.store_name_brand END AS store_name_brand
    ,a.store_name_platform
    ,a.store_address AS address
    ,a.brand_tags
    ,a.poi_type
    ,a.channel_name AS ka_name
    ,a.channel_type AS bu
    ,a.attribution_type AS re_type
    ,a.can_monitor AS is_monitored_store
    ,a.business_region AS region
    ,a.sales AS salesman
    ,a.asm as sales_manager
    ,a.segmentation
    ,a.mt_is_white
    ,a.poi_is_open AS is_open
    ,a.create_time
FROM  dwp_prd.ods_dim_shining_store_detail_da a

LEFT JOIN dwp_prd.dim_store_matching_qc b
ON b.eleme_store_id = a.mt_poi_id


WHERE a.ds = '${bizdate}'
;
