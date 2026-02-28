# -*- coding: utf-8 -*-
"""
通用数据验证框架 - 合并版本
验证优化前后数据一致性

用法: python validate_all.py
"""

import json
import logging
import argparse
from datetime import datetime
from pathlib import Path
from odps import ODPS

# ==================== 配置加载 ====================

CONFIG_DIR = Path(__file__).parent
CONFIG_FILE = CONFIG_DIR / 'config.json'
REPORT_DIR = CONFIG_DIR / 'reports'
REPORT_DIR.mkdir(exist_ok=True)

def load_config():
    """加载配置文件"""
    if not CONFIG_FILE.exists():
        raise FileNotFoundError(f'找不到配置文件: {CONFIG_FILE}')
    
    with open(CONFIG_FILE, 'r', encoding='utf-8') as f:
        return json.load(f)

_config = load_config()

ODPS_CONFIG = _config['odps']
ORIGINAL_TABLE = _config['tables']['original_table']
ORIGINAL_PROJECT = _config['tables'].get('original_project', ODPS_CONFIG['project'])
OPTIMIZED_TABLE = _config['tables']['optimized_table']
OPTIMIZED_PROJECT = _config['tables'].get('optimized_project', ODPS_CONFIG['project'])
PARTITION_SPEC = _config['tables']['partition_spec']

# ==================== 日志设置 ====================

def setup_logger():
    """设置日志"""
    logger = logging.getLogger()
    logger.setLevel(logging.INFO)
    
    # 控制台处理器
    ch = logging.StreamHandler()
    ch.setLevel(logging.INFO)
    
    formatter = logging.Formatter('%(asctime)s - %(levelname)s - %(message)s', 
                                  datefmt='%Y-%m-%d %H:%M:%S')
    ch.setFormatter(formatter)
    logger.addHandler(ch)
    
    return logger

logger = setup_logger()

# ==================== MaxCompute 连接 ====================

class MaxComputeConnector:
    """MaxCompute 连接管理"""
    
    def __init__(self, access_id: str, secret_access_key: str, project: str, endpoint: str):
        """初始化 MaxCompute 连接"""
        try:
            self.odps = ODPS(access_id, secret_access_key, project, endpoint=endpoint)
            logger.info(f'✓ MaxCompute 连接成功 - 项目: {project}')
        except Exception as e:
            logger.error(f'✗ MaxCompute 连接失败: {str(e)}')
            raise
    
    def execute_sql(self, sql: str, timeout: int = 3600):
        """执行 SQL 查询"""
        try:
            instance = self.odps.execute_sql(sql)
            instance.wait_for_completion(timeout=timeout)
            return instance
        except Exception as e:
            logger.error(f'✗ SQL 执行失败: {str(e)}')
            raise

# ==================== 数据验证器 ====================

class DataValidator:
    """通用数据验证器"""
    
    def __init__(self, original_table: str, optimized_table: str, 
                 original_project: str = None, optimized_project: str = None):
        """初始化验证器"""
        self.original_table = original_table
        self.optimized_table = optimized_table
        self.original_project = original_project or ORIGINAL_PROJECT
        self.optimized_project = optimized_project or OPTIMIZED_PROJECT
        
        # 初始化连接
        try:
            self.connector = MaxComputeConnector(
                access_id=ODPS_CONFIG['access_id'],
                secret_access_key=ODPS_CONFIG['secret_access_key'],
                project=ODPS_CONFIG['project'],
                endpoint=ODPS_CONFIG['endpoint']
            )
        except Exception as e:
            logger.error(f'连接失败: {str(e)}')
            raise
        
        # 如果原始表在不同项目，创建额外连接
        self.original_connector = self.connector
        if self.original_project != ODPS_CONFIG['project']:
            try:
                self.original_connector = MaxComputeConnector(
                    access_id=ODPS_CONFIG['access_id'],
                    secret_access_key=ODPS_CONFIG['secret_access_key'],
                    project=self.original_project,
                    endpoint=ODPS_CONFIG['endpoint']
                )
            except Exception as e:
                logger.error(f'连接原始表项目失败: {str(e)}')
                raise
        
        # 如果优化表在不同项目，创建额外连接
        self.optimized_connector = self.connector
        if self.optimized_project != ODPS_CONFIG['project']:
            try:
                self.optimized_connector = MaxComputeConnector(
                    access_id=ODPS_CONFIG['access_id'],
                    secret_access_key=ODPS_CONFIG['secret_access_key'],
                    project=self.optimized_project,
                    endpoint=ODPS_CONFIG['endpoint']
                )
            except Exception as e:
                logger.error(f'连接优化表项目失败: {str(e)}')
                raise
        
        self.validation_result = {
            'timestamp': datetime.now().isoformat(),
            'original_table': f'{self.original_project}.{original_table}',
            'optimized_table': f'{self.optimized_project}.{optimized_table}',
            'checks': {},
            'overall_passed': True
        }
    
    def check_1_row_count(self) -> bool:
        """【检查1】行数对比"""
        logger.info('【检查1】行数对比...')
        
        try:
            sql_orig = f"SELECT COUNT(*) as cnt FROM {self.original_table}"
            sql_opt = f"SELECT COUNT(*) as cnt FROM {self.optimized_table}"
            
            if PARTITION_SPEC:
                sql_orig += f" WHERE {PARTITION_SPEC}"
                sql_opt += f" WHERE {PARTITION_SPEC}"
            
            instance_orig = self.original_connector.execute_sql(sql_orig)
            instance_opt = self.optimized_connector.execute_sql(sql_opt)
            
            # 读取结果
            count_orig = 0
            with instance_orig.open_reader() as reader:
                for record in reader:
                    count_orig = record[0]
                    break
            
            count_opt = 0
            with instance_opt.open_reader() as reader:
                for record in reader:
                    count_opt = record[0]
                    break
            
            passed = count_orig == count_opt
            
            check_result = {
                'check': '行数对比',
                'passed': passed,
                'original_count': count_orig,
                'optimized_count': count_opt,
                'diff': abs(count_orig - count_opt),
                'status': '✓ 通过' if passed else '✗ 失败'
            }
            
            self.validation_result['checks']['1_row_count'] = check_result
            
            logger.info(f"{check_result['status']} - 原始: {count_orig}, 优化: {count_opt}")
            return passed
            
        except Exception as e:
            logger.error(f'行数检查失败: {str(e)}')
            return False
    
    def check_2_schema_consistency(self) -> bool:
        """【检查2】行列一致性"""
        logger.info('【检查2】行列一致性检查...')
        
        try:
            orig_table = self.original_connector.odps.get_table(self.original_table)
            opt_table = self.optimized_connector.odps.get_table(self.optimized_table)
            
            orig_schema = [(col.name, str(col.type)) for col in orig_table.schema.columns]
            opt_schema = [(col.name, str(col.type)) for col in opt_table.schema.columns]
            
            schema_match = orig_schema == opt_schema
            
            check_result = {
                'check': '行列一致性',
                'passed': schema_match,
                'original_schema': orig_schema,
                'optimized_schema': opt_schema,
                'status': '✓ 通过' if schema_match else '✗ 失败'
            }
            
            self.validation_result['checks']['2_schema'] = check_result
            
            logger.info(f"{check_result['status']} - 字段数: 原始 {len(orig_schema)}, 优化 {len(opt_schema)}")
            return schema_match
            
        except Exception as e:
            logger.error(f'字段一致性检查失败: {str(e)}')
            return False
    
    def check_3_distinct_values(self) -> bool:
        """【检查3】字段去重值一致性"""
        logger.info('【检查3】字段去重值一致性检查...')
        
        try:
            orig_table = self.original_connector.odps.get_table(self.original_table)
            columns = [col.name for col in orig_table.schema.columns]
            
            distinct_checks = []
            all_passed = True
            
            for col in columns:
                try:
                    sql_orig = f"SELECT COUNT(DISTINCT {col}) as cnt FROM {self.original_table}"
                    sql_opt = f"SELECT COUNT(DISTINCT {col}) as cnt FROM {self.optimized_table}"
                    
                    if PARTITION_SPEC:
                        sql_orig += f" WHERE {PARTITION_SPEC}"
                        sql_opt += f" WHERE {PARTITION_SPEC}"
                    
                    instance_orig = self.original_connector.execute_sql(sql_orig)
                    instance_opt = self.optimized_connector.execute_sql(sql_opt)
                    
                    # 读取结果
                    count_orig = 0
                    with instance_orig.open_reader() as reader:
                        for record in reader:
                            count_orig = record[0]
                            break
                    
                    count_opt = 0
                    with instance_opt.open_reader() as reader:
                        for record in reader:
                            count_opt = record[0]
                            break
                    
                    col_match = count_orig == count_opt
                    distinct_checks.append({
                        'column': col,
                        'original_distinct': count_orig,
                        'optimized_distinct': count_opt,
                        'match': col_match
                    })
                    
                    if not col_match:
                        all_passed = False
                    
                except Exception as col_e:
                    logger.warning(f'字段 {col} 检查失败: {str(col_e)}')
                    all_passed = False
            
            check_result = {
                'check': '字段去重值一致性',
                'passed': all_passed,
                'distinct_details': distinct_checks,
                'status': '✓ 通过' if all_passed else '✗ 失败'
            }
            
            self.validation_result['checks']['3_distinct'] = check_result
            
            logger.info(f"{check_result['status']} - 检查了 {len(columns)} 个字段的去重值")
            return all_passed
            
        except Exception as e:
            logger.error(f'字段去重值检查失败: {str(e)}')
            return False
    
    def check_4_full_comparison(self) -> bool:
        """【检查4】全量比对"""
        logger.info('【检查4】全量比对（EXCEPT）...')
        
        try:
            orig_table = self.original_connector.odps.get_table(self.original_table)
            columns = [col.name for col in orig_table.schema.columns]
            col_str = ','.join(columns)
            
            sql_except = f"""
            SELECT COUNT(*) as cnt FROM (
                SELECT {col_str} FROM {self.original_table}
                EXCEPT
                SELECT {col_str} FROM {self.optimized_table}
            ) t
            """
            
            if PARTITION_SPEC:
                sql_except = sql_except.replace(
                    f'FROM {self.original_table}',
                    f'FROM {self.original_table} WHERE {PARTITION_SPEC}'
                ).replace(
                    f'FROM {self.optimized_table}',
                    f'FROM {self.optimized_table} WHERE {PARTITION_SPEC}'
                )
            
            instance = self.original_connector.execute_sql(sql_except)
            
            # 读取结果
            diff_count = 0
            with instance.open_reader() as reader:
                for record in reader:
                    diff_count = record[0]
                    break
            
            passed = diff_count == 0
            
            check_result = {
                'check': '全量比对',
                'passed': passed,
                'diff_count': diff_count,
                'status': '✓ 通过' if passed else '✗ 失败',
                'note': '两表数据完全一致' if passed else f'发现 {diff_count} 行差异'
            }
            
            self.validation_result['checks']['4_full_compare'] = check_result
            
            logger.info(f"{check_result['status']} - {check_result['note']}")
            return passed
            
        except Exception as e:
            logger.error(f'全量比对失败: {str(e)}')
            return False
    
    def run_all_checks(self) -> dict:
        """执行所有验证检查"""
        logger.info('=' * 60)
        logger.info('开始执行数据验证...')
        logger.info('=' * 60)
        
        checks = [
            self.check_1_row_count,
            self.check_2_schema_consistency,
            self.check_3_distinct_values,
            self.check_4_full_comparison,
        ]
        
        results = []
        for idx, check in enumerate(checks, 1):
            try:
                result = check()
                results.append(result)
            except Exception as e:
                logger.error(f'检查执行失败: {str(e)}')
                results.append(False)
        
        # 计算结果
        all_passed = all(results)
        self.validation_result['overall_passed'] = all_passed
        self.validation_result['total_checks'] = len(results)
        self.validation_result['passed_checks'] = sum(1 for r in results if r)
        
        logger.info('=' * 60)
        status_msg = '✓ 全部通过' if all_passed else '✗ 存在失败'
        logger.info(f'验证完成！总体结果: {status_msg}')
        logger.info(f'通过检查: {self.validation_result["passed_checks"]}/{len(checks)}')
        logger.info('=' * 60)
        
        return self.validation_result
    
    def save_report(self, output_file: str = None) -> str:
        """保存验证报告"""
        if not output_file:
            timestamp = datetime.now().strftime('%Y%m%d_%H%M%S')
            output_file = REPORT_DIR / f'validation_report_{timestamp}.json'
        else:
            output_file = Path(output_file)
        
        try:
            with open(output_file, 'w', encoding='utf-8') as f:
                json.dump(self.validation_result, f, indent=2, ensure_ascii=False)
            
            logger.info(f'✓ 验证报告已保存: {output_file}')
            return str(output_file)
            
        except Exception as e:
            logger.error(f'保存报告失败: {str(e)}')
            return None


def main():
    """主函数"""
    parser = argparse.ArgumentParser(description='验证优化前后数据一致性')
    parser.add_argument('--original', default=ORIGINAL_TABLE, help='原始表名')
    parser.add_argument('--optimized', default=OPTIMIZED_TABLE, help='优化表名')
    
    args = parser.parse_args()
    
    try:
        validator = DataValidator(args.original, args.optimized)
        result = validator.run_all_checks()
        report_file = validator.save_report()
        
        logger.info('=' * 60)
        if result['overall_passed']:
            logger.info('✓ 验证成功！优化前后数据完全一致')
        else:
            logger.info('✗ 验证失败！存在数据差异，请检查报告')
            logger.info(f'通过检查: {result["passed_checks"]}/{result["total_checks"]}')
        logger.info(f'报告: {report_file}')
        logger.info('=' * 60)
        
        return 0 if result['overall_passed'] else 1
        
    except Exception as e:
        logger.error(f'验证过程出错: {str(e)}')
        return 1


if __name__ == '__main__':
    exit(main())
