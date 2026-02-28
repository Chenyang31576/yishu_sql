# SQL 优先级冲突检测报告

## 📊 检测结果
**发现 14 个优先级冲突问题**（包括两个CASE WHEN块）

---

## 🔴 第一部分：CTE 1 (gmv_by_brand_channel) 中的冲突

### 冲突1：永辉系列
```
Line 83:  WHEN channel_name_trim LIKE '%永辉%' THEN '永辉超市'
Line 84:  WHEN channel_name_trim LIKE '%苏果%' THEN '华润苏果'
Line 85:  WHEN channel_name_trim LIKE '%华润苏果%' THEN '华润苏果'
          ❌ 问题：Line 84 会捕捉 '%苏果%'，导致 Line 85 永远无法执行
```
**修复方案**：调整顺序
```sql
WHEN channel_name_trim LIKE '%华润苏果%' THEN '华润苏果'   -- 优先
WHEN channel_name_trim LIKE '%苏果%' THEN '华润苏果'       -- 备用
```

---

### 冲突2：永辉及其子品牌
```
Line 83:  WHEN channel_name_trim LIKE '%永辉%' THEN '永辉超市'
Line 79:  WHEN channel_name_trim LIKE '%永辉超级物种%' THEN '永辉超级物种'
          ❌ 问题：Line 83 是通用规则，但应该在 Line 79 之后执行
```
**应该改为**：
```sql
WHEN channel_name_trim LIKE '%永辉超级物种%' THEN '永辉超级物种'  -- 优先（特定）
WHEN channel_name_trim LIKE '%永辉%' THEN '永辉超市'              -- 后执行（通用）
```

---

### 冲突3：卜蜂莲花
```
Line 101: WHEN channel_name_trim LIKE '%卜蜂莲花%' THEN '卜蜂莲花'
Line 102: WHEN channel_name_trim LIKE '%卜蜂%' THEN '卜蜂莲花'
          ❌ 问题：Line 102 会先匹配包含 '%卜蜂%' 的数据，阻挡Line 101
```
**修复顺序**：
```sql
WHEN channel_name_trim LIKE '%卜蜂莲花%' THEN '卜蜂莲花'   -- 长匹配优先
WHEN channel_name_trim LIKE '%卜蜂%' THEN '卜蜂莲花'       -- 短匹配后
```

---

### 冲突4：世纪华联链式冲突
```
Line 119: WHEN channel_name_trim LIKE '%世纪华联-厦门%' THEN '世纪华联-厦门'
Line 120: WHEN channel_name_trim LIKE '%世纪华联超市%' THEN '世纪华联超市'
Line 129: WHEN channel_name_trim LIKE '%世纪华联%' THEN '世纪华联'
          ❌ 问题：Line 129 的通用规则会拦截 Line 119 和 Line 120
```
**正确顺序**（特定→通用）：
```sql
WHEN channel_name_trim LIKE '%上海世纪华联超市%' THEN '上海世纪华联超市'
WHEN channel_name_trim LIKE '%世纪华联-厦门%' THEN '世纪华联-厦门'
WHEN channel_name_trim LIKE '%世纪华联超市%' THEN '世纪华联超市'
-- ... 其他带地域前缀的 ...
WHEN channel_name_trim LIKE '%世纪华联%' THEN '世纪华联'  -- 最后
```

---

### 冲突5：中百超市
```
Line 155: WHEN channel_name_trim LIKE '%中百仓储%' THEN '中百'
Line 156: WHEN channel_name_trim LIKE '%中百超市%' THEN '中百'
          ❌ 问题：两条规则冲突，都映射到'中百'，虽然结果相同但维护性差
```

---

### 冲突6：T11
```
Line 163: WHEN channel_name_trim LIKE '%T11生鲜超市%' THEN 'T11'
Line 164: WHEN channel_name_trim LIKE '%T11%' THEN 'T11'
          ❌ 问题：Line 164 会阻挡 Line 163
```
**修复**：
```sql
WHEN channel_name_trim LIKE '%T11生鲜超市%' THEN 'T11'  -- 优先
WHEN channel_name_trim LIKE '%T11%' THEN 'T11'          -- 备用
```

---

### 冲突7：新天地超市
```
Line 169: WHEN channel_name_trim LIKE '%新天地超市%' THEN '新天地超市'
Line 170: WHEN channel_name_trim LIKE '%新天地%' THEN '新天地超市'
          ❌ 问题：Line 170 会阻挡 Line 169
```

---

### 冲突8：易捷/中石化 & 昆仑好客/中石油
```
Line 283: WHEN channel_name_trim LIKE '%易捷%' OR channel_name_trim LIKE '%中石化%' THEN '易捷便利店'
          Line 283 中：%易捷% 是主条件
          Line 284: WHEN channel_name_trim LIKE '%昆仑好客%' OR channel_name_trim LIKE '%中石油%' THEN '昆仑好客'

          ⚠️ 注意：'中石油昆仑好客' 包含 '%昆仑好客%'，会正确匹配 Line 284
                '中石化易捷' 包含 '%易捷%'，会正确匹配 Line 283
          ✅ 这组没问题（使用OR，两个条件都对）
```

---

### 冲突9：全家便利店
```
Line 227: WHEN channel_name_trim LIKE '%全家%' THEN '全家便利店'
          ⚠️ 风险：'全家便利店' 字面值包含 '全家'，但通常应该是安全的
```

---

## 🔴 第二部分：L1 层业态分类 CASE WHEN 中的冲突

### 冲突10-14：天虹超市、利群超市重复
```
Line 1013: WHEN a.standard_vender_name IN ('...',  '天虹超市', '...',  '利群超市', ...) THEN 'H&Super'
Line 1049-1050: 
  WHEN collect_vender_name_trim LIKE '%天虹%' THEN '天虹超市'
  WHEN collect_vender_name_trim LIKE '%利群%' THEN '利群超市'
  
Line 1106-1107（高频连锁部分 - 第二次出现）:
  WHEN collect_vender_name_trim LIKE '%天虹%' THEN '天虹超市'
  WHEN collect_vender_name_trim LIKE '%利群%' THEN '利群超市'
  
  ❌ 问题：这些规则在同一个CASE WHEN中出现了两次！
```

---

## 📋 冲突汇总表

| # | 位置 | 冲突类型 | 受影响规则 | 严重性 |
|---|------|--------|---------|------|
| 1 | CTE1, L80-85 | 长短匹配 | 苏果/华润苏果 | 🔴 高 |
| 2 | CTE1, L79,83 | 子→父 | 永辉系列 | 🔴 高 |
| 3 | CTE1, L101-102 | 长短匹配 | 卜蜂莲花 | 🔴 高 |
| 4 | CTE1, L119-129 | 链式冲突 | 世纪华联系 | 🔴 高 |
| 5 | CTE1, L155-156 | 双重定义 | 中百 | 🟡 中 |
| 6 | CTE1, L163-164 | 长短匹配 | T11 | 🔴 高 |
| 7 | CTE1, L169-170 | 长短匹配 | 新天地 | 🔴 高 |
| 8 | CTE1, L280-284 | OR逻辑 | 易捷/昆仑 | ✅ 无 |
| 9 | CTE1, L227 | 模糊匹配 | 全家 | 🟡 中 |
| 10-14 | L1, L1049-1107 | 重复规则 | 天虹/利群等 | 🟡 中 |

---

## 🔧 修复优先级建议

### 必须修复（影响结果正确性）
1. **冲突1** - 苏果/华润苏果（最常见的误匹配）
2. **冲突2** - 永辉系列（关系到品牌分类）
3. **冲突3** - 卜蜂莲花（影响销售数据归属）
4. **冲突4** - 世纪华联系列（大量门店受影响）
5. **冲突6** - T11（影响销售聚合）
6. **冲突7** - 新天地超市

### 应该修复（维护性）
7. **冲突10-14** - 去重复规则（减少代码冗余）

### 可以优化（降低误匹配风险）
8. 冲突5、9 - 完善匹配规则

---

## 📝 修复建议代码框架

```sql
-- 修复后的顺序示例（关键冲突部分）

-- =========== 永辉系列（特定→通用） ===========
WHEN channel_name_trim LIKE '%永辉超级物种%' THEN '永辉超级物种'  -- 最特定
WHEN channel_name_trim LIKE '%永辉%' THEN '永辉超市'              -- 通用

-- =========== 华润苏果（长→短） ===========
WHEN channel_name_trim LIKE '%华润苏果%' THEN '华润苏果'          -- 长匹配优先
WHEN channel_name_trim LIKE '%苏果%' THEN '华润苏果'              -- 短匹配后

-- =========== 卜蜂（长→短） ===========
WHEN channel_name_trim LIKE '%卜蜂莲花%' THEN '卜蜂莲花'          -- 长匹配优先
WHEN channel_name_trim LIKE '%卜蜂%' THEN '卜蜂莲花'              -- 短匹配后

-- =========== 世纪华联（从特定到通用） ===========
WHEN channel_name_trim LIKE '%上海世纪华联超市%' THEN '上海世纪华联超市'
WHEN channel_name_trim LIKE '%苏州精品世纪华联%' THEN '苏州精品世纪华联'
-- ... 其他带地域前缀的 ...
WHEN channel_name_trim LIKE '%世纪华联超市%' THEN '世纪华联超市'
WHEN channel_name_trim LIKE '%世纪华联%' THEN '世纪华联'          -- 最后的兜底

-- =========== T11（长→短） ===========
WHEN channel_name_trim LIKE '%T11生鲜超市%' THEN 'T11'             -- 长匹配优先
WHEN channel_name_trim LIKE '%T11%' THEN 'T11'                    -- 短匹配后

-- =========== 新天地（长→短） ===========
WHEN channel_name_trim LIKE '%新天地超市%' THEN '新天地超市'      -- 长匹配优先
WHEN channel_name_trim LIKE '%新天地%' THEN '新天地超市'          -- 短匹配后
```

---

## ✅ 检查清单

- [ ] 修复 7 个高优先级冲突
- [ ] 移除重复的规则（天虹、利群等）
- [ ] 验证世纪华联系列的匹配结果
- [ ] 增加单元测试（测试边界情况）
- [ ] 文档更新（记录优先级规则）

