--odps sql 
--********************************************************************--
--author: 
--create time: 2025-10-29 16:26:17
--optimized: 2026-01-26
--comment: 员工-门店权限映射表
--********************************************************************--

-- ================================================================================
-- 【业务背景】
-- ================================================================================
-- 本 SQL 用于构建「员工-门店权限映射表」，解决的核心问题是：
--     "每个销售员工能看到/负责哪些门店？"
--
-- 【数据来源】
--   - dim_sfa_employee_info: 员工主数据（含上级ID列表）
--   - dim_sfa_employee_work_dimension_relation: 员工工作维度条件（SQL条件字符串）
--   - dim_shining_store_detail: 门店主数据
--
-- 【业务规则】
-- 1. 员工的门店权限由「工作维度条件」决定，存储格式为 SQL 条件字符串，例如：
--    - work_where_sql:     "city_platform in ('北京','上海') and bu in ('华北')"
--    - work_not_where_sql: "ka_name in ('测试KA')"
--   
-- 2. 条件字段支持 4 个层级（从粗到细）：
--    - 1.城市: city_platform
--    - 2.业务单元: bu
--    - 3.KA客户: ka_name
--    - 4.门店: mt_poi_id
--
-- 3. 匹配逻辑：
--    - IN 条件：有条件则必须匹配，无条件则跳过该层级
--    - NOT IN 条件：在最终结果中排除
--
-- 4. 员工层级：通过 superior_ids 字段递归计算，用于组织架构展示
--
-- 【处理流程概览】
--   PART 1: 员工层级计算
--     1.1 拆分上级ID列表 -> 建立上下级关系
--     1.2 反向聚合 -> 每个上级的下级列表
--     1.3 递归计算 -> 每个员工的层级深度
--     1.4 汇总 -> 最终层级信息
--
--   PART 2: 员工条件解析
--     2.1 拆分条件字符串 -> 按 'and' 分割
--     2.2 展开条件数组 -> 标记 IN/NOT IN
--     2.3 正则解析 -> 提取字段名和值列表
--     2.4 展开字段值 -> 单个值记录
--     2.5 预计算标志位 -> 员工有哪些条件
--     2.6 分组 IN 条件 -> 按字段类型分表
--     2.7 分组 NOT IN 条件 -> 按字段类型分表
--
--   PART 3: 人店映射匹配
--     3.1 城市层级匹配 -> 有城市条件的员工匹配门店
--     3.2 BU层级匹配 -> 在城市结果上叠加BU过滤 + 无城市条件的直接BU匹配
--     3.3 KA层级匹配 -> 同上逻辑
--     3.4 门店层级匹配 -> 同上逻辑
--     3.5 排除过滤 -> 剔除 NOT IN 条件的门店
--     最终输出 -> 关联层级信息，写入目标表
--
-- 【输出字段说明】
--   employee_id: 员工ID
--   employee_name: 员工姓名
--   subordinate_ids: 直接下级员工ID列表（逗号分隔）
--   level: 组织层级深度（1=最高层）
--   province: 门店所属省份
--   city: 门店所属城市
--   store_id: 门店ID（平台侧）
--   store_name: 门店名称（平台侧）
--   platform: 平台
--   brand: 品牌
--   store_id_brand: 门店ID（品牌侧）
--   store_name_brand: 门店名称（品牌侧）
-- ================================================================================

-- ============================================================
-- 性能优化设置（需要在运行主SQL前单独执行，或在DataWorks中配置为会话参数）
-- ============================================================
SET odps.sql.rcte.max.iterate.num = 100;

-- ============================================================
-- PART 1: 员工层级计算（递归）
-- 目的：计算每个员工的层级深度和下级员工列表
-- ============================================================

-- 1.1 建立直接上下级关系表
-- 原始数据: employee_id=E003, superior_ids=E001#E002 (张三有两个上级)
-- 展开后: (E003, E001), (E003, E002)
WITH RECURSIVE emp_superior_exploded AS (
    SELECT  emp.employee_id AS subordinate_id
            ,emp.employee_name AS subordinate_name
            ,emp.platform
            ,emp.brand
            ,TRIM(superior_id) AS superior_id
    FROM    dwp_prd.dim_sfa_employee_info emp
    LATERAL VIEW EXPLODE(SPLIT(emp.superior_ids, '#')) exploded AS superior_id
)

-- 1.2 反向聚合：为每个上级收集其直接下级列表
-- 结果示例: E001 -> subordinate_ids=E003,E004
,emp_with_subordinates AS (
    SELECT  emp.employee_id 
            ,emp.employee_name 
            ,emp.platform
            ,emp.brand
            ,emp.superior_ids
            ,sub_agg.subordinate_ids
    FROM    dwp_prd.dim_sfa_employee_info emp
    LEFT JOIN (
        SELECT  superior_id AS employee_id
                ,CONCAT_WS(',', COLLECT_SET(subordinate_id)) AS subordinate_ids
        FROM    emp_superior_exploded
        GROUP BY superior_id
    ) sub_agg
    ON emp.employee_id = sub_agg.employee_id
)

-- 1.3 递归计算员工层级（从顶级开始，逐层向下）
-- 递归过程: 第1轮找没有上级的员工(level=1) -> 第2轮找其下级(level=2) -> ...
,emp_hierarchy_recursive AS (
    -- 基础：顶级员工（没有上级）= level 1
    SELECT  employee_id
            ,employee_name
            ,platform
            ,brand
            ,superior_ids
            ,1 AS level
    FROM    dwp_prd.dim_sfa_employee_info
    WHERE   superior_ids IS NULL 
    OR      TRIM(superior_ids) = ''
    
    UNION ALL
    
    -- 递归：基于直接上级关系计算下级层级
    SELECT  child_emp.employee_id
            ,child_emp.employee_name
            ,child_emp.platform
            ,child_emp.brand
            ,child_emp.superior_ids
            ,parent.level + 1 AS level
    FROM    emp_hierarchy_recursive parent
    JOIN    emp_superior_exploded rel
    ON      parent.employee_id = rel.superior_id
    JOIN    dwp_prd.dim_sfa_employee_info child_emp
    ON      rel.subordinate_id = child_emp.employee_id
)

-- 1.4 最终层级汇总：取最大层级，关联下级列表
,emp_final_level AS (
    SELECT  employee_id
            ,employee_name
            ,platform
            ,brand
            ,MAX(level) AS level
            ,subordinate_ids
    FROM (
        SELECT  sub.employee_id
                ,sub.employee_name
                ,sub.platform
                ,sub.brand
                ,hier.level
                ,COALESCE(sub.subordinate_ids, '') AS subordinate_ids
        FROM    emp_with_subordinates sub
        LEFT JOIN emp_hierarchy_recursive hier
        ON      hier.employee_id = sub.employee_id
    ) combined
    GROUP BY employee_id, employee_name, platform, brand, subordinate_ids
)

-- ============================================================
-- PART 2: 员工工作条件解析
-- 目的：将 work_where_sql / work_not_where_sql 解析为结构化条件
-- ============================================================

-- 2.1 拆分条件字符串：按 ' and ' 分割为数组
-- 原始: "city_platform in ('...') and bu in ('...')" -> 拆分为数组
,emp_work_condition_raw AS (
    SELECT  work_rel.employee_id
            ,emp.employee_name
            ,emp.platform
            ,emp.brand 
            ,SPLIT(REGEXP_REPLACE(TRIM(work_rel.work_where_sql), '\\s+and\\s+', ' and '), ' and ') AS in_conditions
            ,SPLIT(REGEXP_REPLACE(TRIM(work_rel.work_not_where_sql), '\\s+and\\s+', ' and '), ' and ') AS notin_conditions
    FROM    dwp_prd.dim_sfa_employee_work_dimension_relation work_rel
    LEFT JOIN dwp_prd.dim_sfa_employee_info emp
    ON      work_rel.employee_id = emp.employee_id
)

-- 2.2 展开条件数组，标记 IN/NOT IN 类型
,emp_condition_exploded AS (
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,TRIM(cond) AS condition_item
            ,'IN' AS condition_type
    FROM    emp_work_condition_raw
    LATERAL VIEW EXPLODE(in_conditions) exploded AS cond
    WHERE   TRIM(cond) != ''
    
    UNION ALL
    
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,TRIM(cond) AS condition_item
            ,'NOT IN' AS condition_type
    FROM    emp_work_condition_raw
    LATERAL VIEW EXPLODE(notin_conditions) exploded AS cond
    WHERE   TRIM(cond) != ''
)

-- 2.3 正则解析：提取字段名和值列表
-- 仅处理字段: city_platform, bu, ka_name, mt_poi_id
,emp_condition_parsed AS (
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,condition_type
            ,REGEXP_EXTRACT(condition_item, '^(\\w+)\\s+(?:not\\s+)?in\\s*\\(', 1) AS field_name
            ,REGEXP_EXTRACT(condition_item, '(?:not\\s+)?in\\s*\\(([^)]*)\\)', 1) AS field_values
    FROM    emp_condition_exploded
    WHERE   condition_item RLIKE '^(province_platform|city_platform|bu|ka_name|mt_poi_id)\\s+(not\\s+)?in\\s*\\('
)

-- 2.4 展开字段值为单个值（最终的条件明细表）
-- 这张表是后续所有匹配的基础
,emp_condition_detail AS (
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,condition_type
            ,field_name
            ,REGEXP_REPLACE(TRIM(value_item), '^[\'"]|[\'"]$', '') AS field_value
    FROM    emp_condition_parsed
    LATERAL VIEW EXPLODE(SPLIT(REGEXP_REPLACE(field_values, '[\'"]', ''), ',')) exploded AS value_item
    WHERE   field_values IS NOT NULL 
    AND     field_values != ''
    AND     TRIM(value_item) != ''
)

-- 2.5 预计算标志位：每个员工在各维度是否有 IN 条件
-- 作用：后续判断"员工是否有某层级条件"时，直接查这张表，避免多次EXISTS子查询
,emp_has_condition_flag AS (
    SELECT  employee_id
            ,brand
            ,MAX(CASE WHEN field_name = 'city_platform' AND condition_type = 'IN' THEN 1 ELSE 0 END) AS has_city_in
            ,MAX(CASE WHEN field_name = 'bu' AND condition_type = 'IN' THEN 1 ELSE 0 END) AS has_bu_in
            ,MAX(CASE WHEN field_name = 'ka_name' AND condition_type = 'IN' THEN 1 ELSE 0 END) AS has_ka_in
            ,MAX(CASE WHEN field_name = 'mt_poi_id' AND condition_type = 'IN' THEN 1 ELSE 0 END) AS has_poi_in
    FROM    emp_condition_detail
    GROUP BY employee_id, brand
)

-- 2.6 将 IN 条件按字段分组为独立的匹配表
-- 后续需要用这些表与门店表 JOIN 匹配

-- 城市条件表：员工可以看哪些城市的门店
,emp_city_in_list AS (
    SELECT  employee_id, employee_name, brand, platform, field_value AS city_platform
    FROM    emp_condition_detail
    WHERE   field_name = 'city_platform' AND condition_type = 'IN'
)

-- BU条件表：员工可以看哪些业务单元的门店
,emp_bu_in_list AS (
    SELECT  employee_id, employee_name, brand, platform, field_value AS bu
    FROM    emp_condition_detail
    WHERE   field_name = 'bu' AND condition_type = 'IN'
)

-- KA条件表：员工可以看哪些KA客户的门店
,emp_ka_in_list AS (
    SELECT  employee_id, employee_name, brand, platform, field_value AS ka_name
    FROM    emp_condition_detail
    WHERE   field_name = 'ka_name' AND condition_type = 'IN'
)

-- 门店条件表：员工可以看哪些具体门店
,emp_poi_in_list AS (
    SELECT  employee_id, employee_name, brand, platform, field_value AS mt_poi_id
    FROM    emp_condition_detail
    WHERE   field_name = 'mt_poi_id' AND condition_type = 'IN'
)

-- 2.7 将 NOT IN 条件按字段分组为排除表
-- 作用：最后一步用于剔除不允许看的门店

-- 城市排除表
,emp_city_notin_list AS (
    SELECT  employee_id, brand, field_value AS city_platform
    FROM    emp_condition_detail
    WHERE   field_name = 'city_platform' AND condition_type = 'NOT IN'
)

-- BU排除表
,emp_bu_notin_list AS (
    SELECT  employee_id, brand, field_value AS bu
    FROM    emp_condition_detail
    WHERE   field_name = 'bu' AND condition_type = 'NOT IN'
)

-- KA排除表
,emp_ka_notin_list AS (
    SELECT  employee_id, brand, field_value AS ka_name
    FROM    emp_condition_detail
    WHERE   field_name = 'ka_name' AND condition_type = 'NOT IN'
)

-- 门店排除表
,emp_poi_notin_list AS (
    SELECT  employee_id, brand, field_value AS mt_poi_id
    FROM    emp_condition_detail
    WHERE   field_name = 'mt_poi_id' AND condition_type = 'NOT IN'
)

-- ============================================================
-- PART 3: 人店映射匹配（按层级过滤）
-- 目的：根据员工条件匹配门店，输出员工-门店关系
-- ============================================================
--
-- 层级过滤核心逻辑说明
-- =====================
--
-- 员工条件示例：
-- +--------+-------------+--------+--------+----------+
-- | 员工   | 城市条件     | BU条件 | KA条件 | 门店条件  |
-- +--------+-------------+--------+--------+----------+
-- | 张三   | 北京,上海    | 华北   | (无)   | (无)      |
-- | 李四   | (无)        | 华南   | (无)   | (无)      |
-- | 王五   | (无)        | (无)   | (无)   | POI001    |
-- +--------+-------------+--------+--------+----------+
--
-- 匹配规则：
-- 1. 张三：有城市条件 -> 先按城市匹配 -> 再按BU过滤
--    结果：北京+华北的门店 + 上海+华北的门店
-- 2. 李四：无城市条件，有BU条件 -> 直接按BU匹配（跳过城市层）
--    结果：所有华南的门店
-- 3. 王五：无城市/BU/KA条件，有门店条件 -> 直接按门店匹配
--    结果：POI001 这一家门店
--
-- 简化理解：从最粗的层级开始匹配，有条件就过滤，没条件就跳过

-- 3.1 城市层级过滤
-- 入口：有城市条件的员工
-- 操作：员工的城市条件 JOIN 门店表的城市字段
-- 结果：这些员工能看到的「城市匹配」的门店
,city_filtered_stores AS (
    SELECT  /*+MAPJOIN(emp_city)*/
            DISTINCT 
            store.mt_poi_id
            ,store.store_name_platform
            ,store.brand_poi_id
            ,store.store_name_brand
            ,store.ka_name
            ,store.city_platform
            ,store.bu
            ,store.province_platform
            ,emp_city.employee_id
            ,emp_city.employee_name
            ,emp_city.brand
            ,store.platform 
    FROM    dwp_prd.dim_shining_store_detail store
    JOIN    emp_city_in_list emp_city
    ON      store.city_platform = emp_city.city_platform
    AND     store.brand = emp_city.brand
)

-- 3.2 BU 层级过滤
-- 两个分支：
-- 分支1（有城市条件的员工）：
--   输入：city_filtered_stores（已按城市过滤的结果）
--   逻辑：如果员工还有BU条件，则进一步过滤；没有BU条件则保留所有城市结果
-- 分支2（无城市条件的员工）：
--   输入：直接从门店表开始
--   逻辑：按BU条件匹配门店
,bu_filtered_stores AS (
    -- 分支1：有城市条件的员工，在城市结果基础上按 BU 过滤
    SELECT  city_store.mt_poi_id
            ,city_store.store_name_platform
            ,city_store.brand_poi_id
            ,city_store.store_name_brand
            ,city_store.ka_name
            ,city_store.city_platform
            ,city_store.bu
            ,city_store.province_platform
            ,city_store.employee_id
            ,city_store.employee_name
            ,city_store.brand
            ,city_store.platform 
    FROM    city_filtered_stores city_store
    LEFT JOIN emp_has_condition_flag flag
    ON      city_store.employee_id = flag.employee_id
    AND     city_store.brand = flag.brand
    LEFT JOIN emp_bu_in_list bu_match
    ON      city_store.employee_id = bu_match.employee_id
    AND     city_store.brand = bu_match.brand
    AND     city_store.bu = bu_match.bu
    WHERE   
            -- 情况1：员工没有 BU 条件，保留所有城市结果
            (COALESCE(flag.has_bu_in, 0) = 0)
            -- 情况2：员工有 BU 条件，且当前门店匹配
    OR      (flag.has_bu_in = 1 AND bu_match.employee_id IS NOT NULL)
    
    UNION ALL
    
    -- 分支2：无城市条件的员工，直接按 BU 条件匹配门店
    SELECT  /*+MAPJOIN(emp_bu,flag)*/
            DISTINCT 
            store.mt_poi_id
            ,store.store_name_platform
            ,store.brand_poi_id
            ,store.store_name_brand
            ,store.ka_name
            ,store.city_platform
            ,store.bu
            ,store.province_platform
            ,emp_bu.employee_id
            ,emp_bu.employee_name
            ,emp_bu.brand
            ,store.platform 
    FROM    dwp_prd.dim_shining_store_detail store
    JOIN    emp_bu_in_list emp_bu
    ON      store.bu = emp_bu.bu
    AND     store.brand = emp_bu.brand
    LEFT JOIN emp_has_condition_flag flag
    ON      emp_bu.employee_id = flag.employee_id
    AND     emp_bu.brand = flag.brand
    WHERE   COALESCE(flag.has_city_in, 0) = 0  -- 该员工没有城市条件
)

-- 3.3 KA 层级过滤
,ka_filtered_stores AS (
    -- 分支1：有上层条件的员工，在 BU 结果基础上按 KA 过滤
    SELECT  bu_store.mt_poi_id
            ,bu_store.store_name_platform
            ,bu_store.brand_poi_id
            ,bu_store.store_name_brand
            ,bu_store.ka_name
            ,bu_store.city_platform
            ,bu_store.bu
            ,bu_store.province_platform
            ,bu_store.employee_id
            ,bu_store.employee_name
            ,bu_store.brand
            ,bu_store.platform 
    FROM    bu_filtered_stores bu_store
    LEFT JOIN emp_has_condition_flag flag
    ON      bu_store.employee_id = flag.employee_id
    AND     bu_store.brand = flag.brand
    LEFT JOIN emp_ka_in_list ka_match
    ON      bu_store.employee_id = ka_match.employee_id
    AND     bu_store.brand = ka_match.brand
    AND     bu_store.ka_name = ka_match.ka_name
    WHERE   
            -- 情况1：员工没有 KA 条件，保留所有 BU 结果
            (COALESCE(flag.has_ka_in, 0) = 0)
            -- 情况2：员工有 KA 条件，且当前门店匹配
    OR      (flag.has_ka_in = 1 AND ka_match.employee_id IS NOT NULL)
    
    UNION ALL
    
    -- 分支2：无上层条件的员工，直接按 KA 条件匹配门店
    SELECT  /*+MAPJOIN(emp_ka,flag)*/
            DISTINCT 
            store.mt_poi_id
            ,store.store_name_platform
            ,store.brand_poi_id
            ,store.store_name_brand
            ,store.ka_name
            ,store.city_platform
            ,store.bu
            ,store.province_platform
            ,emp_ka.employee_id
            ,emp_ka.employee_name
            ,emp_ka.brand
            ,store.platform 
    FROM    dwp_prd.dim_shining_store_detail store
    JOIN    emp_ka_in_list emp_ka
    ON      store.ka_name = emp_ka.ka_name
    AND     store.brand = emp_ka.brand
    LEFT JOIN emp_has_condition_flag flag
    ON      emp_ka.employee_id = flag.employee_id
    AND     emp_ka.brand = flag.brand
    WHERE   COALESCE(flag.has_city_in, 0) = 0  -- 无城市条件
    AND     COALESCE(flag.has_bu_in, 0) = 0    -- 无 BU 条件
)

-- 3.4 门店（POI）层级过滤
-- 与 3.2、3.3 逻辑相同：
-- 分支1：有上层条件的员工 -> 在上层结果基础上进一步过滤
-- 分支2：无上层条件的员工 -> 直接按门店条件匹配
,poi_filtered_stores AS (
    -- 分支1：有上层条件的员工，在 KA 结果基础上按门店过滤
    SELECT  ka_store.mt_poi_id
            ,ka_store.store_name_platform
            ,ka_store.brand_poi_id
            ,ka_store.store_name_brand
            ,ka_store.ka_name
            ,ka_store.city_platform
            ,ka_store.bu
            ,ka_store.province_platform
            ,ka_store.employee_id
            ,ka_store.employee_name
            ,ka_store.brand
            ,ka_store.platform 
    FROM    ka_filtered_stores ka_store
    LEFT JOIN emp_has_condition_flag flag
    ON      ka_store.employee_id = flag.employee_id
    AND     ka_store.brand = flag.brand
    LEFT JOIN emp_poi_in_list poi_match
    ON      ka_store.employee_id = poi_match.employee_id
    AND     ka_store.brand = poi_match.brand
    AND     ka_store.mt_poi_id = poi_match.mt_poi_id
    WHERE   
            -- 情况1：员工没有门店条件，保留所有 KA 结果
            (COALESCE(flag.has_poi_in, 0) = 0)
            -- 情况2：员工有门店条件，且当前门店匹配
    OR      (flag.has_poi_in = 1 AND poi_match.employee_id IS NOT NULL)
    
    UNION ALL
    
    -- 分支2：无上层条件的员工，直接按门店条件匹配
    SELECT  /*+MAPJOIN(emp_poi,flag)*/
            DISTINCT 
            store.mt_poi_id
            ,store.store_name_platform
            ,store.brand_poi_id
            ,store.store_name_brand
            ,store.ka_name
            ,store.city_platform
            ,store.bu
            ,store.province_platform
            ,emp_poi.employee_id
            ,emp_poi.employee_name
            ,emp_poi.brand
            ,store.platform 
    FROM    dwp_prd.dim_shining_store_detail store
    JOIN    emp_poi_in_list emp_poi
    ON      store.mt_poi_id = emp_poi.mt_poi_id
    AND     store.brand = emp_poi.brand
    LEFT JOIN emp_has_condition_flag flag
    ON      emp_poi.employee_id = flag.employee_id
    AND     emp_poi.brand = flag.brand
    WHERE   COALESCE(flag.has_city_in, 0) = 0  -- 无城市条件
    AND     COALESCE(flag.has_bu_in, 0) = 0    -- 无 BU 条件
    AND     COALESCE(flag.has_ka_in, 0) = 0    -- 无 KA 条件
)

-- 3.5 排除 NOT IN 条件的门店
-- 最后一步：从匹配结果中剔除「不允许看的门店」
-- 实现方式：LEFT JOIN 排除表 + WHERE IS NULL
-- 示例：
--   如果员工 E003 有 NOT IN 条件：ka_name in ('测试KA')
--   则所有属于「测试KA」的门店都会被剔除
,final_filtered_stores AS (
    SELECT  poi_store.mt_poi_id
            ,poi_store.store_name_platform
            ,poi_store.brand_poi_id
            ,poi_store.store_name_brand
            ,poi_store.ka_name
            ,poi_store.city_platform
            ,poi_store.bu
            ,poi_store.province_platform
            ,poi_store.employee_id
            ,poi_store.employee_name
            ,poi_store.brand
            ,poi_store.platform 
    FROM    poi_filtered_stores poi_store
    -- 排除城市 NOT IN
    LEFT JOIN emp_city_notin_list city_excl
    ON      poi_store.employee_id = city_excl.employee_id
    AND     poi_store.brand = city_excl.brand
    AND     poi_store.city_platform = city_excl.city_platform
    -- 排除 BU NOT IN
    LEFT JOIN emp_bu_notin_list bu_excl
    ON      poi_store.employee_id = bu_excl.employee_id
    AND     poi_store.brand = bu_excl.brand
    AND     poi_store.bu = bu_excl.bu
    -- 排除 KA NOT IN
    LEFT JOIN emp_ka_notin_list ka_excl
    ON      poi_store.employee_id = ka_excl.employee_id
    AND     poi_store.brand = ka_excl.brand
    AND     poi_store.ka_name = ka_excl.ka_name
    -- 排除门店 NOT IN
    LEFT JOIN emp_poi_notin_list poi_excl
    ON      poi_store.employee_id = poi_excl.employee_id
    AND     poi_store.brand = poi_excl.brand
    AND     poi_store.mt_poi_id = poi_excl.mt_poi_id
    
    -- WHERE 条件：所有排除表都没有匹配上（IS NULL），说明该门店不在排除列表中
    WHERE   city_excl.employee_id IS NULL   -- ✓ 不在城市排除列表中
    AND     bu_excl.employee_id IS NULL     -- ✓ 不在 BU 排除列表中
    AND     ka_excl.employee_id IS NULL     -- ✓ 不在 KA 排除列表中
    AND     poi_excl.employee_id IS NULL    -- ✓ 不在门店排除列表中
)

-- ============================================================
-- 最终输出：员工门店权限关系表
-- ============================================================
--
-- 最终结果：将匹配结果与员工层级信息关联，写入目标表
--
-- 输出示例：
-- +-------------+---------------+-----------------+-------+--------+------+----------+------------+
-- | employee_id | employee_name | subordinate_ids | level | province| city | store_id | store_name |
-- +-------------+---------------+-----------------+-------+--------+------+----------+------------+
-- | E003        | 张三          | E006,E007       | 3     | 北京   | 北京 | POI001   | 某某门店    |
-- | E003        | 张三          | E006,E007       | 3     | 北京   | 北京 | POI002   | 某某门店2   |
-- | E004        | 李四          |                 | 4     | 广东   | 广州 | POI003   | 某某门店3   |
-- +-------------+---------------+-----------------+-------+--------+------+----------+------------+

INSERT OVERWRITE TABLE dim_shining_employee_store_relation_full_d

SELECT  DISTINCT 
        result.employee_id                      -- 员工ID
        ,result.employee_name                   -- 员工姓名
        ,level_info.subordinate_ids             -- 直接下级ID列表（逗号分隔）
        ,level_info.level                       -- 组织层级深度
        ,result.province_platform AS province   -- 门店省份
        ,result.city_platform AS city           -- 门店城市
        ,result.mt_poi_id AS store_id           -- 门店ID（平台侧）
        ,result.store_name_platform AS store_name -- 门店名称
        ,result.platform                        -- 平台
        ,result.brand                           -- 品牌
        ,result.brand_poi_id AS store_id_brand  -- 门店ID（品牌侧）
        ,result.store_name_brand                -- 门店名称（品牌侧）
FROM    final_filtered_stores result
LEFT JOIN emp_final_level level_info
ON      result.employee_id = level_info.employee_id
;
 