--odps sql 
--********************************************************************--
--author: 
--create time: 2025-10-29 16:26:17
--pm:
--prd: 
--comment: 
--********************************************************************--
-- 设置递归最大迭代次数
SET odps.sql.rcte.max.iterate.num = 100;

-- 第一步：建立直接上下级关系表
WITH RECURSIVE direct_relationships AS (
    SELECT  a.employee_id AS subordinate_id
            ,a.employee_name AS subordinate_name
            ,a.platform
            ,a.brand
            ,TRIM(superior_id) AS superior_id
    FROM    dwp_prd.dim_sfa_employee_info a
    LATERAL VIEW EXPLODE(SPLIT(a.superior_ids, '#')) b AS superior_id
    -- WHERE   a.superior_ids IS NOT NULL 
    -- AND     TRIM(a.superior_ids) != ''
    -- AND     TRIM(superior_id) != ''
)

,subordinate as(
-- 反向聚合：找到每个上级的直接下级
SELECT      a.employee_id 
            ,a.employee_name 
            ,a.platform
            ,a.brand
            ,a.superior_ids
            ,b.subordinate_ids
    FROM    dwp_prd.dim_sfa_employee_info a

    left join (
        SELECT
            superior_id AS employee_id,
            CONCAT_WS(',', COLLECT_SET(subordinate_id)) AS subordinate_ids
        FROM direct_relationships
        GROUP BY superior_id
    ) b
    on a.employee_id = b.employee_id

)
-- 第四步：递归计算员工层级（从顶级开始，逐层向下计算）
,employee_levels AS (
    -- 第1级：顶级员工（没有上级的员工）
    SELECT  employee_id
            ,employee_name
            ,platform
            ,brand
            ,superior_ids
            ,1 AS level
    FROM    dwp_prd.dim_sfa_employee_info
    WHERE   superior_ids IS NULL OR TRIM(superior_ids) = ''
    
    UNION ALL
    
    -- 递归：基于直接上级关系计算下级层级
    SELECT  g.employee_id
            ,g.employee_name
            ,g.platform
            ,g.brand
            ,g.superior_ids
            ,f.level + 1 AS level
    FROM    employee_levels f
    JOIN    direct_relationships h
    ON      f.employee_id = h.superior_id
    -- AND     f.platform = h.platform
    -- AND     f.brand = h.brand
    JOIN    dwp_prd.dim_sfa_employee_info g
    ON      h.subordinate_id = g.employee_id
)

, final_level as (
-- 第五步：最终结果 - 员工层级和下级信息
SELECT employee_id,employee_name,platform,brand,max(level) as level,subordinate_ids
FROM ( 
SELECT   j.employee_id
        ,j.employee_name
        ,j.platform
        ,j.brand
        ,i.level
        ,COALESCE(j.subordinate_ids, '') AS subordinate_ids
FROM   subordinate j 
LEFT JOIN employee_levels i
ON      i.employee_id = j.employee_id
)
GROUP BY employee_id,employee_name,platform,brand,subordinate_ids
)

-- 主查询：人店映射关系
-- 第一步：拆分条件字符串
, condition_split AS 
(
    SELECT  a.employee_id
            ,b.employee_name
            ,b.platform
            ,b.brand 
            ,SPLIT(REGEXP_REPLACE(TRIM(a.work_where_sql),'\\s+and\\s+',' and '),' and ') AS in_conditions
            ,SPLIT(REGEXP_REPLACE(TRIM(a.work_not_where_sql),'\\s+and\\s+',' and '),' and ') AS notin_conditions
    FROM    dwp_prd.dim_sfa_employee_work_dimension_relation a
    LEFT JOIN dwp_prd.dim_sfa_employee_info b
    ON      a.employee_id = b.employee_id
)
-- 第二步：展开条件数组，标记IN/NOT IN类型
,condition_exploded AS 
(
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,TRIM(cond) AS condition_item
            ,'IN' AS condition_type
    FROM    condition_split
    LATERAL VIEW EXPLODE(in_conditions) c AS cond
    WHERE   TRIM(cond) != ''
    UNION ALL
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,TRIM(cond) AS condition_item
            ,'NOT IN' AS condition_type
    FROM    condition_split
    LATERAL VIEW EXPLODE(notin_conditions) d AS cond
    WHERE   TRIM(cond) != ''
)
-- 第三步：解析字段名和值，提取IN条件的字段和值列表
,field_conditions AS 
(
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,condition_type
            ,REGEXP_EXTRACT(condition_item,'^(\\w+)\\s+(?:not\\s+)?in\\s*\\(',1) AS field_name
            ,REGEXP_EXTRACT(condition_item,'(?:not\\s+)?in\\s*\\(([^)]*)\\)',1) AS field_values
    FROM    condition_exploded
    WHERE   condition_item RLIKE '^(province_platform|city_platform|bu|ka_name|mt_poi_id)\\s+(not\\s+)?in\\s*\\('
)
-- 第四步：展开字段值，将值列表拆分为单个值
,field_values_exploded AS 
(
    SELECT  employee_id
            ,employee_name
            ,brand
            ,platform 
            ,condition_type
            ,field_name
            ,REGEXP_REPLACE(TRIM(value_item),'^[\'"]|[\'"]$','') AS field_value
    FROM    field_conditions
    LATERAL VIEW EXPLODE(SPLIT(REGEXP_REPLACE(field_values,'[\'"]',''),',')) e AS value_item
    WHERE   field_values IS NOT NULL 
    AND     field_values != ''
    AND     TRIM(value_item) != ''
)
-- 第五步：城市层级过滤，获取符合城市条件的门店
,city_filtered AS 
(
    SELECT  DISTINCT f.mt_poi_id
            ,f.store_name_platform
            ,f.brand_poi_id
            ,f.store_name_brand
            ,f.ka_name
            ,f.city_platform
            ,f.bu
            ,f.province_platform
            ,g.employee_id
            ,g.employee_name
            ,g.brand
            ,f.platform 
    FROM    dwp_prd.dim_shining_store_detail f
    JOIN    field_values_exploded g
    ON      g.field_name = 'city_platform'
    AND     g.condition_type = 'IN'
    AND     f.city_platform = g.field_value
    AND     f.brand = g.brand
    -- AND     f.platform = g.platform
)
-- 辅助表：记录员工有哪些字段条件，用于层级判断
,employees_with_conditions AS 
(
    SELECT  DISTINCT employee_id
            ,field_name
    FROM    field_values_exploded
    WHERE   condition_type = 'IN'
)
-- 第六步：BU层级过滤，处理有城市条件时的BU筛选 + 无城市条件时的直接BU筛选
,bu_filtered AS 
(
    -- 有城市条件的员工：在城市结果基础上进一步BU过滤（有BU条件则匹配，无BU条件则全部保留）
    SELECT  h.mt_poi_id
            ,h.store_name_platform
            ,h.brand_poi_id
            ,h.store_name_brand
            ,h.ka_name
            ,h.city_platform
            ,h.bu
            ,h.province_platform
            ,h.employee_id
            ,h.employee_name
            ,h.brand
            ,h.platform 
    FROM    city_filtered h
    WHERE   
EXISTS(
                SELECT  1
                FROM    field_values_exploded i
                WHERE   i.field_name = 'bu'
                AND     i.condition_type = 'IN'
                AND     i.employee_id = h.employee_id
                AND     h.bu = i.field_value
                AND     h.brand = i.brand
                -- AND     h.platform = i.platform
            ) 
    OR      NOT 
EXISTS(
                SELECT  1
                FROM    field_values_exploded j
                WHERE   j.field_name = 'bu'
                AND     j.condition_type = 'IN'
                AND     j.employee_id = h.employee_id
                AND     h.brand = j.brand
                -- AND     h.platform = j.platform
            ) 
    UNION ALL
    -- 无城市条件的员工：直接根据BU条件匹配门店
    SELECT  DISTINCT k.mt_poi_id
            ,k.store_name_platform
            ,k.brand_poi_id
            ,k.store_name_brand
            ,k.ka_name
            ,k.city_platform
            ,k.bu
            ,k.province_platform
            ,l.employee_id
            ,l.employee_name
            ,l.brand
            ,k.platform 
    FROM    dwp_prd.dim_shining_store_detail k
    JOIN    field_values_exploded l
    ON      l.field_name = 'bu'
    AND     l.condition_type = 'IN'
    AND     k.bu = l.field_value
    AND     k.brand = l.brand
    -- AND     k.platform = l.platform
    AND     l.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'city_platform'
            ) 
)
-- 第七步：KA层级过滤，处理有上层条件时的KA筛选 + 无上层条件时的直接KA筛选
,ka_filtered AS 
(
    -- 有上层条件的员工：在BU结果基础上进一步KA过滤（有KA条件则匹配，无KA条件则全部保留）
    SELECT  m.mt_poi_id
            ,m.store_name_platform
            ,m.brand_poi_id
            ,m.store_name_brand
            ,m.ka_name
            ,m.city_platform
            ,m.bu
            ,m.province_platform
            ,m.employee_id
            ,m.employee_name
            ,m.brand
            ,m.platform 
    FROM    bu_filtered m
    WHERE   EXISTS(
                SELECT  1
                FROM    field_values_exploded n
                WHERE   n.field_name = 'ka_name'
                AND     n.condition_type = 'IN'
                AND     n.employee_id = m.employee_id
                AND     m.ka_name = n.field_value
                AND     m.brand = n.brand
                -- AND     m.platform = n.platform
            ) 
    OR      NOT EXISTS(
                SELECT  1
                FROM    field_values_exploded o
                WHERE   o.field_name = 'ka_name'
                AND     o.condition_type = 'IN'
                AND     o.employee_id = m.employee_id
                AND     m.brand = o.brand
                -- AND     m.platform = o.platform
            ) 
    UNION ALL
    -- 无上层条件的员工：直接根据KA条件匹配门店
    SELECT  DISTINCT p.mt_poi_id
            ,p.store_name_platform
            ,p.brand_poi_id
            ,p.store_name_brand
            ,p.ka_name
            ,p.city_platform
            ,p.bu
            ,p.province_platform
            ,q.employee_id
            ,q.employee_name
            ,q.brand
            ,p.platform 
    FROM    dwp_prd.dim_shining_store_detail p
    JOIN    field_values_exploded q
    ON      q.field_name = 'ka_name'
    AND     q.condition_type = 'IN'
    AND     p.ka_name = q.field_value
    AND     p.brand = q.brand
    -- AND     p.platform = q.platform
    AND     q.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'city_platform'
            ) 
    AND     q.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'bu'
            ) 
)
-- 第八步：门店层级过滤，处理有上层条件时的门店筛选 + 无上层条件时的直接门店筛选
,poi_filtered AS 
(
    -- 有上层条件的员工：在KA结果基础上进一步门店过滤（有门店条件则匹配，无门店条件则全部保留）
    SELECT  m.mt_poi_id
            ,m.store_name_platform
            ,m.brand_poi_id
            ,m.store_name_brand
            ,m.ka_name
            ,m.city_platform
            ,m.bu
            ,m.province_platform
            ,m.employee_id
            ,m.employee_name
            ,m.brand
            ,m.platform 
    FROM    ka_filtered m
    WHERE   
EXISTS(
                SELECT  1
                FROM    field_values_exploded n
                WHERE   n.field_name = 'mt_poi_id'
                AND     n.condition_type = 'IN'
                AND     n.employee_id = m.employee_id
                AND     m.mt_poi_id = n.field_value
                AND     m.brand = n.brand
                -- AND     m.platform = n.platform
            ) 
    OR      NOT 
EXISTS(
                SELECT  1
                FROM    field_values_exploded o
                WHERE   o.field_name = 'mt_poi_id'
                AND     o.condition_type = 'IN'
                AND     o.employee_id = m.employee_id
                AND     m.brand = o.brand
                -- AND     m.platform = o.platform
            ) 
    UNION ALL
    -- 无上层条件的员工：直接根据门店条件匹配门店
    SELECT  DISTINCT p.mt_poi_id
            ,p.store_name_platform
            ,p.brand_poi_id
            ,p.store_name_brand
            ,p.ka_name
            ,p.city_platform
            ,p.bu
            ,p.province_platform
            ,q.employee_id
            ,q.employee_name
            ,q.brand
            ,p.platform 
    FROM    dwp_prd.dim_shining_store_detail p
    JOIN    field_values_exploded q
    ON      q.field_name = 'mt_poi_id'
    AND     q.condition_type = 'IN'
    AND     p.mt_poi_id = q.field_value
    AND     p.brand = q.brand
    -- AND     p.platform = q.platform
    AND     q.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'city_platform'
            ) 
    AND     q.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'bu'
            ) 
    AND     q.employee_id NOT IN (
                SELECT  employee_id
                FROM    employees_with_conditions
                WHERE   field_name = 'ka_name'
            ) 
)
-- 第九步：排除过滤，剔除NOT IN条件中的门店
,in_result AS 
(
    SELECT  r.mt_poi_id
            ,r.store_name_platform
            ,r.brand_poi_id
            ,r.store_name_brand
            ,r.ka_name
            ,r.city_platform
            ,r.bu
            ,r.province_platform
            ,r.employee_id
            ,r.employee_name
            ,r.brand
            ,r.platform 
    FROM    poi_filtered r
    WHERE   NOT 
EXISTS(
                SELECT  1
                FROM    field_values_exploded s
                WHERE   s.field_name = 'city_platform'
                AND     s.condition_type = 'NOT IN'
                AND     s.employee_id = r.employee_id
                AND     r.city_platform = s.field_value
                AND     r.brand = s.brand
                -- AND     r.platform = s.platform
            ) 
    AND     NOT 
EXISTS(
                SELECT  1
                FROM    field_values_exploded t
                WHERE   t.field_name = 'bu'
                AND     t.condition_type = 'NOT IN'
                AND     t.employee_id = r.employee_id
                AND     r.bu = t.field_value
                AND     r.brand = t.brand
                -- AND     r.platform = t.platform
            ) 
    AND     NOT 
EXISTS(
                SELECT  1
                FROM    field_values_exploded u
                WHERE   u.field_name = 'ka_name'
                AND     u.condition_type = 'NOT IN'
                AND     u.employee_id = r.employee_id
                AND     r.ka_name = u.field_value
                AND     r.brand = u.brand
                -- AND     r.platform = u.platform
            ) 
    AND     NOT  
EXISTS(
                SELECT  1
                FROM    field_values_exploded v
                WHERE   v.field_name = 'mt_poi_id'
                AND     v.condition_type = 'NOT IN'
                AND     v.employee_id = r.employee_id
                AND     r.mt_poi_id = v.field_value
                AND     r.brand = v.brand
                -- AND     r.platform = v.platform
            ) 
)

INSERT OVERWRITE TABLE dim_shining_employee_store_relation_full_d

-- 第十步：最终结果输出，去重后返回员工门店权限关系
SELECT  DISTINCT 
        a.employee_id
        ,a.employee_name as employee_name
        ,b.subordinate_ids as subordinate_ids
        ,b.level as level
        ,a.province_platform as province
        ,a.city_platform as city
        ,a.mt_poi_id as store_id
        ,a.store_name_platform as store_name
        ,a.platform
        ,a.brand
        ,a.brand_poi_id as store_id_brand
        ,a.store_name_brand 
FROM    in_result a
left join final_level b
ON a.employee_id = b.employee_id
;

