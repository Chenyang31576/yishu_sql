# 数据验证脚本使用指南

## 目录结构
```
validation/
├── config.json                   # ⚠️  实际配置（.gitignore中，不提交）
├── config_template.json          # 📋 配置模板（示例，可参考）
├── config.py                     # ⚙️  配置加载器
├── query_utils.py                # 🔧 MaxCompute 查询工具
├── validate_data.py              # ✅ 验证主脚本
├── requirements.txt              # 📦 Python 依赖
├── .gitignore                    # 🔐 Git 忽略配置
├── reports/                      # 📄 验证报告输出目录
└── logs/                         # 📝 日志文件目录
```

---

## 快速开始

### 1️⃣ 复制配置模板
```bash
cd validation
cp config_template.json config.json
```

### 2️⃣ 编辑 config.json，填入你的 MaxCompute 信息
在 `config.json` 中填入：
- `access_id`: 你的阿里云 AccessKey ID
- `secret_access_key`: 你的阿里云 Secret  
- `project`: MaxCompute 项目名
- `end_point`: 服务端点
- `original_table`: 原始表名（优化前）
- `optimized_table`: 优化表名（优化后）
- `partition_spec`: 分区规范（如有分区，如 `pt=20240120`）

⚠️  **重要**：`config.json` 已在 `.gitignore` 中，不会被提交到代码库

### 3️⃣ 安装依赖
```bash
pip install -r requirements.txt
```

### 3. 运行验证
```bash
# 使用默认配置（config.py 中的表名）
python validate_data.py

# 或指定自定义表名
python validate_data.py --original original_table_name --optimized optimized_table_name
```

### 4. 查看结果
- 控制台输出：实时验证进度
- 日志文件：`logs/validation.log`
- 验证报告：`reports/validation_report_*.json`

---

## 验证逻辑说明

### 【检查1】行数对比
**目的**：确保两个版本的数据行数相同

```sql
SELECT COUNT(*) FROM original_table
SELECT COUNT(*) FROM optimized_table
```

**通过条件**：行数完全相同

---

### 【检查2】数据一致性（★ 最重要）
**目的**：验证两个表的数据集合完全相同

**实现方式**：使用 SQL EXCEPT 集合操作
```sql
-- 检查原始表中是否有优化表中不存在的数据
SELECT * FROM original_table
EXCEPT
SELECT * FROM optimized_table
```

**通过条件**：EXCEPT 结果为 0 行（即两表完全一致）

**业务含义**：
- 这是最严格的验证
- 确保没有遗漏任何数据
- 确保没有额外的数据

---

### 【检查3】关键列完整性
**目的**：检查关键字段中是否有 NULL 值

**验证字段**：
- employee_id（员工ID）
- store_id（门店ID）  
- level（员工层级）

**通过条件**：两个表中相同字段的 NULL 值个数一致

---

### 【检查4】聚合指标
**目的**：验证关键的业务指标是否一致

**验证指标**：
- 去重员工数
- 去重门店数
- 平均每个员工的门店数

**通过条件**：所有指标完全相同

---

### 【检查5】样本数据
**目的**：快速抽样对比，确保字段数据一致

**验证方式**：随机抽取 100 行数据对比

**通过条件**：样本行数一致

---

## 验证报告解读

报告示例 (`reports/validation_report_*.json`)：

```json
{
  "timestamp": "2024-01-20T15:30:45.123456",
  "original_table": "dim_shining_employee_store_relation_full_d",
  "optimized_table": "dim_shining_employee_store_relation_full_d_optimized",
  "checks": {
    "row_count": {
      "passed": true,
      "original_count": 1000000,
      "optimized_count": 1000000,
      "diff": 0,
      "status": "✓ 通过"
    },
    "data_consistency": {
      "passed": true,
      "diff_count": 0,
      "status": "✓ 通过",
      "note": "优化前后数据完全相同"
    },
    ...
  },
  "overall_passed": true,
  "summary": {
    "total_checks": 5,
    "passed_checks": 5,
    "status": "✓ 全部通过"
  }
}
```

---

## 常见问题

### Q: AccessKey 在哪里获取？
A: 
1. 登录阿里云控制台
2. 进入 DataWorks
3. 项目设置 → 数据源 → ODPS 
4. 查看连接信息中的 AccessKey

### Q: 验证失败怎么办？
A: 
1. 检查日志文件 `logs/validation.log` 找出具体失败点
2. 查看报告中的 diff_count 了解差异数据量
3. 运行以下 SQL 查找差异数据：

```sql
-- 找出在原始表中但不在优化表中的数据
SELECT * FROM original_table
EXCEPT
SELECT * FROM optimized_table
LIMIT 100;

-- 反向对比
SELECT * FROM optimized_table
EXCEPT
SELECT * FROM original_table
LIMIT 100;
```

### Q: 如何加速大表的验证？
A: 修改 `config.py` 中的采样比例：

```python
SAMPLE_RATIO = 0.1  # 只验证 10% 的数据
```

### Q: 超时怎么办？
A: 修改 `query_utils.py` 中的超时时间：

```python
instance.wait_for_completion(timeout=7200)  # 改为 2 小时
```

---

## 所有者
数据优化团队
