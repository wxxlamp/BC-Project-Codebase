#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
清理脚本所在目录及其所有子目录中的 .git 和 .gitmodules
"""

import os
import shutil
from pathlib import Path

def clean_git_metadata(root_path: Path):
    deleted_count = 0

    # 遍历所有子目录（包括当前目录）
    for item in root_path.rglob('*'):
        if item.name == '.git':
            if item.is_dir():
                print(f"🗑️  删除 .git 目录: {item}")
                shutil.rmtree(item, ignore_errors=True)
                deleted_count += 1
            elif item.is_file():
                print(f"🗑️  删除 .git 文件: {item}")
                item.unlink(missing_ok=True)
                deleted_count += 1

        elif item.name == '.gitmodules' and item.is_file():
            print(f"🗑️  删除 .gitmodules 文件: {item}")
            item.unlink(missing_ok=True)
            deleted_count += 1

    # 特别检查根目录下的 .git 和 .gitmodules（rglob 不包含根目录本身）
    for name in ['.git', '.gitmodules']:
        root_item = root_path / name
        if root_item.exists():
            if root_item.is_dir():
                print(f"🗑️  删除根目录 .git: {root_item}")
                shutil.rmtree(root_item, ignore_errors=True)
                deleted_count += 1
            elif root_item.is_file():
                print(f"🗑️  删除根目录 .gitmodules: {root_item}")
                root_item.unlink(missing_ok=True)
                deleted_count += 1

    print(f"\n✅ 清理完成！共删除 {deleted_count} 个 Git 元数据项。")

if __name__ == "__main__":
    script_dir = Path(__file__).parent.resolve()
    print(f"🔍 开始清理目录: {script_dir}")
    clean_git_metadata(script_dir)