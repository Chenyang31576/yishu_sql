# -*- coding: utf-8 -*-
"""
主配置加载器 - 从 config.json 读取所有配置

配置来源优先级：
1. config.json（敏感信息和表名）
2. 环境变量（可选的覆盖）
3. 默认值
"""

import json
import os
import logging
from pathlib import Path

# ==================== 配置文件路径 ====================

CONFIG_DIR = Path(__file__).parent
CONFIG_FILE = CONFIG_DIR / 'config.json'
CONFIG_TEMPLATE_FILE = CONFIG_DIR / 'config_template.json'

# ==================== 加载配置 ====================

def load_config():
    """加载 JSON 配置文件"""
    
    # 检查配置文件是否存在
    if not CONFIG_FILE.exists():
        error_msg = f"""
╔═══════════════════════════════════════════════════════════════╗
║  ❌ 错误：找不到配置文件                                       ║
╠═══════════════════════════════════════════════════════════════╣
║                                                               ║
║  请按以下步骤操作：                                            ║
║                                                               ║
║  1️⃣  复制配置模板:                                            ║
║     cp config_template.json config.json                      ║
║                                                               ║
║  2️⃣  编辑 config.json，填入你的信息:                         ║
║     - access_id: 你的阿里云 AccessKey ID                    ║
║     - secret_access_key: 你的阿里云 Secret                  ║
║     - project: MaxCompute 项目名                             ║
║     - end_point: 服务端点                                     ║
║     - original_table: 原始表名                                ║
║     - optimized_table: 优化表名                               ║
║     - partition_spec: 分区规范 (可选)                         ║
║                                                               ║
║  3️⃣  确保 config.json 已添加到 .gitignore                    ║
║                                                               ║
║  4️⃣  重新运行脚本                                             ║
║                                                               ║
╚═══════════════════════════════════════════════════════════════╝
"""
        print(error_msg)
        raise FileNotFoundError(f'配置文件不存在: {CONFIG_FILE}')
    
    # 读取 JSON 配置
    try:
        with open(CONFIG_FILE, 'r', encoding='utf-8') as f:
            config = json.load(f)
        print(f'✓ 配置文件加载成功: {CONFIG_FILE}')
        return config
    except json.JSONDecodeError as e:
        raise ValueError(f'配置文件格式错误: {str(e)}')
    except Exception as e:
        raise Exception(f'读取配置文件失败: {str(e)}')

# 加载配置
try:
    _config = load_config()
except (FileNotFoundError, ValueError, Exception) as e:
    print(str(e))
    raise

# ==================== MaxCompute 连接配置 ====================

ODPS_CONFIG = {
    'access_id': os.getenv('ODPS_ACCESS_ID', _config['odps']['access_id']),
    'secret_access_key': os.getenv('ODPS_SECRET_ACCESS_KEY', _config['odps']['secret_access_key']),
    'project': os.getenv('ODPS_PROJECT', _config['odps']['project']),
    'end_point': os.getenv('ODPS_ENDPOINT', _config['odps']['endpoint']),
}

# ==================== 表配置 ====================

ORIGINAL_TABLE = _config['tables']['original_table']
ORIGINAL_PROJECT = _config['tables'].get('original_project', _config['odps']['project'])

OPTIMIZED_TABLE = _config['tables']['optimized_table']
OPTIMIZED_PROJECT = _config['tables'].get('optimized_project', _config['odps']['project'])

PARTITION_SPEC = _config['tables']['partition_spec']

# ==================== 验数参数 ====================

SAMPLE_RATIO = _config['validation']['sample_ratio']
SAMPLE_LIMIT = _config['validation']['sample_limit']
QUERY_TIMEOUT = _config['validation']['query_timeout']

TOLERANCE = _config['validation']['tolerance']

# ==================== 日志配置 ====================

REPORT_DIR = CONFIG_DIR / 'reports'
REPORT_DIR.mkdir(exist_ok=True)

LOG_DIR = CONFIG_DIR / 'logs'
LOG_DIR.mkdir(exist_ok=True)

LOG_CONFIG = {
    'level': _config['logging']['level'],
    'format': _config['logging']['format'],
    'file': LOG_DIR / 'validation.log'
}
