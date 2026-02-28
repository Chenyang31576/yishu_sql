#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""探索 PyODPS 的真实 API"""

from odps import ODPS

# 创建一个 ODPS 实例（使用虚拟凭证，不会真正连接）
try:
    odps = ODPS('test', 'test', 'test', 'http://test')
except:
    pass

print("=" * 60)
print("ODPS 对象的所有方法：")
print("=" * 60)

methods = [m for m in dir(odps) if not m.startswith('_')]
for m in sorted(methods):
    print(f"  {m}")

print("\n" + "=" * 60)
print("Instance 对象的可用方法（SQL执行后返回的对象）：")
print("=" * 60)

# 查看 Instance 类的方法
from odps.models.instance import Instance
instance_methods = [m for m in dir(Instance) if not m.startswith('_')]
print("可用的 Instance 方法：")
for m in sorted(instance_methods):
    print(f"  {m}")
