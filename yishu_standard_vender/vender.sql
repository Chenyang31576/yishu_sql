-- ===================================================================
-- 数据表：美团商品供应商标准化与重点渠道识别
-- ===================================================================
-- Author: 王若琦
-- Create Date: 2024-03-19
-- Update Date: 2025-12-23
-- 
-- 业务目标：
--   1. 将各品牌在不同渠道的销售数据标准化
--   2. 识别各品类/全品类的"重点渠道"（累计GMV占比前80%）
--   3. 输出标准化的供应商维表
--
-- 关键字段说明：
--   standard_vender_name: 通过关键词匹配清洗后的渠道名
--   standard_business_format: 渠道的业态分类（新零售、超市、便利店等）
--   is_key_channel_all_category: 全品类全品牌重点渠道标志（1=是,0=否）
--   is_key_channel_xxx: 特定品类的重点渠道标志
--
-- 业务逻辑流程：
--   Step 1: 按 standard_vender_name + brand 聚合GMV
--   Step 2: 按品类对品牌分组
--   Step 3: 计算品类内和全品类的累计GMV占比
--   Step 4: 标记重点渠道（占比≤80%为重点）
--   Step 5: 与维表JOIN进行业态映射
-- ===================================================================

-- =================================================================
-- CTE 1: 原始数据清洗与GMV聚合
-- =================================================================
-- 功能：从销售明细表提取品牌、渠道、GMV数据，对渠道名进行清洗
-- 清洗规则：
--   1. 移除"·"及其后的内容（处理"1919·酒类直供"等情况）
--   2. 移除括号及其内容
--   3. 按标准渠道名称和品牌进行GMV求和
with gmv_by_brand_channel as (
    SELECT 
        brand, 
        SUM(value_of_sales) AS gmv,
        CASE
            -- =========== 新零售 ===========
            WHEN channel_name_trim LIKE '%盒马%' THEN '盒马'
            WHEN channel_name_trim LIKE '%美团买菜%' THEN '小象超市'
            WHEN channel_name_trim LIKE '%小象超市%' THEN '小象超市'
            WHEN channel_name_trim LIKE '%小象购%' THEN '小象购'
            WHEN channel_name_trim LIKE '%叮咚买菜%' THEN '叮咚买菜'
            WHEN channel_name_trim LIKE '%永辉超级物种%' THEN '永辉超级物种'

            -- =========== 大型超市连锁 (H&Super) ===========
            WHEN channel_name_trim LIKE '%大统华%' THEN '大统华'
            WHEN channel_name_trim LIKE '%天虹%' THEN '天虹超市'
            WHEN channel_name_trim LIKE '%家得福%' THEN '家得福超市'
            WHEN channel_name_trim LIKE '%北购%' THEN '北购超市'
            WHEN channel_name_trim LIKE '%嘉荣%' THEN '嘉荣超市'
            WHEN channel_name_trim LIKE '%桂双百%' THEN '桂双百超市'
            WHEN channel_name_trim LIKE '%亿沣%' THEN '亿沣超市'
            WHEN channel_name_trim LIKE '%新世纪%' THEN '新世纪超市'
            WHEN channel_name_trim LIKE '%华欣%' THEN '华欣连锁超市'
            WHEN channel_name_trim LIKE '%恩施享买乐%' THEN '恩施享买乐'
            WHEN channel_name_trim LIKE '%家家乐%' THEN '家家乐超市'
            WHEN channel_name_trim LIKE '%世纪百联%' THEN '世纪百联'
            WHEN channel_name_trim LIKE '%永辉%' THEN '永辉超市'
            WHEN channel_name_trim LIKE '%苏果%' THEN '华润苏果'
            WHEN channel_name_trim LIKE '%华润苏果%' THEN '华润苏果'
            WHEN channel_name_trim LIKE '%easy家乐福%' THEN 'easy家乐福'
            WHEN channel_name_trim LIKE '%联华%' THEN '联华超市'
            WHEN channel_name_trim LIKE '%北京华联%' THEN '北京华联超市'
            WHEN channel_name_trim LIKE '%G-Super%' THEN 'G-Super'
            WHEN channel_name_trim LIKE '%Ole%' THEN 'Ole精品超市'
            WHEN channel_name_trim LIKE '%blt%' THEN 'blt生鲜超市'
            WHEN channel_name_trim LIKE '%ALDI%' THEN 'ALDI奥乐齐'
            WHEN channel_name_trim LIKE '%奥乐齐%' THEN 'ALDI奥乐齐'
            WHEN channel_name_trim LIKE '%胖东来%' THEN '胖东来生活广场'
            WHEN channel_name_trim LIKE '%信誉楼%' THEN '信誉楼百货超市'
            WHEN channel_name_trim LIKE '%北国%' THEN '北国超市'
            WHEN channel_name_trim LIKE '%兴龙广缘%' THEN '兴龙广缘超市'
            WHEN channel_name_trim LIKE '%家家悦%' THEN '家家悦超市'
            WHEN channel_name_trim LIKE '%武商%' THEN '武商超市'
            WHEN channel_name_trim LIKE '%利群%' THEN '利群超市'
            WHEN channel_name_trim LIKE '%湖北雅斯%' THEN '湖北雅斯'
            WHEN channel_name_trim LIKE '%河南世纪联华%' THEN '河南世纪联华'
            WHEN channel_name_trim LIKE '%三江购物%' THEN '三江购物'
            WHEN channel_name_trim LIKE '%三江%' THEN '三江购物'
            WHEN channel_name_trim LIKE '%京客隆%' THEN '京客隆超市'
            WHEN channel_name_trim LIKE '%振华%' THEN '振华超市'
            WHEN channel_name_trim LIKE '%银座%' THEN '银座超市'
            WHEN channel_name_trim LIKE '%比优特%' THEN '比优特超市'
            WHEN channel_name_trim LIKE '%沃尔玛%' THEN '沃尔玛'
            WHEN channel_name_trim LIKE '%家乐福%' THEN '家乐福'
            WHEN channel_name_trim LIKE '%大润发%' THEN '大润发'
            WHEN channel_name_trim LIKE '%麦德龙%' THEN '麦德龙'
            WHEN channel_name_trim LIKE '%卜蜂莲花%' THEN '卜蜂莲花'
            WHEN channel_name_trim LIKE '%卜蜂%' THEN '卜蜂莲花'
            WHEN channel_name_trim LIKE '%山姆%' THEN '山姆会员店'
            WHEN channel_name_trim LIKE '%欧尚%' THEN '欧尚'
            WHEN channel_name_trim LIKE '%华润万家%' THEN '华润万家'
            WHEN channel_name_trim LIKE '%万家CITY%' THEN '华润万家'
            WHEN channel_name_trim LIKE '%开市客%' THEN 'COSTCO开市客'
            WHEN channel_name_trim LIKE '%华联综超%' THEN '北京华联综超'
            WHEN channel_name_trim LIKE '%超市发%' THEN '超市发连锁'
            WHEN channel_name_trim LIKE '%首航%' THEN '首航超市'
            WHEN channel_name_trim LIKE '%新华都%' THEN '新华都超市'
            WHEN channel_name_trim LIKE '%银泰%' THEN '银泰百货超市'
            WHEN channel_name_trim LIKE '%绿标店%' THEN '永辉超市'
            WHEN channel_name_trim LIKE '%7FRESH%' THEN '7FRESH七鲜'
            WHEN channel_name_trim LIKE '%7%FRESH%' THEN '7FRESH七鲜'
            WHEN channel_name_trim LIKE '%（南京）世纪华联%' THEN '（南京）世纪华联'
            WHEN channel_name_trim LIKE '%鲁A世纪华联%' THEN '鲁A世纪华联'
            WHEN channel_name_trim LIKE '%上海世纪华联超市%' THEN '上海世纪华联超市'
            WHEN channel_name_trim LIKE '%世纪华联-厦门%' THEN '世纪华联-厦门'
            WHEN channel_name_trim LIKE '%世纪华联超市%' THEN '世纪华联超市'
            WHEN channel_name_trim LIKE '%苏州精品世纪华联%' THEN '苏州精品世纪华联'
            WHEN channel_name_trim LIKE '%滨湖世纪华联%' THEN '滨湖世纪华联'
            WHEN channel_name_trim LIKE '%济南世纪华联%' THEN '济南世纪华联'
            WHEN channel_name_trim LIKE '%沪世纪华联%' THEN '沪世纪华联'
            WHEN channel_name_trim LIKE '%无锡世纪华联%' THEN '无锡世纪华联'
            WHEN channel_name_trim LIKE '%新吴江世纪华联%' THEN '新吴江世纪华联'
            WHEN channel_name_trim LIKE '%徐溪世纪华联%' THEN '徐溪世纪华联'
            WHEN channel_name_trim LIKE '%张涛世纪华联%' THEN '张涛世纪华联'
            WHEN channel_name_trim LIKE '%张家港世纪华联%' THEN '张家港世纪华联'
            WHEN channel_name_trim LIKE '%平湖世纪华联%' THEN '平湖世纪华联'
            WHEN channel_name_trim LIKE '%川沙中心世纪华联%' THEN '川沙中心世纪华联'
            WHEN channel_name_trim LIKE '%仁慧世纪华联%' THEN '仁慧世纪华联'
            WHEN channel_name_trim LIKE '%嘉禾世纪华联%' THEN '嘉禾世纪华联'
            WHEN channel_name_trim LIKE '%家豪世纪华联%' THEN '家豪世纪华联'
            WHEN channel_name_trim LIKE '%唐镇世纪华联%' THEN '唐镇世纪华联'
            WHEN channel_name_trim LIKE '%中京世纪华联%' THEN '中京世纪华联'
            WHEN channel_name_trim LIKE '%合肥世纪华联超市%' THEN '合肥世纪华联超市'
            WHEN channel_name_trim LIKE '%卫民世纪华联%' THEN '卫民世纪华联'
            WHEN channel_name_trim LIKE '%世纪华联%' THEN '世纪华联'
            WHEN channel_name_trim LIKE '%中百仓储%' THEN '中百'
            WHEN channel_name_trim LIKE '%中百超市%' THEN '中百'
            WHEN channel_name_trim LIKE '%伊藤洋华堂%' THEN '伊藤洋华堂'
            WHEN channel_name_trim LIKE '%citysuper%' THEN 'citysuper'
            WHEN channel_name_trim LIKE '%永旺%' THEN '永旺'
            WHEN channel_name_trim LIKE '%AEON%' THEN '永旺'
            WHEN channel_name_trim LIKE '%吉之岛%' THEN '永旺'
            WHEN channel_name_trim LIKE '%丽达%' THEN '丽达超市'
            WHEN channel_name_trim LIKE '%好又多%' THEN '好又多'
            WHEN channel_name_trim LIKE '%T11生鲜超市%' THEN 'T11'
            WHEN channel_name_trim LIKE '%T11%' THEN 'T11'
            WHEN channel_name_trim LIKE '%吉买盛%' THEN '吉买盛'
            WHEN channel_name_trim LIKE '%物美%' THEN '物美超市'
            WHEN channel_name_trim LIKE '%中商超市%' THEN '中商超市'
            WHEN channel_name_trim LIKE '%新天地超市%' THEN '新天地超市'
            WHEN channel_name_trim LIKE '%新天地%' THEN '新天地超市'
            WHEN channel_name_trim LIKE '%昌大昌%' THEN '昌大昌'
            WHEN channel_name_trim LIKE '%步步高%' THEN '步步高超市'
            WHEN channel_name_trim LIKE '%重百超市%' THEN '重百超市'
            WHEN channel_name_trim LIKE '%BHG生活超市%' THEN 'BHG生活超市'

            -- =========== 社区团购（闪电仓） ===========
            WHEN channel_name_trim LIKE '%惠多多%' THEN '惠多多超市'
            WHEN channel_name_trim LIKE '%共橙%' THEN '惠宜选'
            WHEN channel_name_trim LIKE '%惠宜选%' THEN '惠宜选'
            WHEN channel_name_trim LIKE '%拾惠客%' THEN '惠宜选'
            WHEN channel_name_trim LIKE '%快客达%' THEN '快客达'
            WHEN channel_name_trim LIKE '%嘟便利%' THEN '快客达'
            WHEN channel_name_trim LIKE '%AA百货%' THEN 'AA百货'
            WHEN channel_name_trim LIKE '%公里购%' THEN 'AA百货'
            WHEN channel_name_trim LIKE '%亿客满%' THEN 'AA百货'
            WHEN channel_name_trim LIKE '%星马快送%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%骏兔快送%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%米熊仓鼠%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%快时多%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%好多购%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%百货佬%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%万辉超市%' THEN '万辉超市'
            WHEN channel_name_trim LIKE '%台象超市%' THEN '万辉超市'
            WHEN channel_name_trim LIKE '%拾客%' THEN '欢临'
            WHEN channel_name_trim LIKE '%欢临%' THEN '欢临'
            WHEN channel_name_trim LIKE '%优易达%' THEN '欢临'
            WHEN channel_name_trim LIKE '%小柴购%' THEN '小柴购'
            WHEN channel_name_trim LIKE '%全好佳%' THEN '小柴购'
            WHEN channel_name_trim LIKE '%优购哆%' THEN '优购哆'
            WHEN channel_name_trim LIKE '%环小超%' THEN '优购哆'
            WHEN channel_name_trim LIKE '%乐购达%' THEN '乐购达'
            WHEN channel_name_trim LIKE '%惠邻百佳%' THEN '乐购达'
            WHEN channel_name_trim LIKE '%佳佳超市%' THEN '佳佳超市'
            WHEN channel_name_trim LIKE '%送佳%' THEN '佳佳超市'
            WHEN channel_name_trim LIKE '%淘小丫%' THEN '淘小丫'
            WHEN channel_name_trim LIKE '%佳客到%' THEN '淘小丫'
            WHEN channel_name_trim LIKE '%鲸GO%' THEN '鲸GO'
            WHEN channel_name_trim LIKE '%句鲸百货%' THEN '鲸GO'
            WHEN channel_name_trim LIKE '%燃鲸购%' THEN '燃鲸购'
            WHEN channel_name_trim LIKE '%小都柿%' THEN '燃鲸购'

            -- =========== CVS ===========
            WHEN channel_name_trim LIKE '%711%'
                OR channel_name_trim LIKE '%7-11%'
                OR channel_name_trim LIKE '%7%Eleven%' 
                OR channel_name_trim LIKE '%7%ELEVEN%' 
                OR channel_name_trim LIKE '%7%ELEVEn%' 
                OR channel_name_trim LIKE '%7%eleven%' THEN '7-ELEVEN'
            WHEN channel_name_trim LIKE '%罗森%' THEN '罗森'
            WHEN channel_name_trim LIKE '%today%' THEN 'today'
            WHEN channel_name_trim LIKE '%喜士多%' THEN '喜士多'
            WHEN channel_name_trim LIKE '%快客%' THEN '快客'
            WHEN channel_name_trim LIKE '%昆仑好客%' THEN '昆仑好客'
            WHEN channel_name_trim LIKE '%每一天%' THEN '每一天便利店'
            WHEN channel_name_trim LIKE '%美宜佳%' THEN '美宜佳'
            WHEN channel_name_trim LIKE '%芙蓉兴盛%' THEN '芙蓉兴盛'
            WHEN channel_name_trim LIKE '%全家%' THEN '全家便利店'
            WHEN channel_name_trim LIKE '%十足便利店%' THEN '十足便利店'
            WHEN channel_name_trim LIKE '%可多%' THEN '可多便利'
            WHEN channel_name_trim LIKE '%见福%' THEN '见福便利店'
            WHEN channel_name_trim LIKE '%科迪%' THEN '科迪便利'
            WHEN channel_name_trim LIKE '%闪宅%' THEN '闪宅便利'
            WHEN channel_name_trim LIKE '%易捷%' THEN '易捷便利店'

            -- =========== Mini ===========
            WHEN channel_name_trim LIKE '%人人乐%' THEN '人人乐'
            WHEN channel_name_trim LIKE '%苏宁易购%' or channel_name_trim LIKE '%苏宁小店%' THEN '苏宁小店'
            WHEN channel_name_trim LIKE '%百世邻里%' THEN '百世邻里'
            WHEN channel_name_trim LIKE '%家园超市%' THEN '家园超市'
            WHEN channel_name_trim LIKE '%天猫小店%' THEN '天猫小店'
            WHEN channel_name_trim LIKE '%万佳连锁超市%' THEN '万佳连锁超市'
            WHEN channel_name_trim LIKE '%一号超市%' THEN '一号超市'

            -- =========== 专营店 ===========
            WHEN channel_name_trim LIKE '%鹿玖%' THEN '鹿玖'

            -- =========== 其他零售 ===========
            WHEN channel_name_trim LIKE '%宅小熊%' THEN '宅小熊超市'
            WHEN channel_name_trim LIKE '%新光明%' THEN '新光明'
            WHEN channel_name_trim LIKE '%沪闪%' THEN '沪闪便利'
            WHEN channel_name_trim LIKE '%7+24%' THEN '7+24福州'
            WHEN channel_name_trim LIKE '%佳乐家%' THEN '佳乐家'
            WHEN channel_name_trim LIKE '%万佳%' THEN '万佳连锁超市'
            WHEN channel_name_trim LIKE '%乐乐精品%' THEN '乐乐精品'
            WHEN channel_name_trim LIKE '%犀牛%' THEN '犀牛百货'
            WHEN channel_name_trim LIKE '%鲸选%' THEN '鲸选乐购'
            WHEN channel_name_trim LIKE '%优可云%' THEN '优可云端'
            WHEN channel_name_trim LIKE '%哆鲸选%' THEN '哆鲸选'
            WHEN channel_name_trim LIKE '%讯汇通%' THEN '讯汇通'
            WHEN channel_name_trim LIKE '%瑞文优选%' THEN '瑞文优选'
            WHEN channel_name_trim LIKE '禾味寿司（华润苏果店）' THEN '禾味寿司'
            
            -- [华润万家系]
            WHEN channel_name_trim LIKE '%万家MART%' THEN '万家MART'
            WHEN channel_name_trim LIKE '%万家LIFE%' OR channel_name_trim LIKE '%万家life%' THEN '万家LIFE'
            WHEN channel_name_trim LIKE '%Vanguard%' OR channel_name_trim LIKE '%萬家%' THEN '华润万家'

            -- 电商/平台类
            WHEN channel_name_trim LIKE '%天猫超市%' THEN '天猫小店'
            WHEN channel_name_trim LIKE '%京东之家%' THEN '京东之家'
            WHEN channel_name_trim LIKE '%京东专卖店%' THEN '京东专卖店'
            WHEN channel_name_trim LIKE '%京东到家%' THEN '京东到家'
            WHEN channel_name_trim LIKE '%京东%' THEN '京东便利店'
            WHEN channel_name_trim LIKE '%京喜%' THEN '京喜便利店'
            WHEN channel_name_trim LIKE '%百味林%' THEN '百味林'
            WHEN channel_name_trim LIKE '%淘宝便利%' THEN '淘宝便利店'

            -- 药店/个护类
            WHEN channel_name_trim LIKE '%屈臣氏%' THEN '屈臣氏'
            WHEN channel_name_trim LIKE '%农工商%' THEN '农工商超市'

            -- 其他复杂长尾案例
            WHEN channel_name_trim LIKE '%美医刻%' THEN '美医刻医疗'
            WHEN channel_name_trim LIKE '%N多%' AND channel_name_trim LIKE '%寿司%' THEN 'N多寿司'
            WHEN channel_name_trim LIKE '1+1%' AND (channel_name_trim LIKE '%超市%' OR channel_name_trim LIKE '%便利%' OR channel_name_trim LIKE '%仓储%') THEN '1+1超市'
            WHEN channel_name_trim LIKE '1+家%' THEN '1+家'
            -- [雅苑]
            WHEN channel_name_trim LIKE '雅苑%' OR channel_name_trim LIKE '%雅苑超市%' OR channel_name_trim LIKE '%雅苑便利%' THEN '雅苑超市'
            -- [美好超市]
            WHEN channel_name_trim LIKE '美好%' AND (channel_name_trim LIKE '%超市%' OR channel_name_trim LIKE '%便利%') THEN '美好超市'
            -- [平台/配送类]
            WHEN channel_name_trim LIKE '啥都有%' THEN '啥都有平台'
            WHEN channel_name_trim LIKE '京分达%' THEN '京分达'
            WHEN channel_name_trim LIKE '%快送侠%' THEN '快送侠'
            -- [华联系 - 需区分]
            WHEN channel_name_trim LIKE '%杭州华联%' THEN '杭州华联'
            -- WHEN channel_name_trim LIKE '%华联%' THEN '华联超市'

            -- =========== 高频连锁渠道 ===========
            -- 生鲜/食品专卖
            WHEN channel_name_trim LIKE '%锅圈食汇%' THEN '锅圈食汇'
            WHEN channel_name_trim LIKE '%百果园%' THEN '百果园'
            WHEN channel_name_trim LIKE '%周黑鸭%' THEN '周黑鸭'
            WHEN channel_name_trim LIKE '%绝味%' THEN '绝味鸭脖'
            WHEN channel_name_trim LIKE '%紫燕百味鸡%' THEN '紫燕百味鸡'
            WHEN channel_name_trim LIKE '%久久丫%' THEN '久久丫'
            WHEN channel_name_trim LIKE '%煌上煌%' THEN '煌上煌'
            WHEN channel_name_trim LIKE '%来伊份%' THEN '来伊份'
            WHEN channel_name_trim LIKE '%三只松鼠%' THEN '三只松鼠'
            WHEN channel_name_trim LIKE '%良品铺子%' THEN '良品铺子'
            
            -- 区域超市/便利店
            WHEN channel_name_trim LIKE '%正大优鲜%' THEN '正大优鲜'
            WHEN channel_name_trim LIKE '%中央红小月亮%' THEN '中央红小月亮'
            WHEN channel_name_trim LIKE '%安德利%' AND channel_name_trim LIKE '%超市%' THEN '安德利超市'
            WHEN channel_name_trim LIKE '%信佰佳%' THEN '信佰佳'
            WHEN channel_name_trim LIKE '%维客%' THEN '维客超市'
            WHEN channel_name_trim LIKE '%新百超市%' THEN '新百超市'
            WHEN channel_name_trim LIKE '%吉象便利%' THEN '吉象便利'
            WHEN channel_name_trim LIKE '%珊珊便利%' THEN '珊珊便利'
            WHEN channel_name_trim LIKE '%好的便利%' THEN '好的便利'
            WHEN channel_name_trim LIKE '%闪宅便利%' THEN '闪宅便利'
            WHEN channel_name_trim LIKE '%易捷%' OR channel_name_trim LIKE '%中石化%' THEN '易捷便利店'
            WHEN channel_name_trim LIKE '%昆仑好客%' OR channel_name_trim LIKE '%中石油%' THEN '昆仑好客'
            WHEN channel_name_trim LIKE '%昔多购%' THEN '昔多购'
            WHEN channel_name_trim LIKE '%惠立送%' THEN '惠立送'
            WHEN channel_name_trim LIKE '%到邻%' THEN '到邻'
            WHEN channel_name_trim LIKE '%左邻右舍%' THEN '左邻右舍'
            WHEN channel_name_trim LIKE '%时刻便利%' THEN '时刻便利'
            WHEN channel_name_trim LIKE '%百大合家福%' OR channel_name_trim LIKE '%合家福超市%' THEN '百大合家福'
            WHEN channel_name_trim LIKE '%橙子便利%' OR channel_name_trim LIKE '橙子%' THEN '橙子便利'
            WHEN channel_name_trim LIKE '%联盛%' AND channel_name_trim LIKE '%超市%' THEN '联盛超市'
            WHEN channel_name_trim LIKE '%雅堂小超%' THEN '雅堂小超'
            WHEN channel_name_trim LIKE '%省乐全%' THEN '省乐全'
            WHEN channel_name_trim LIKE '%阳光小玛特%' THEN '阳光小玛特'
            WHEN channel_name_trim LIKE '%家园%' AND (channel_name_trim LIKE '%便利%' OR channel_name_trim LIKE '%超市%') THEN '家园超市'
            WHEN channel_name_trim LIKE '%昌大昌%' THEN '昌大昌'
            WHEN channel_name_trim LIKE '%007便利%' THEN '007便利生活'
            WHEN channel_name_trim LIKE '%合力超市%' OR (channel_name_trim LIKE '%合力%' AND channel_name_trim LIKE '%超市%') THEN '合力超市'
            WHEN channel_name_trim LIKE '%芙蓉兴盛%' THEN '芙蓉兴盛'
            WHEN channel_name_trim LIKE '%红旗连锁%' THEN '红旗连锁'
            WHEN channel_name_trim LIKE '%舞东风%' THEN '舞东风'
            WHEN channel_name_trim LIKE '%十足%' THEN '十足便利店'
            WHEN channel_name_trim LIKE '%见福%' THEN '见福便利店'
            WHEN channel_name_trim LIKE '%邻几%' THEN '邻几'
            WHEN channel_name_trim LIKE '%Today%' THEN 'Today便利店'
            WHEN channel_name_trim LIKE '%友客%' THEN '友客便利'
            WHEN channel_name_trim LIKE '%可多%' THEN '可多便利'
            WHEN channel_name_trim LIKE '%百世邻里%' THEN '百世邻里'
            WHEN channel_name_trim LIKE '%乐豆家%' THEN '乐豆家'
            WHEN channel_name_trim LIKE '%每一天%' THEN '每一天便利店'
            WHEN channel_name_trim LIKE '%唐久%' THEN '唐久便利'
            WHEN channel_name_trim LIKE '%金虎%' THEN '金虎便利'
            WHEN channel_name_trim LIKE '%美特好%' THEN '美特好'
            WHEN channel_name_trim LIKE '%比宜德%' THEN '比宜德'
            WHEN channel_name_trim LIKE '%谊品生鲜%' THEN '谊品生鲜'
            WHEN channel_name_trim LIKE '%钱大妈%' THEN '钱大妈'
            WHEN channel_name_trim LIKE '%万德福%' THEN '万德福'
            WHEN channel_name_trim LIKE '%好邻居%' THEN '好邻居'
            -- WHEN channel_name_trim LIKE '%福满家%' THEN '福满家'
            -- WHEN channel_name_trim LIKE '%家家悦%' THEN '家家悦'
            -- WHEN channel_name_trim LIKE '%步步高%' THEN '步步高'
            -- WHEN channel_name_trim LIKE '%人人乐%' THEN '人人乐'
            -- WHEN channel_name_trim LIKE '%京客隆%' THEN '京客隆'
            WHEN channel_name_trim LIKE '%天虹%' THEN '天虹超市'
            WHEN channel_name_trim LIKE '%利群%' THEN '利群超市'
            WHEN channel_name_trim LIKE '%浙北超市%' OR (channel_name_trim LIKE '%浙北%' AND channel_name_trim LIKE '%购物%') THEN '浙北超市'

            -- =========== 餐饮/茶饮 ===========
            WHEN channel_name_trim LIKE '%正新%' AND channel_name_trim LIKE '%鸡排%' THEN '正新鸡排'
            WHEN channel_name_trim LIKE '%豪大大%' THEN '豪大大鸡排'
            WHEN channel_name_trim LIKE '%第一佳%' AND channel_name_trim LIKE '%鸡排%' THEN '第一佳大鸡排'
            WHEN channel_name_trim LIKE '%德克士%' THEN '德克士'
            WHEN channel_name_trim LIKE '%蜜雪冰城%' THEN '蜜雪冰城'
            WHEN channel_name_trim LIKE '%大通冰室%' THEN '大通冰室'
            WHEN channel_name_trim LIKE '%阿姨奶茶%' THEN '阿姨奶茶'
            WHEN channel_name_trim LIKE '%贡茶%' THEN '贡茶'
            WHEN channel_name_trim LIKE '%杨国福%' THEN '杨国福麻辣烫'
            WHEN channel_name_trim LIKE '%张亮%' AND channel_name_trim LIKE '%麻辣烫%' THEN '张亮麻辣烫'
            WHEN channel_name_trim LIKE '%杨铭宇%' THEN '杨铭宇黄焖鸡'
            WHEN channel_name_trim LIKE '%吉祥馄饨%' THEN '吉祥馄饨'
            WHEN channel_name_trim LIKE '%如意馄饨%' THEN '如意馄饨'
            WHEN channel_name_trim LIKE '%鸿毛饺子%' THEN '鸿毛饺子'
            WHEN channel_name_trim LIKE '%八马茶业%' THEN '八马茶业'
            WHEN channel_name_trim LIKE '%泰山原浆%' THEN '泰山原浆啤酒'
            WHEN channel_name_trim LIKE '%果唯伊%' THEN '果唯伊'
            WHEN channel_name_trim LIKE '%哈哈镜%' THEN '哈哈镜'
            WHEN channel_name_trim LIKE '%沙县小吃%' THEN '沙县小吃'
            WHEN channel_name_trim LIKE '%重庆小面%' THEN '重庆小面'

            -- =========== 餐饮/茶饮 ===========
            
            -- =========== 3C数码/智能家居/医药 ===========
            -- 智能锁/家居
            WHEN channel_name_trim LIKE '%鹿客%' THEN '鹿客智能锁'
            WHEN channel_name_trim LIKE '%凯迪仕%' THEN '凯迪仕智能锁'
            WHEN channel_name_trim LIKE '%德施曼%' THEN '德施曼智能锁'
            WHEN channel_name_trim LIKE '%飞利浦%' AND channel_name_trim LIKE '%锁%' THEN '飞利浦智能锁'
            
            -- 手机数码
            WHEN channel_name_trim LIKE '%华为%' AND channel_name_trim NOT LIKE '%华为路%' THEN '华为授权店'
            WHEN channel_name_trim LIKE '%小米%' AND (channel_name_trim LIKE '%家%' OR channel_name_trim LIKE '%专卖%') THEN '小米之家'
            WHEN channel_name_trim LIKE '%荣耀%' AND (channel_name_trim LIKE '%授权%' OR channel_name_trim LIKE '%专卖%') THEN '荣耀授权店'
            WHEN channel_name_trim LIKE '%OPPO%' THEN 'OPPO'
            WHEN channel_name_trim LIKE '%vivo%' THEN 'vivo'
            WHEN channel_name_trim LIKE '%爱仕达%' THEN '爱仕达'
            WHEN channel_name_trim LIKE '%Apple%' AND channel_name_trim LIKE '%授权%' THEN 'Apple授权店'

            -- 医药/酒类
            WHEN channel_name_trim LIKE '%国大药房%' THEN '国大药房'
            WHEN channel_name_trim LIKE '%同仁堂%' THEN '北京同仁堂'
            WHEN channel_name_trim LIKE '%海王星辰%' THEN '海王星辰'
            WHEN channel_name_trim LIKE '%大参林%' THEN '大参林'
            WHEN channel_name_trim LIKE '%益丰%' AND channel_name_trim LIKE '%药%' THEN '益丰大药房'
            WHEN channel_name_trim LIKE '%老百姓%' AND channel_name_trim LIKE '%药%' THEN '老百姓大药房'
            WHEN channel_name_trim LIKE '%晨光文具%' THEN '晨光文具'
            WHEN channel_name_trim LIKE '%得力文具%' THEN '得力文具'
            WHEN channel_name_trim LIKE '%贵州茅台%' OR channel_name_trim LIKE '%国酒专卖%' OR channel_name_trim LIKE '%茅台酱香%' THEN '贵州茅台'
            WHEN channel_name_trim LIKE '%国窖1573%' THEN '国窖1573'
            WHEN channel_name_trim LIKE '%1919酒类%' THEN '1919酒类直供'
            WHEN channel_name_trim LIKE '%五粮液%' THEN '五粮液'


            WHEN channel_name_trim LIKE '%百宝阁%' THEN '百宝阁生活超市'
            WHEN channel_name_trim LIKE '%百佳客%' THEN '百佳客'
            WHEN channel_name_trim LIKE '%甄小仓%' THEN '甄小仓'
            WHEN channel_name_trim LIKE '%百香鲜%' THEN '百香鲜'
            WHEN channel_name_trim LIKE '%百媚生%' THEN '百媚生'
            WHEN channel_name_trim LIKE '%田博士%' THEN '田博士'
            WHEN channel_name_trim LIKE '%甜觅日记%' THEN '甜觅日记'
            WHEN channel_name_trim LIKE '%瞳达人%' THEN '瞳达人'
            WHEN channel_name_trim LIKE '%省多多%' THEN '省多多'
            WHEN channel_name_trim LIKE '%皇婴汇%' THEN '皇婴汇'
            WHEN channel_name_trim LIKE '%百婴汇%' THEN '百婴汇'
            WHEN channel_name_trim LIKE '%百姓超市%' THEN '百姓超市'
            WHEN channel_name_trim LIKE '%百姓开心%' THEN '百姓开心'
            WHEN channel_name_trim LIKE '%百姓康%' THEN '百姓康大药房'
            
            -- =========== 兜底处理 ===========
            -- 使用原始渠道名
            ELSE channel_name
            END AS standard_vender_name
    FROM 
        (
        select 
            brand, 
            value_of_sales, 
            channel_name,
            TRIM(
                REGEXP_REPLACE(
                    channel_name,
                    '^综合[- ]*|·.*|[(（].*?[)）]',
                    ''
                )
            ) as channel_name_trim
        from dwp_prd.dwd_mt_sale_list_d
        WHERE  ds BETWEEN '20240101' AND '20241231'
        )
    GROUP BY standard_vender_name, brand
)

-- =================================================================
-- CTE 2: 品类分组
-- =================================================================
-- 功能：为每个品牌标记所属的产品品类
-- 品类定义：共13个品类 + 其他（other）
-- 用途：后续计算品类级的重点渠道标志
,gmv_with_category as (
    select
        standard_vender_name,
        brand,
        gmv,
        CASE
            WHEN brand in ('纳宝帝','百事食品','亿滋','费列罗','米老头','三胖蛋','上好佳','歌帝梵','嘉顿','嘉士利','迈大') THEN 'snack_food'
            WHEN brand in ('保乐力加','水井坊','雪花啤酒','金沙酒业','百威','嘉士伯') THEN 'alcohol'
            WHEN brand in ('可口可乐','农夫山泉','李子园') THEN 'beverages'
            WHEN brand in ('海天','太太乐','吉得利') THEN 'condiments'
            WHEN brand in ('佳能','若羽臣','科赴','爱茉莉','好来') THEN 'personal_care'
            WHEN brand in ('优诺','纽仕兰') THEN 'dairy_products'
            WHEN brand in ('圣农','通用磨坊','荷美尔') THEN 'frozen_products'
            WHEN brand in ('佳沛','丰科') THEN 'fresh_products'
            WHEN brand in ('雷米高') THEN 'pet_supplies'
            WHEN brand in ('露乐','纽瑞优') THEN 'maternal_infant_supplies'
            WHEN brand in ('三养') THEN 'instant_food'
            WHEN brand in ('雀巢') THEN 'nutritional_drink_mixes'
            WHEN brand in ('晖致','haleon') THEN 'medications'
            ELSE 'other'
        END AS category_key
    from gmv_by_brand_channel
),

-- =================================================================
-- CTE 3: 品类内GMV占比计算
-- =================================================================
-- 功能：使用窗口函数计算每个品牌在其所属品类内的累计GMV占比
-- 计算方式：
--   分子：当前品牌及之前品牌的GMV累计和（按GMV降序排列）
--   分母：该品类所有品牌的总GMV
-- 结果：sales_ratio_by_category ∈ [0, 1]
--   - 占比越小，GMV越大，该渠道在品类内越"重要"
--   - 占比≤0.8 表示该渠道在前20%的重要渠道内
gmv_ratio_by_category as (
    select
        standard_vender_name,
        brand,
        gmv,
        category_key,
        SUM(gmv) OVER (PARTITION BY category_key ORDER BY gmv DESC) / NULLIF(SUM(gmv) OVER (PARTITION BY category_key), 0) AS sales_ratio_by_category
    from gmv_with_category
),

-- =================================================================
-- CTE 4: 全品类全品牌GMV占比计算
-- =================================================================
-- 功能：计算每个品牌在全公司（所有品类所有品牌）的累计GMV占比
-- 计算方式：
--   分子：当前品牌及之前品牌的GMV累计和（按GMV降序，不分类）
--   分母：全公司所有品牌的总GMV
-- 结果：sales_ratio_all_category ∈ [0, 1]
--   - 占比≤0.8 表示该渠道在全公司的前20%重要渠道内（帕累托法则）
-- 注意：此CTE不进行品类划分，是全局计算
gmv_ratio_all_category as (
    select
        standard_vender_name,
        brand,
        gmv,
        SUM(gmv) OVER (ORDER BY gmv DESC) / NULLIF(SUM(gmv) OVER (), 0) AS sales_ratio_all_category
    from gmv_by_brand_channel
),

-- =================================================================
-- CTE 5: 重点渠道标志计算
-- =================================================================
-- 功能：根据GMV占比计算是否为重点渠道（占比≤80%）
-- 包含15个标志字段：
--   - is_key_channel_all_category: 全品类全品牌重点渠道标志
--   - is_key_channel_xxx (×13): 各个品类的重点渠道标志
--
-- 判断逻辑：
--   全品类标志 = sales_ratio_all_category ≤ 0.8 ? 1 : 0
--   品类标志 = (category = 目标品类) AND (sales_ratio_by_category ≤ 0.8) ? 1 : 0
--
-- 关键特性：
--   - 占比值越小，渠道越重要（GMV排名越靠前）
--   - 0.8阈值基于80/20帕累托法则（80%GMV来自20%渠道）
--   - 使用LEFT JOIN关联category和全局数据
ratio_flags as (
    select
        r1.standard_vender_name,
        r1.brand,
        -- 全品类全品牌重点渠道标志：使用全局GMV占比数据（r2）
        CASE WHEN r2.sales_ratio_all_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_all_category,
        -- 各品类重点渠道标志：使用品类内GMV占比数据（r1）
        CASE WHEN r1.category_key = 'snack_food' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_snack_food,
        CASE WHEN r1.category_key = 'alcohol' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_alcohol,
        CASE WHEN r1.category_key = 'beverages' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_beverages,
        CASE WHEN r1.category_key = 'condiments' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_condiments,
        CASE WHEN r1.category_key = 'personal_care' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_personal_care,
        CASE WHEN r1.category_key = 'dairy_products' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_dairy_products,
        CASE WHEN r1.category_key = 'frozen_products' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_frozen_products,
        CASE WHEN r1.category_key = 'fresh_products' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_fresh_products,
        CASE WHEN r1.category_key = 'pet_supplies' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_pet_supplies,
        CASE WHEN r1.category_key = 'maternal_infant_supplies' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_maternal_infant_supplies,
        CASE WHEN r1.category_key = 'instant_food' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_instant_food,
        CASE WHEN r1.category_key = 'nutritional_drink_mixes' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_nutritional_drink_mixes,
        CASE WHEN r1.category_key = 'medications' AND r1.sales_ratio_by_category <= 0.8 THEN 1 ELSE 0 END AS is_key_channel_medications
    from gmv_ratio_by_category r1
    -- 关联全局GMV占比数据，用于计算全品类全品牌标志
    left join gmv_ratio_all_category r2
        on r1.standard_vender_name = r2.standard_vender_name
        and r1.brand = r2.brand
)


-- =================================================================
-- 主查询：合并两层匹配结果并生成最终维表
-- =================================================================
-- 流程说明：
--   L1 (第一层): 基于销售数据的关键词匹配与维表JOIN补充
--   L2 (第二层): 从历史维表提取已有的映射关系
--   最终: COALESCE进行优先级合并（L1优先，L1缺失则用L2）
--
-- 其中：
--   - standard_vender_name: 来自销售数据清洗
--   - standard_business_format: 来自L1关键词+维表，L2历史映射
--   - 15个重点渠道标志: 来自ratio_flags CTE（基于GMV占比）

insert overwrite table dwp_dev.dim_t_datatable_vender_type_tmp_20251231 

-- 合并两层匹配结果
SELECT
  t1.brand,
  t1.platform,
  t1.collect_vender_name,
  t1.vender_name,
  t1.shop_type,
  t1.shop_type_1,
  t1.tier1,
  t1.tier2,
  t1.tier3,
  t1.mt_channel_type,
  t1.standard_vender_name,
  COALESCE(t1.standard_business_format, t2.standard_business_format, '其他') AS standard_business_format,
  t1.is_key_channel_brand,
  t1.is_key_channel_all_category,
  t1.is_key_channel_snack_food,
  t1.is_key_channel_alcohol,
  t1.is_key_channel_beverages,
  t1.is_key_channel_condiments,
  t1.is_key_channel_personal_care,
  t1.is_key_channel_dairy_products,
  t1.is_key_channel_frozen_products,
  t1.is_key_channel_fresh_products,
  t1.is_key_channel_pet_supplies,
  t1.is_key_channel_maternal_infant_supplies,
  t1.is_key_channel_instant_food,
  t1.is_key_channel_nutritional_drink_mixes,
  t1.is_key_channel_medications
FROM (
  -- =================================================================
  -- L1 第一层匹配：销售数据驱动的标准化处理
  -- =================================================================
  -- 数据源：当日ODS表（前一天的增量更新）
  -- 处理步骤：
  --   1. 清洗 collect_vender_name （去除特殊字符）
  --   2. 通过关键词匹配规则映射到 standard_vender_name
  --   3. 通过维表JOIN补充业态信息（standard_business_format）
  --   4. 通过左JOIN ratio_flags补充重点渠道标志
  --
  SELECT
    a.brand,
    a.platform,
    a.collect_vender_name,
    a.vender_name,
    a.shop_type,
    a.shop_type_1,
    a.tier1,
    a.tier2,
    a.tier3,
    c.channel_type as mt_channel_type,
    a.standard_vender_name,
    CASE
    -- ============= 业态分类规则 =============
    -- 注意：顺序很重要！特定规则要在通用规则之前
    
    -- 新零售：小时级配送模式
    WHEN a.standard_vender_name IN ('盒马', '小象超市',  '叮咚买菜', '永辉超级物种') THEN '新零售'

    -- H&Super：大型超市连锁（综合采购）
    WHEN a.standard_vender_name IN (
        '大统华', '天虹超市', '家得福超市', '北购超市', '嘉荣超市', '桂双百超市',
        '亿沣超市', '新世纪超市', '华欣连锁超市', '恩施享买乐', '家家乐超市',
        '世纪百联', '永辉超市', '华润苏果', 'easy家乐福', '联华超市',
        '北京华联超市', 'G-Super', 'Ole精品超市', 'blt生鲜超市', 'ALDI奥乐齐',
        '胖东来生活广场', '信誉楼百货超市', '北国超市', '兴龙广缘超市',
        '家家悦超市', '武商超市', '利群超市', '湖北雅斯', '河南世纪联华',
        '三江购物', '京客隆超市', '振华超市', '银座超市', '比优特超市',
        '沃尔玛', '家乐福', '大润发', '麦德龙', '卜蜂莲花', '山姆会员店',
        '欧尚', '华润万家', 'COSTCO开市客', '北京华联综超', '超市发连锁',
        '首航超市', '新华都超市', '银泰百货超市', '7FRESH七鲜',
        '（南京）世纪华联', '鲁A世纪华联', '上海世纪华联超市', '世纪华联-厦门',
        '世纪华联超市', '苏州精品世纪华联', '滨湖世纪华联', '济南世纪华联',
        '沪世纪华联', '无锡世纪华联', '新吴江世纪华联', '徐溪世纪华联',
        '张涛世纪华联', '张家港世纪华联', '平湖世纪华联', '川沙中心世纪华联',
        '仁慧世纪华联', '嘉禾世纪华联', '家豪世纪华联', '唐镇世纪华联',
        '中京世纪华联', '合肥世纪华联超市', '卫民世纪华联', '世纪华联',
        '中百', '伊藤洋华堂', 'citysuper', '永旺', '丽达超市', '好又多',
        'T11', '吉买盛', '物美超市', '中商超市', '新天地超市', '昌大昌',
        '步步高超市', '重百超市', 'BHG生活超市') THEN 'H&Super'

    -- 闪电仓：社区团购/超快物流
    WHEN a.standard_vender_name IN (
        '惠多多超市', '百宝阁生活超市', '百佳客', '甄小仓',
        '惠宜选', '快客达', 'AA百货', '讯汇通', '万辉超市',
        '欢临', '小柴购', '优购哆', '乐购达', '佳佳超市',
        '淘小丫', '鲸GO', '燃鲸购','1+1超市', '7+24福州', 
        '吉象便利', '小象购') THEN '闪电仓'

    -- CVS：便利店/便购
    WHEN a.standard_vender_name IN (
        '7-ELEVEN', '罗森', 'today', '喜士多', '快客', '昆仑好客',
        '每一天便利店', '美宜佳', '芙蓉兴盛', '全家便利店', '十足便利店',
        '可多便利', '见福便利店', '科迪便利', '闪宅便利', '易捷便利店',
        '邻几', '京东之家', '京东专卖店', '京东到家', '京东便利店', '百味林',
        '维客超市','Miller米乐', '之佳便利', '云蚂蚁便利店', '优云购便利', '优客家', '佰士乐',
        '光明便利', '全优便利', '八点半便利连锁', '友客便利', '可购24H便利店', '合家欢便利店',
        '吉客便利', '嗨家便利', '多多便利', '天富便利店', '天福', '小二街便利店',
        '巷邻', '快乐惠', '慕臣便利店', '易站', '有家便利店',
        '橙资便利店', '欧蝶隆便利店', '汇百佳便利', '熙旺便利店', '爱便利', '瓜仔便利',
        '番客', '百合e家便利店', '菜鸟便利店', '袋鼠便利', '谊品批发部', '闪电购',
        '阳光百分百', '雅堂小超', '零点便利', '鸣山优鲜', '麦格便利', '麻雀便利',
        '007便利生活' ) THEN 'CVS'

    -- ========== Mini ==========
    WHEN a.standard_vender_name IN (
        '人人乐', '苏宁小店', '百世邻里', '家园超市', '天猫小店',
        '万佳连锁超市', '一号超市') THEN 'Mini'

    -- ========== 专营店 ==========
    WHEN a.standard_vender_name IN ('鹿玖') THEN '零食专营店'
    WHEN a.standard_vender_name IN ('百香鲜', '田博士') THEN '生鲜果蔬店'
    WHEN a.standard_vender_name IN ('百媚生', '甜觅日记') THEN '美妆专营店'
    WHEN a.standard_vender_name IN ('有它宠物') THEN '宠物专营店'

    -- 美团维表补充判断 
    WHEN b.mt_retailer_secondary_category = '新供给' AND b.mt_retailer_name != '散店' THEN '闪电仓'
    WHEN c.channel_type = '便利店' AND c.channel_name not like '超市' THEN 'CVS'
    WHEN k.mt_retailer_secondary_category in ('小型超市','大型超市/卖场') AND k.mt_retailer_name != '散店' THEN 'Mini'
    WHEN d.mt_retailer_secondary_category = '零食店' AND d.mt_retailer_name != '散店' THEN '零食专营店'
    WHEN f.mt_retailer_secondary_category = '酒水店' AND f.mt_retailer_name != '散店' THEN '酒水专营店'
    WHEN g.mt_retailer_secondary_category LIKE '%美妆%' AND g.mt_retailer_name != '散店' THEN '美妆专营店'
    WHEN h.mt_retailer_secondary_category = '宠物食品/用品店' AND h.mt_retailer_name != '散店' THEN '宠物专营店'
    WHEN j.mt_retailer_secondary_category in ('综合生鲜果蔬超市','整果店') AND j.mt_retailer_name != '散店' THEN '生鲜果蔬店'

    -- 第一层未匹配返回 NULL，留给第二层处理
    ELSE NULL

    END AS standard_business_format,


    -- ============= 重点渠道标志 =============
    -- 15个标志字段：
    --   - is_key_channel_all_category: 全品类全品牌重点渠道
    --   - is_key_channel_xxx: 各品类的重点渠道
    -- 数据来源：ratio_flags CTE，基于GMV占比（帕累托法则）
    CAST(a.is_key_channel_brand as int) as is_key_channel_brand,
    COALESCE(rf.is_key_channel_all_category, 0) AS is_key_channel_all_category,
    COALESCE(rf.is_key_channel_snack_food, 0) AS is_key_channel_snack_food,
    COALESCE(rf.is_key_channel_alcohol, 0) AS is_key_channel_alcohol,
    COALESCE(rf.is_key_channel_beverages, 0) AS is_key_channel_beverages,
    COALESCE(rf.is_key_channel_condiments, 0) AS is_key_channel_condiments,
    COALESCE(rf.is_key_channel_personal_care, 0) AS is_key_channel_personal_care,
    COALESCE(rf.is_key_channel_dairy_products, 0) AS is_key_channel_dairy_products,
    COALESCE(rf.is_key_channel_frozen_products, 0) AS is_key_channel_frozen_products,
    COALESCE(rf.is_key_channel_fresh_products, 0) AS is_key_channel_fresh_products,
    COALESCE(rf.is_key_channel_pet_supplies, 0) AS is_key_channel_pet_supplies,
    COALESCE(rf.is_key_channel_maternal_infant_supplies, 0) AS is_key_channel_maternal_infant_supplies,
    COALESCE(rf.is_key_channel_instant_food, 0) AS is_key_channel_instant_food,
    COALESCE(rf.is_key_channel_nutritional_drink_mixes, 0) AS is_key_channel_nutritional_drink_mixes,
    COALESCE(rf.is_key_channel_medications, 0) as is_key_channel_medications


  FROM (
    SELECT
        brand,
        platform,
        collect_vender_name,
        collect_vender_name_trim,
        vender_name,
        shop_type,
        shop_type_1,
        tier1,
        tier2,
        tier3,
        CASE
            -- =========== 新零售 ===========
            WHEN collect_vender_name_trim LIKE '%盒马%' THEN '盒马'
            WHEN collect_vender_name_trim LIKE '%美团买菜%' THEN '小象超市'
            WHEN collect_vender_name_trim LIKE '%小象超市%' THEN '小象超市'
            WHEN collect_vender_name_trim LIKE '%小象购%' THEN '小象购'
            WHEN collect_vender_name_trim LIKE '%叮咚买菜%' THEN '叮咚买菜'
            WHEN collect_vender_name_trim LIKE '%永辉超级物种%' THEN '永辉超级物种'

            -- =========== 大型超市连锁 (H&Super) ===========
            WHEN collect_vender_name_trim LIKE '%大统华%' THEN '大统华'
            WHEN collect_vender_name_trim LIKE '%天虹%' THEN '天虹超市'
            WHEN collect_vender_name_trim LIKE '%家得福%' THEN '家得福超市'
            WHEN collect_vender_name_trim LIKE '%北购%' THEN '北购超市'
            WHEN collect_vender_name_trim LIKE '%嘉荣%' THEN '嘉荣超市'
            WHEN collect_vender_name_trim LIKE '%桂双百%' THEN '桂双百超市'
            WHEN collect_vender_name_trim LIKE '%亿沣%' THEN '亿沣超市'
            WHEN collect_vender_name_trim LIKE '%新世纪%' THEN '新世纪超市'
            WHEN collect_vender_name_trim LIKE '%华欣%' THEN '华欣连锁超市'
            WHEN collect_vender_name_trim LIKE '%恩施享买乐%' THEN '恩施享买乐'
            WHEN collect_vender_name_trim LIKE '%家家乐%' THEN '家家乐超市'
            WHEN collect_vender_name_trim LIKE '%世纪百联%' THEN '世纪百联'
            WHEN collect_vender_name_trim LIKE '%永辉%' THEN '永辉超市'
            WHEN collect_vender_name_trim LIKE '%苏果%' THEN '华润苏果'
            WHEN collect_vender_name_trim LIKE '%华润苏果%' THEN '华润苏果'
            WHEN collect_vender_name_trim LIKE '%easy家乐福%' THEN 'easy家乐福'
            WHEN collect_vender_name_trim LIKE '%联华%' THEN '联华超市'
            WHEN collect_vender_name_trim LIKE '%北京华联%' THEN '北京华联超市'
            WHEN collect_vender_name_trim LIKE '%G-Super%' THEN 'G-Super'
            WHEN collect_vender_name_trim LIKE '%Ole%' THEN 'Ole精品超市'
            WHEN collect_vender_name_trim LIKE '%blt%' THEN 'blt生鲜超市'
            WHEN collect_vender_name_trim LIKE '%ALDI%' THEN 'ALDI奥乐齐'
            WHEN collect_vender_name_trim LIKE '%奥乐齐%' THEN 'ALDI奥乐齐'
            WHEN collect_vender_name_trim LIKE '%胖东来%' THEN '胖东来生活广场'
            WHEN collect_vender_name_trim LIKE '%信誉楼%' THEN '信誉楼百货超市'
            WHEN collect_vender_name_trim LIKE '%北国%' THEN '北国超市'
            WHEN collect_vender_name_trim LIKE '%兴龙广缘%' THEN '兴龙广缘超市'
            WHEN collect_vender_name_trim LIKE '%家家悦%' THEN '家家悦超市'
            WHEN collect_vender_name_trim LIKE '%武商%' THEN '武商超市'
            WHEN collect_vender_name_trim LIKE '%利群%' THEN '利群超市'
            WHEN collect_vender_name_trim LIKE '%湖北雅斯%' THEN '湖北雅斯'
            WHEN collect_vender_name_trim LIKE '%河南世纪联华%' THEN '河南世纪联华'
            WHEN collect_vender_name_trim LIKE '%三江购物%' THEN '三江购物'
            WHEN collect_vender_name_trim LIKE '%三江%' THEN '三江购物'
            WHEN collect_vender_name_trim LIKE '%京客隆%' THEN '京客隆超市'
            WHEN collect_vender_name_trim LIKE '%振华%' THEN '振华超市'
            WHEN collect_vender_name_trim LIKE '%银座%' THEN '银座超市'
            WHEN collect_vender_name_trim LIKE '%比优特%' THEN '比优特超市'
            WHEN collect_vender_name_trim LIKE '%沃尔玛%' THEN '沃尔玛'
            WHEN collect_vender_name_trim LIKE '%家乐福%' THEN '家乐福'
            WHEN collect_vender_name_trim LIKE '%大润发%' THEN '大润发'
            WHEN collect_vender_name_trim LIKE '%麦德龙%' THEN '麦德龙'
            WHEN collect_vender_name_trim LIKE '%卜蜂莲花%' THEN '卜蜂莲花'
            WHEN collect_vender_name_trim LIKE '%卜蜂%' THEN '卜蜂莲花'
            WHEN collect_vender_name_trim LIKE '%山姆%' THEN '山姆会员店'
            WHEN collect_vender_name_trim LIKE '%欧尚%' THEN '欧尚'
            WHEN collect_vender_name_trim LIKE '%华润万家%' THEN '华润万家'
            WHEN collect_vender_name_trim LIKE '%万家CITY%' THEN '华润万家'
            WHEN collect_vender_name_trim LIKE '%开市客%' THEN 'COSTCO开市客'
            WHEN collect_vender_name_trim LIKE '%华联综超%' THEN '北京华联综超'
            WHEN collect_vender_name_trim LIKE '%超市发%' THEN '超市发连锁'
            WHEN collect_vender_name_trim LIKE '%首航%' THEN '首航超市'
            WHEN collect_vender_name_trim LIKE '%新华都%' THEN '新华都超市'
            WHEN collect_vender_name_trim LIKE '%银泰%' THEN '银泰百货超市'
            WHEN collect_vender_name_trim LIKE '%绿标店%' THEN '永辉超市'
            WHEN collect_vender_name_trim LIKE '%7FRESH%' THEN '7FRESH七鲜'
            WHEN collect_vender_name_trim LIKE '%7%FRESH%' THEN '7FRESH七鲜'
            WHEN collect_vender_name_trim LIKE '%（南京）世纪华联%' THEN '（南京）世纪华联'
            WHEN collect_vender_name_trim LIKE '%鲁A世纪华联%' THEN '鲁A世纪华联'
            WHEN collect_vender_name_trim LIKE '%上海世纪华联超市%' THEN '上海世纪华联超市'
            WHEN collect_vender_name_trim LIKE '%世纪华联-厦门%' THEN '世纪华联-厦门'
            WHEN collect_vender_name_trim LIKE '%世纪华联超市%' THEN '世纪华联超市'
            WHEN collect_vender_name_trim LIKE '%苏州精品世纪华联%' THEN '苏州精品世纪华联'
            WHEN collect_vender_name_trim LIKE '%滨湖世纪华联%' THEN '滨湖世纪华联'
            WHEN collect_vender_name_trim LIKE '%济南世纪华联%' THEN '济南世纪华联'
            WHEN collect_vender_name_trim LIKE '%沪世纪华联%' THEN '沪世纪华联'
            WHEN collect_vender_name_trim LIKE '%无锡世纪华联%' THEN '无锡世纪华联'
            WHEN collect_vender_name_trim LIKE '%新吴江世纪华联%' THEN '新吴江世纪华联'
            WHEN collect_vender_name_trim LIKE '%徐溪世纪华联%' THEN '徐溪世纪华联'
            WHEN collect_vender_name_trim LIKE '%张涛世纪华联%' THEN '张涛世纪华联'
            WHEN collect_vender_name_trim LIKE '%张家港世纪华联%' THEN '张家港世纪华联'
            WHEN collect_vender_name_trim LIKE '%平湖世纪华联%' THEN '平湖世纪华联'
            WHEN collect_vender_name_trim LIKE '%川沙中心世纪华联%' THEN '川沙中心世纪华联'
            WHEN collect_vender_name_trim LIKE '%仁慧世纪华联%' THEN '仁慧世纪华联'
            WHEN collect_vender_name_trim LIKE '%嘉禾世纪华联%' THEN '嘉禾世纪华联'
            WHEN collect_vender_name_trim LIKE '%家豪世纪华联%' THEN '家豪世纪华联'
            WHEN collect_vender_name_trim LIKE '%唐镇世纪华联%' THEN '唐镇世纪华联'
            WHEN collect_vender_name_trim LIKE '%中京世纪华联%' THEN '中京世纪华联'
            WHEN collect_vender_name_trim LIKE '%合肥世纪华联超市%' THEN '合肥世纪华联超市'
            WHEN collect_vender_name_trim LIKE '%卫民世纪华联%' THEN '卫民世纪华联'
            WHEN collect_vender_name_trim LIKE '%世纪华联%' THEN '世纪华联'
            WHEN collect_vender_name_trim LIKE '%中百仓储%' THEN '中百'
            WHEN collect_vender_name_trim LIKE '%中百超市%' THEN '中百'
            WHEN collect_vender_name_trim LIKE '%伊藤洋华堂%' THEN '伊藤洋华堂'
            WHEN collect_vender_name_trim LIKE '%citysuper%' THEN 'citysuper'
            WHEN collect_vender_name_trim LIKE '%永旺%' THEN '永旺'
            WHEN collect_vender_name_trim LIKE '%AEON%' THEN '永旺'
            WHEN collect_vender_name_trim LIKE '%吉之岛%' THEN '永旺'
            WHEN collect_vender_name_trim LIKE '%丽达%' THEN '丽达超市'
            WHEN collect_vender_name_trim LIKE '%好又多%' THEN '好又多'
            WHEN collect_vender_name_trim LIKE '%T11生鲜超市%' THEN 'T11'
            WHEN collect_vender_name_trim LIKE '%T11%' THEN 'T11'
            WHEN collect_vender_name_trim LIKE '%吉买盛%' THEN '吉买盛'
            WHEN collect_vender_name_trim LIKE '%物美%' THEN '物美超市'
            WHEN collect_vender_name_trim LIKE '%中商超市%' THEN '中商超市'
            WHEN collect_vender_name_trim LIKE '%新天地超市%' THEN '新天地超市'
            WHEN collect_vender_name_trim LIKE '%新天地%' THEN '新天地超市'
            WHEN collect_vender_name_trim LIKE '%昌大昌%' THEN '昌大昌'
            WHEN collect_vender_name_trim LIKE '%步步高%' THEN '步步高超市'
            WHEN collect_vender_name_trim LIKE '%重百超市%' THEN '重百超市'
            WHEN collect_vender_name_trim LIKE '%BHG生活超市%' THEN 'BHG生活超市'

            -- =========== 社区团购（闪电仓） ===========
            WHEN collect_vender_name_trim LIKE '%惠多多%' THEN '惠多多超市'
            WHEN collect_vender_name_trim LIKE '%共橙%' THEN '惠宜选'
            WHEN collect_vender_name_trim LIKE '%惠宜选%' THEN '惠宜选'
            WHEN collect_vender_name_trim LIKE '%拾惠客%' THEN '惠宜选'
            WHEN collect_vender_name_trim LIKE '%快客达%' THEN '快客达'
            WHEN collect_vender_name_trim LIKE '%嘟便利%' THEN '快客达'
            WHEN collect_vender_name_trim LIKE '%AA百货%' THEN 'AA百货'
            WHEN collect_vender_name_trim LIKE '%公里购%' THEN 'AA百货'
            WHEN collect_vender_name_trim LIKE '%亿客满%' THEN 'AA百货'
            WHEN collect_vender_name_trim LIKE '%星马快送%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%骏兔快送%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%米熊仓鼠%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%快时多%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%好多购%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%百货佬%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%万辉超市%' THEN '万辉超市'
            WHEN collect_vender_name_trim LIKE '%台象超市%' THEN '万辉超市'
            WHEN collect_vender_name_trim LIKE '%拾客%' THEN '欢临'
            WHEN collect_vender_name_trim LIKE '%欢临%' THEN '欢临'
            WHEN collect_vender_name_trim LIKE '%优易达%' THEN '欢临'
            WHEN collect_vender_name_trim LIKE '%小柴购%' THEN '小柴购'
            WHEN collect_vender_name_trim LIKE '%全好佳%' THEN '小柴购'
            WHEN collect_vender_name_trim LIKE '%优购哆%' THEN '优购哆'
            WHEN collect_vender_name_trim LIKE '%环小超%' THEN '优购哆'
            WHEN collect_vender_name_trim LIKE '%乐购达%' THEN '乐购达'
            WHEN collect_vender_name_trim LIKE '%惠邻百佳%' THEN '乐购达'
            WHEN collect_vender_name_trim LIKE '%佳佳超市%' THEN '佳佳超市'
            WHEN collect_vender_name_trim LIKE '%送佳%' THEN '佳佳超市'
            WHEN collect_vender_name_trim LIKE '%淘小丫%' THEN '淘小丫'
            WHEN collect_vender_name_trim LIKE '%佳客到%' THEN '淘小丫'
            WHEN collect_vender_name_trim LIKE '%鲸GO%' THEN '鲸GO'
            WHEN collect_vender_name_trim LIKE '%句鲸百货%' THEN '鲸GO'
            WHEN collect_vender_name_trim LIKE '%燃鲸购%' THEN '燃鲸购'
            WHEN collect_vender_name_trim LIKE '%小都柿%' THEN '燃鲸购'

            -- =========== CVS（便利店） ===========
            WHEN collect_vender_name_trim LIKE '%711%' 
                OR collect_vender_name_trim LIKE '%7-11%'
                OR collect_vender_name_trim LIKE '%7%Eleven%' 
                OR collect_vender_name_trim LIKE '%7%ELEVEN%' 
                OR collect_vender_name_trim LIKE '%7%ELEVEn%' 
                OR collect_vender_name_trim LIKE '%7%eleven%' THEN '7-ELEVEN'
            WHEN collect_vender_name_trim LIKE '%罗森%' THEN '罗森'
            WHEN collect_vender_name_trim LIKE '%today%' THEN 'today'
            WHEN collect_vender_name_trim LIKE '%喜士多%' THEN '喜士多'
            WHEN collect_vender_name_trim LIKE '%快客%' THEN '快客'
            WHEN collect_vender_name_trim LIKE '%昆仑好客%' THEN '昆仑好客'
            WHEN collect_vender_name_trim LIKE '%每一天%' THEN '每一天便利店'
            WHEN collect_vender_name_trim LIKE '%美宜佳%' THEN '美宜佳'
            WHEN collect_vender_name_trim LIKE '%芙蓉兴盛%' THEN '芙蓉兴盛'
            WHEN collect_vender_name_trim LIKE '%全家%' THEN '全家便利店'
            WHEN collect_vender_name_trim LIKE '%十足便利店%' THEN '十足便利店'
            WHEN collect_vender_name_trim LIKE '%可多%' THEN '可多便利'
            WHEN collect_vender_name_trim LIKE '%见福%' THEN '见福便利店'
            WHEN collect_vender_name_trim LIKE '%科迪%' THEN '科迪便利'
            WHEN collect_vender_name_trim LIKE '%闪宅%' THEN '闪宅便利'
            WHEN collect_vender_name_trim LIKE '%易捷%' THEN '易捷便利店'

            -- =========== Mini（小型便利店） ===========
            WHEN collect_vender_name_trim LIKE '%人人乐%' THEN '人人乐'
            WHEN collect_vender_name_trim LIKE '%苏宁易购%' or collect_vender_name_trim LIKE '%苏宁小店%' THEN '苏宁小店'
            WHEN collect_vender_name_trim LIKE '%百世邻里%' THEN '百世邻里'
            WHEN collect_vender_name_trim LIKE '%家园超市%' THEN '家园超市'
            WHEN collect_vender_name_trim LIKE '%天猫小店%' THEN '天猫小店'
            WHEN collect_vender_name_trim LIKE '%万佳连锁超市%' THEN '万佳连锁超市'
            WHEN collect_vender_name_trim LIKE '%一号超市%' THEN '一号超市'

            -- =========== 专营店 ===========
            WHEN collect_vender_name_trim LIKE '%鹿玖%' THEN '鹿玖'

            -- =========== 其他零售 ===========
            WHEN collect_vender_name_trim LIKE '%宅小熊%' THEN '宅小熊超市'
            WHEN collect_vender_name_trim LIKE '%新光明%' THEN '新光明'
            WHEN collect_vender_name_trim LIKE '%沪闪%' THEN '沪闪便利'
            WHEN collect_vender_name_trim LIKE '%7+24%' THEN '7+24福州'
            WHEN collect_vender_name_trim LIKE '%佳乐家%' THEN '佳乐家'
            WHEN collect_vender_name_trim LIKE '%万佳%' THEN '万佳连锁超市'
            WHEN collect_vender_name_trim LIKE '%乐乐精品%' THEN '乐乐精品'
            WHEN collect_vender_name_trim LIKE '%犀牛%' THEN '犀牛百货'
            WHEN collect_vender_name_trim LIKE '%鲸选%' THEN '鲸选乐购'
            WHEN collect_vender_name_trim LIKE '%优可云%' THEN '优可云端'
            WHEN collect_vender_name_trim LIKE '%哆鲸选%' THEN '哆鲸选'
            WHEN collect_vender_name_trim LIKE '%讯汇通%' THEN '讯汇通'
            WHEN collect_vender_name_trim LIKE '%瑞文优选%' THEN '瑞文优选'
            WHEN collect_vender_name_trim LIKE '禾味寿司（华润苏果店）' THEN '禾味寿司'
            
            -- [华润万家系]
            WHEN collect_vender_name_trim LIKE '%万家MART%' THEN '万家MART'
            WHEN collect_vender_name_trim LIKE '%万家LIFE%' OR collect_vender_name_trim LIKE '%万家life%' THEN '万家LIFE'
            WHEN collect_vender_name_trim LIKE '%Vanguard%' OR collect_vender_name_trim LIKE '%萬家%' THEN '华润万家'

            -- 电商/平台类
            WHEN collect_vender_name_trim LIKE '%天猫超市%' THEN '天猫小店'
            WHEN collect_vender_name_trim LIKE '%京东之家%' THEN '京东之家'
            WHEN collect_vender_name_trim LIKE '%京东专卖店%' THEN '京东专卖店'
            WHEN collect_vender_name_trim LIKE '%京东到家%' THEN '京东到家'
            WHEN collect_vender_name_trim LIKE '%京东%' THEN '京东便利店'
            WHEN collect_vender_name_trim LIKE '%京喜%' THEN '京喜便利店'
            WHEN collect_vender_name_trim LIKE '%百味林%' THEN '百味林'
            WHEN collect_vender_name_trim LIKE '%淘宝便利%' THEN '淘宝便利店'

            -- 药店/个护类
            WHEN collect_vender_name_trim LIKE '%屈臣氏%' THEN '屈臣氏'
            WHEN collect_vender_name_trim LIKE '%农工商%' THEN '农工商超市'

            -- 其他复杂长尾案例
            WHEN collect_vender_name_trim LIKE '%美医刻%' THEN '美医刻医疗'
            WHEN collect_vender_name_trim LIKE '%N多%' AND collect_vender_name_trim LIKE '%寿司%' THEN 'N多寿司'
            WHEN collect_vender_name_trim LIKE '1+1%' AND (collect_vender_name_trim LIKE '%超市%' OR collect_vender_name_trim LIKE '%便利%' OR collect_vender_name_trim LIKE '%仓储%') THEN '1+1超市'
            WHEN collect_vender_name_trim LIKE '1+家%' THEN '1+家'
            -- [雅苑]
            WHEN collect_vender_name_trim LIKE '雅苑%' OR collect_vender_name_trim LIKE '%雅苑超市%' OR collect_vender_name_trim LIKE '%雅苑便利%' THEN '雅苑超市'
            -- [美好超市]
            WHEN collect_vender_name_trim LIKE '美好%' AND (collect_vender_name_trim LIKE '%超市%' OR collect_vender_name_trim LIKE '%便利%') THEN '美好超市'
            -- [平台/配送类]
            WHEN collect_vender_name_trim LIKE '啥都有%' THEN '啥都有平台'
            WHEN collect_vender_name_trim LIKE '京分达%' THEN '京分达'
            WHEN collect_vender_name_trim LIKE '%快送侠%' THEN '快送侠'
            -- [华联系 - 需区分]
            WHEN collect_vender_name_trim LIKE '%杭州华联%' THEN '杭州华联'
            -- WHEN collect_vender_name_trim LIKE '%华联%' THEN '华联超市'

            -- =========== 高频连锁渠道 ===========
            -- 生鲜/食品专卖
            WHEN collect_vender_name_trim LIKE '%锅圈食汇%' THEN '锅圈食汇'
            WHEN collect_vender_name_trim LIKE '%百果园%' THEN '百果园'
            WHEN collect_vender_name_trim LIKE '%周黑鸭%' THEN '周黑鸭'
            WHEN collect_vender_name_trim LIKE '%绝味%' THEN '绝味鸭脖'
            WHEN collect_vender_name_trim LIKE '%紫燕百味鸡%' THEN '紫燕百味鸡'
            WHEN collect_vender_name_trim LIKE '%久久丫%' THEN '久久丫'
            WHEN collect_vender_name_trim LIKE '%煌上煌%' THEN '煌上煌'
            WHEN collect_vender_name_trim LIKE '%来伊份%' THEN '来伊份'
            WHEN collect_vender_name_trim LIKE '%三只松鼠%' THEN '三只松鼠'
            WHEN collect_vender_name_trim LIKE '%良品铺子%' THEN '良品铺子'
            
            -- 区域超市/便利店
            WHEN collect_vender_name_trim LIKE '%正大优鲜%' THEN '正大优鲜'
            WHEN collect_vender_name_trim LIKE '%中央红小月亮%' THEN '中央红小月亮'
            WHEN collect_vender_name_trim LIKE '%安德利%' AND collect_vender_name_trim LIKE '%超市%' THEN '安德利超市'
            WHEN collect_vender_name_trim LIKE '%信佰佳%' THEN '信佰佳'
            WHEN collect_vender_name_trim LIKE '%维客%' THEN '维客超市'
            WHEN collect_vender_name_trim LIKE '%新百超市%' THEN '新百超市'
            WHEN collect_vender_name_trim LIKE '%吉象便利%' THEN '吉象便利'
            WHEN collect_vender_name_trim LIKE '%珊珊便利%' THEN '珊珊便利'
            WHEN collect_vender_name_trim LIKE '%好的便利%' THEN '好的便利'
            WHEN collect_vender_name_trim LIKE '%闪宅便利%' THEN '闪宅便利'
            WHEN collect_vender_name_trim LIKE '%易捷%' OR collect_vender_name_trim LIKE '%中石化%' THEN '易捷便利店'
            WHEN collect_vender_name_trim LIKE '%昆仑好客%' OR collect_vender_name_trim LIKE '%中石油%' THEN '昆仑好客'
            WHEN collect_vender_name_trim LIKE '%昔多购%' THEN '昔多购'
            WHEN collect_vender_name_trim LIKE '%惠立送%' THEN '惠立送'
            WHEN collect_vender_name_trim LIKE '%到邻%' THEN '到邻'
            WHEN collect_vender_name_trim LIKE '%左邻右舍%' THEN '左邻右舍'
            WHEN collect_vender_name_trim LIKE '%时刻便利%' THEN '时刻便利'
            WHEN collect_vender_name_trim LIKE '%百大合家福%' OR collect_vender_name_trim LIKE '%合家福超市%' THEN '百大合家福'
            WHEN collect_vender_name_trim LIKE '%橙子便利%' OR collect_vender_name_trim LIKE '橙子%' THEN '橙子便利'
            WHEN collect_vender_name_trim LIKE '%联盛%' AND collect_vender_name_trim LIKE '%超市%' THEN '联盛超市'
            WHEN collect_vender_name_trim LIKE '%雅堂小超%' THEN '雅堂小超'
            WHEN collect_vender_name_trim LIKE '%省乐全%' THEN '省乐全'
            WHEN collect_vender_name_trim LIKE '%阳光小玛特%' THEN '阳光小玛特'
            WHEN collect_vender_name_trim LIKE '%家园%' AND (collect_vender_name_trim LIKE '%便利%' OR collect_vender_name_trim LIKE '%超市%') THEN '家园超市'
            WHEN collect_vender_name_trim LIKE '%昌大昌%' THEN '昌大昌'
            WHEN collect_vender_name_trim LIKE '%007便利%' THEN '007便利生活'
            WHEN collect_vender_name_trim LIKE '%合力超市%' OR (collect_vender_name_trim LIKE '%合力%' AND collect_vender_name_trim LIKE '%超市%') THEN '合力超市'
            WHEN collect_vender_name_trim LIKE '%芙蓉兴盛%' THEN '芙蓉兴盛'
            WHEN collect_vender_name_trim LIKE '%红旗连锁%' THEN '红旗连锁'
            WHEN collect_vender_name_trim LIKE '%舞东风%' THEN '舞东风'
            WHEN collect_vender_name_trim LIKE '%十足%' THEN '十足便利店'
            WHEN collect_vender_name_trim LIKE '%见福%' THEN '见福便利店'
            WHEN collect_vender_name_trim LIKE '%邻几%' THEN '邻几'
            WHEN collect_vender_name_trim LIKE '%Today%' THEN 'Today便利店'
            WHEN collect_vender_name_trim LIKE '%友客%' THEN '友客便利'
            WHEN collect_vender_name_trim LIKE '%可多%' THEN '可多便利'
            WHEN collect_vender_name_trim LIKE '%百世邻里%' THEN '百世邻里'
            WHEN collect_vender_name_trim LIKE '%乐豆家%' THEN '乐豆家'
            WHEN collect_vender_name_trim LIKE '%每一天%' THEN '每一天便利店'
            WHEN collect_vender_name_trim LIKE '%唐久%' THEN '唐久便利'
            WHEN collect_vender_name_trim LIKE '%金虎%' THEN '金虎便利'
            WHEN collect_vender_name_trim LIKE '%美特好%' THEN '美特好'
            WHEN collect_vender_name_trim LIKE '%比宜德%' THEN '比宜德'
            WHEN collect_vender_name_trim LIKE '%谊品生鲜%' THEN '谊品生鲜'
            WHEN collect_vender_name_trim LIKE '%钱大妈%' THEN '钱大妈'
            WHEN collect_vender_name_trim LIKE '%万德福%' THEN '万德福'
            WHEN collect_vender_name_trim LIKE '%好邻居%' THEN '好邻居'
            -- WHEN collect_vender_name_trim LIKE '%福满家%' THEN '福满家'
            -- WHEN collect_vender_name_trim LIKE '%家家悦%' THEN '家家悦'
            -- WHEN collect_vender_name_trim LIKE '%步步高%' THEN '步步高'
            -- WHEN collect_vender_name_trim LIKE '%人人乐%' THEN '人人乐'
            -- WHEN collect_vender_name_trim LIKE '%京客隆%' THEN '京客隆'
            WHEN collect_vender_name_trim LIKE '%天虹%' THEN '天虹超市'
            WHEN collect_vender_name_trim LIKE '%利群%' THEN '利群超市'
            WHEN collect_vender_name_trim LIKE '%浙北超市%' OR (collect_vender_name_trim LIKE '%浙北%' AND collect_vender_name_trim LIKE '%购物%') THEN '浙北超市'

            -- =========== 餐饮/茶饮 ===========
            WHEN collect_vender_name_trim LIKE '%正新%' AND collect_vender_name_trim LIKE '%鸡排%' THEN '正新鸡排'
            WHEN collect_vender_name_trim LIKE '%豪大大%' THEN '豪大大鸡排'
            WHEN collect_vender_name_trim LIKE '%第一佳%' AND collect_vender_name_trim LIKE '%鸡排%' THEN '第一佳大鸡排'
            WHEN collect_vender_name_trim LIKE '%德克士%' THEN '德克士'
            WHEN collect_vender_name_trim LIKE '%蜜雪冰城%' THEN '蜜雪冰城'
            WHEN collect_vender_name_trim LIKE '%大通冰室%' THEN '大通冰室'
            WHEN collect_vender_name_trim LIKE '%阿姨奶茶%' THEN '阿姨奶茶'
            WHEN collect_vender_name_trim LIKE '%贡茶%' THEN '贡茶'
            WHEN collect_vender_name_trim LIKE '%杨国福%' THEN '杨国福麻辣烫'
            WHEN collect_vender_name_trim LIKE '%张亮%' AND collect_vender_name_trim LIKE '%麻辣烫%' THEN '张亮麻辣烫'
            WHEN collect_vender_name_trim LIKE '%杨铭宇%' THEN '杨铭宇黄焖鸡'
            WHEN collect_vender_name_trim LIKE '%吉祥馄饨%' THEN '吉祥馄饨'
            WHEN collect_vender_name_trim LIKE '%如意馄饨%' THEN '如意馄饨'
            WHEN collect_vender_name_trim LIKE '%鸿毛饺子%' THEN '鸿毛饺子'
            WHEN collect_vender_name_trim LIKE '%八马茶业%' THEN '八马茶业'
            WHEN collect_vender_name_trim LIKE '%泰山原浆%' THEN '泰山原浆啤酒'
            WHEN collect_vender_name_trim LIKE '%果唯伊%' THEN '果唯伊'
            WHEN collect_vender_name_trim LIKE '%哈哈镜%' THEN '哈哈镜'
            WHEN collect_vender_name_trim LIKE '%沙县小吃%' THEN '沙县小吃'
            WHEN collect_vender_name_trim LIKE '%重庆小面%' THEN '重庆小面'

            -- =========== 3C数码/智能家居/医药 ===========
            -- 智能锁/家居
            WHEN collect_vender_name_trim LIKE '%鹿客%' THEN '鹿客智能锁'
            WHEN collect_vender_name_trim LIKE '%凯迪仕%' THEN '凯迪仕智能锁'
            WHEN collect_vender_name_trim LIKE '%德施曼%' THEN '德施曼智能锁'
            WHEN collect_vender_name_trim LIKE '%飞利浦%' AND collect_vender_name_trim LIKE '%锁%' THEN '飞利浦智能锁'
            
            -- =========== 3C数码/家居 ===========
            WHEN collect_vender_name_trim LIKE '%华为%' AND collect_vender_name_trim NOT LIKE '%华为路%' THEN '华为授权店'
            WHEN collect_vender_name_trim LIKE '%小米%' AND (collect_vender_name_trim LIKE '%家%' OR collect_vender_name_trim LIKE '%专卖%') THEN '小米之家'
            WHEN collect_vender_name_trim LIKE '%荣耀%' AND (collect_vender_name_trim LIKE '%授权%' OR collect_vender_name_trim LIKE '%专卖%') THEN '荣耀授权店'
            WHEN collect_vender_name_trim LIKE '%OPPO%' THEN 'OPPO'
            WHEN collect_vender_name_trim LIKE '%vivo%' THEN 'vivo'
            WHEN collect_vender_name_trim LIKE '%爱仕达%' THEN '爱仕达'
            WHEN collect_vender_name_trim LIKE '%Apple%' AND collect_vender_name_trim LIKE '%授权%' THEN 'Apple授权店'

            -- =========== 医药/酒类 ===========
            WHEN collect_vender_name_trim LIKE '%国大药房%' THEN '国大药房'
            WHEN collect_vender_name_trim LIKE '%同仁堂%' THEN '北京同仁堂'
            WHEN collect_vender_name_trim LIKE '%海王星辰%' THEN '海王星辰'
            WHEN collect_vender_name_trim LIKE '%大参林%' THEN '大参林'
            WHEN collect_vender_name_trim LIKE '%益丰%' AND collect_vender_name_trim LIKE '%药%' THEN '益丰大药房'
            WHEN collect_vender_name_trim LIKE '%老百姓%' AND collect_vender_name_trim LIKE '%药%' THEN '老百姓大药房'
            WHEN collect_vender_name_trim LIKE '%晨光文具%' THEN '晨光文具'
            WHEN collect_vender_name_trim LIKE '%得力文具%' THEN '得力文具'
            WHEN collect_vender_name_trim LIKE '%贵州茅台%' OR collect_vender_name_trim LIKE '%国酒专卖%' OR collect_vender_name_trim LIKE '%茅台酱香%' THEN '贵州茅台'
            WHEN collect_vender_name_trim LIKE '%国窖1573%' THEN '国窖1573'
            WHEN collect_vender_name_trim LIKE '%1919酒类%' THEN '1919酒类直供'
            WHEN collect_vender_name_trim LIKE '%五粮液%' THEN '五粮液'

            -- =========== 其他补充映射/兜底 ===========
            WHEN collect_vender_name_trim LIKE '%百宝阁%' THEN '百宝阁生活超市'
            WHEN collect_vender_name_trim LIKE '%百佳客%' THEN '百佳客'
            WHEN collect_vender_name_trim LIKE '%甄小仓%' THEN '甄小仓'
            WHEN collect_vender_name_trim LIKE '%百香鲜%' THEN '百香鲜'
            WHEN collect_vender_name_trim LIKE '%百媚生%' THEN '百媚生'
            WHEN collect_vender_name_trim LIKE '%田博士%' THEN '田博士'
            WHEN collect_vender_name_trim LIKE '%甜觅日记%' THEN '甜觅日记'
            WHEN collect_vender_name_trim LIKE '%瞳达人%' THEN '瞳达人'
            WHEN collect_vender_name_trim LIKE '%省多多%' THEN '省多多'
            WHEN collect_vender_name_trim LIKE '%皇婴汇%' THEN '皇婴汇'
            WHEN collect_vender_name_trim LIKE '%百婴汇%' THEN '百婴汇'
            WHEN collect_vender_name_trim LIKE '%百姓超市%' THEN '百姓超市'
            WHEN collect_vender_name_trim LIKE '%百姓开心%' THEN '百姓开心'
            WHEN collect_vender_name_trim LIKE '%百姓康%' THEN '百姓康大药房'
            -- =========== 兜底处理 ===========
            -- 使用trimmed渠道名
            ELSE collect_vender_name
            END AS standard_vender_name,
        
        is_key_channel_brand

        from (
            -- ============= 原始数据清洗 =============
            -- 数据源：ODS增量表（前一天数据）
            -- 清洗步骤：
            --   1. 清洗 collect_vender_name 
            --   2. 去除特殊字符（·和括号）
            SELECT
                brand,
                platform,
                vender_name,
                collect_vender_name,
                shop_type,
                shop_type_1,
                tier1,
                tier2,
                tier3,
                TRIM(
                    REGEXP_REPLACE(
                        collect_vender_name,
                        '^综合[- ]*|·.*|[(（].*?[)）]',
                        ''
                    )
                )as collect_vender_name_trim,
                is_key_channel_brand
            FROM 
            dwp_prd.ods_dim_t_datatable_vender_type_da
            where ds='${bdp.system.bizdate}')
    ) a 

LEFT JOIN (
    SELECT DISTINCT mt_retailer_name, mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category = '新供给'
) b
ON a.collect_vender_name = b.mt_retailer_name

LEFT JOIN (
    SELECT DISTINCT mt_retailer_name, mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category = '零食店'
) d
ON a.collect_vender_name = d.mt_retailer_name

LEFT JOIN (
    SELECT DISTINCT mt_retailer_name, mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category = '酒水店'
) f
ON a.collect_vender_name = f.mt_retailer_name

LEFT JOIN (
    SELECT mt_retailer_name, MIN(mt_retailer_secondary_category) AS mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category LIKE '%美妆%'
    GROUP BY mt_retailer_name
) g
ON a.collect_vender_name = g.mt_retailer_name

LEFT JOIN (
    SELECT DISTINCT mt_retailer_name, mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category = '宠物食品/用品店'
) h
ON a.collect_vender_name = h.mt_retailer_name

LEFT JOIN (
    SELECT mt_retailer_name, MIN(mt_retailer_secondary_category) AS mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category IN ('综合生鲜果蔬超市', '整果店')
    GROUP BY mt_retailer_name
) j
ON a.collect_vender_name = j.mt_retailer_name

LEFT JOIN (
    SELECT DISTINCT mt_retailer_name, mt_retailer_secondary_category
    FROM dwp_prd.dim_t_datatable_mt_retailer_type
    WHERE mt_retailer_secondary_category = '小型超市'
) k
ON a.collect_vender_name = k.mt_retailer_name


LEFT JOIN (
    SELECT channel_name,
        CASE 
            WHEN channel_name LIKE '%超市%' and channel_type = '便利店' THEN '超市'
            ELSE channel_type
            END AS channel_type 
    FROM(
        SELECT
            channel_name,
            case 
                WHEN channel_name LIKE '%便利%' THEN '便利店' 
                else max(channel_type) 
                end as channel_type
        FROM dwp_prd.dwd_mt_sale_list_d
        WHERE ds >= '20230101'
        and channel_type IS NOT NULL 
        AND channel_type NOT IN ('', 'null')
        GROUP BY channel_name
        )    
) c
ON a.collect_vender_name = c.channel_name



  -- ============= GMV占比驱动的重点渠道标志 =============
  -- 关键词匹配规则：累计GMV占比≤80%为重点渠道（帕累托法则）
  -- 数据来源：ratio_flags CTE（基于销售历史数据）
  LEFT JOIN ratio_flags rf
  ON a.standard_vender_name = rf.standard_vender_name
  AND a.brand = rf.brand

) t1

-- =================================================================
-- L2 第二层映射：从历史维表补充数据
-- =================================================================
-- 数据源：前次运行生成的维表
-- 目的：补充上一次运行的已有映射关系（业态分类）
-- 优先级：L1匹配结果优先，L1缺失时使用L2历史值

LEFT JOIN (
  SELECT DISTINCT
    standard_vender_name,
    standard_business_format
  FROM dim_t_datatable_vender_type
  WHERE standard_business_format IS NOT NULL
    AND standard_business_format != '其他'
) t2
ON t1.standard_vender_name = t2.standard_vender_name
  AND t1.standard_business_format IS NULL  -- 只对第一层未匹配的记录生效
;


