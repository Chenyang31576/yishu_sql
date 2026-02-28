# -*- coding: utf-8 -*-
"""
MaxCompute 查询工具函数
"""

import logging
from datetime import datetime
from typing import List, Dict, Tuple
from odps import ODPS

logger = logging.getLogger(__name__)


class MaxComputeConnector:
    """MaxCompute 连接管理"""
    
    def __init__(self, access_id: str, secret_access_key: str, project: str, endpoint: str):
        """
        初始化 MaxCompute 连接
        
        Args:
            access_id: 阿里云 AccessKey ID
            secret_access_key: 阿里云 Secret Access Key
            project: MaxCompute 项目名
            endpoint: 服务端点 URL
        """
        try:
            self.odps = ODPS(access_id, secret_access_key, project, endpoint=endpoint)
            logger.info(f'✓ MaxCompute 连接成功 - 项目: {project}')
        except Exception as e:
            logger.error(f'✗ MaxCompute 连接失败: {str(e)}')
            raise
    
    def execute_sql(self, sql: str, timeout: int = 3600) -> List[Dict]:
        """
        执行 SQL 查询并返回结果 - PyODPS 标准方法
        
        关键认知：
        - instance.open_reader() 的 reader 对象本身就支持列名信息
        - reader.schema 或 reader._schema 可以获取列信息
        - 直接迭代 reader 得到的 record 可以通过位置索引访问
        
        Args:
            sql: SQL 语句
            timeout: 超时时间（秒）
            
        Returns:
            结果集列表（字典格式）
        """
        try:
            logger.info(f'执行 SQL...')
            
            # 执行 SQL
            instance = self.odps.execute_sql(sql)
            
            # 等待完成
            instance.wait_for_completion(timeout=timeout)
            
            # 读取结果 - 从 Instance 打开读取器
            result = []
            with instance.open_reader() as reader:
                # reader 是一个 RecordReader 对象
                # 获取列信息 - 尝试多种属性名称
                col_names = None
                
                # 尝试从 reader 获取列名
                if hasattr(reader, 'schema'):
                    col_names = [col.name for col in reader.schema.columns]
                elif hasattr(reader, '_schema'):
                    col_names = [col.name for col in reader._schema.columns]
                else:
                    # 如果没有列名信息，从第一条记录推断
                    col_names = None
                
                # 迭代所有记录
                for record in reader:
                    # record 是一个 Record 或 tuple
                    if col_names:
                        # 如果有列名，转换为字典
                        result.append(dict(zip(col_names, record)))
                    else:
                        # 如果没有列名，用索引作为 key
                        result.append({f'col_{i}': v for i, v in enumerate(record)})
            
            logger.info(f'✓ 查询成功，返回 {len(result)} 行数据')
            return result
            
        except Exception as e:
            logger.error(f'✗ SQL 执行失败: {str(e)}')
            return []
    
    def get_table_row_count(self, table_name: str, partition_spec: str = None) -> int:
        """
        获取表的行数
        
        Args:
            table_name: 表名
            partition_spec: 分区规范，如 'pt=20240120'
            
        Returns:
            行数
        """
        try:
            sql = f'SELECT COUNT(*) as cnt FROM {table_name}'
            if partition_spec:
                sql += f' WHERE {partition_spec}'
            
            result = self.execute_sql(sql)
            count = result[0]['cnt'] if result else 0
            
            logger.info(f'表 {table_name} 行数: {count}')
            return count
            
        except Exception as e:
            logger.error(f'✗ 获取行数失败: {str(e)}')
            raise
    
    def compare_tables(self, table1: str, table2: str, partition_spec: str = None) -> Dict:
        """
        对比两个表的数据
        
        Args:
            table1: 原始表
            table2: 优化表
            partition_spec: 分区规范
            
        Returns:
            对比结果字典
        """
        try:
            logger.info(f'对比表: {table1} vs {table2}')
            
            # 获取行数
            count1 = self.get_table_row_count(table1, partition_spec)
            count2 = self.get_table_row_count(table2, partition_spec)
            
            # 获取字段列表
            t1 = self.odps.get_table(table1)
            columns = [col.name for col in t1.schema.columns]
            
            # 检查差异：在 table1 中但不在 table2 中
            sql_diff = f"""
            SELECT COUNT(*) as cnt
            FROM (
                SELECT {','.join(columns)} FROM {table1}
                EXCEPT
                SELECT {','.join(columns)} FROM {table2}
            ) t
            """
            if partition_spec:
                sql_diff = sql_diff.replace(f'FROM {table1}', f'FROM {table1} WHERE {partition_spec}')
            
            result_diff = self.execute_sql(sql_diff)
            diff_count = result_diff[0]['cnt'] if result_diff else 0
            
            result = {
                'table1': table1,
                'table2': table2,
                'row_count1': count1,
                'row_count2': count2,
                'row_count_match': count1 == count2,
                'diff_count': diff_count,
                'data_match': diff_count == 0,
                'timestamp': datetime.now().isoformat()
            }
            
            return result
            
        except Exception as e:
            logger.error(f'✗ 表对比失败: {str(e)}')
            raise
    
    def get_sample_data(self, table_name: str, limit: int = 100, partition_spec: str = None) -> List[Dict]:
        """
        获取表的样本数据
        
        Args:
            table_name: 表名
            limit: 限制行数
            partition_spec: 分区规范
            
        Returns:
            样本数据
        """
        try:
            sql = f'SELECT * FROM {table_name} LIMIT {limit}'
            if partition_spec:
                sql = f'SELECT * FROM {table_name} WHERE {partition_spec} LIMIT {limit}'
            
            result = self.execute_sql(sql)
            logger.info(f'获取 {table_name} 样本数据: {len(result)} 行')
            return result
            
        except Exception as e:
            logger.error(f'✗ 获取样本数据失败: {str(e)}')
            raise


def setup_logger(log_file: str, level: str = 'INFO'):
    """设置日志"""
    logger = logging.getLogger()
    logger.setLevel(level)
    
    # 文件处理器
    fh = logging.FileHandler(log_file, encoding='utf-8')
    fh.setLevel(level)
    
    # 控制台处理器
    ch = logging.StreamHandler()
    ch.setLevel(level)
    
    # 格式化
    formatter = logging.Formatter(
        '%(asctime)s - %(name)s - %(levelname)s - %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S'
    )
    fh.setFormatter(formatter)
    ch.setFormatter(formatter)
    
    logger.addHandler(fh)
    logger.addHandler(ch)
    
    return logger
