"""检查模块依赖是否符合三层架构规则。用法：python tools/check_deps.py（在 NingShen 根目录或任意位置运行）

规则：
- products 可以依赖任何模块；
- features/* 只能依赖 common/*，功能模块之间不能互相 import；
- common/data、common/uikit 只能依赖 common/core；common/core 不依赖任何模块；
- 每个模块 import 的包必须写在它自己的 oh-package.json5 里；
- 不允许用相对路径跨出本模块（../../ 到别的模块）。
发现问题时打印出来并以退出码 1 结束。
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

MODULES = {
  '@ns/core': 'common/core',
  '@ns/data': 'common/data',
  '@ns/uikit': 'common/uikit',
  '@ns/home': 'features/home',
  '@ns/focus': 'features/focus',
  '@ns/practice': 'features/practice',
  '@ns/report': 'features/report',
  '@ns/settings': 'features/settings',
  '@ns/shop': 'features/shop',
  '@ns/companion': 'features/companion',
  'entry': 'products/phone',
}
ALLOWED = {
  '@ns/core': set(),
  '@ns/data': {'@ns/core'},
  '@ns/uikit': {'@ns/core'},
  'entry': set(MODULES) - {'entry'},
}
for name in MODULES:
  if name.startswith('@ns/') and MODULES[name].startswith('features/'):
    ALLOWED[name] = {'@ns/core', '@ns/data', '@ns/uikit'}

IMPORT_RE = re.compile(r"""^\s*import\s+(?:[^'"]*\s+from\s+)?['"]([^'"]+)['"]""", re.M)


def declared_deps(mod_dir):
  path = os.path.join(ROOT, mod_dir, 'oh-package.json5')
  text = open(path, encoding='utf-8-sig').read()
  # oh-package.json5 written by us is plain JSON; strip // comments just in case
  text = re.sub(r'^\s*//.*$', '', text, flags=re.M)
  return set(json.loads(text).get('dependencies', {}).keys())


def main():
  problems = []
  for name, mod_dir in MODULES.items():
    base = os.path.join(ROOT, mod_dir)
    deps = declared_deps(mod_dir)
    for dirpath, _, files in os.walk(base):
      if os.sep + 'build' in dirpath or 'oh_modules' in dirpath:
        continue
      for f in files:
        if not f.endswith('.ets') or f == 'BuildProfile.ets':
          continue
        fp = os.path.join(dirpath, f)
        rel = os.path.relpath(fp, ROOT).replace(os.sep, '/')
        for spec in IMPORT_RE.findall(open(fp, encoding='utf-8-sig').read()):
          if spec.startswith('.'):
            target = os.path.normpath(os.path.join(dirpath, spec))
            if not target.startswith(os.path.normpath(base)):
              problems.append(f'{rel}: 相对路径跨出了本模块：{spec}')
            continue
          pkg = '/'.join(spec.split('/')[:2]) if spec.startswith('@ns/') else spec
          if pkg not in MODULES:
            continue  # 系统 Kit、@ohos.* 等
          if pkg == name:
            problems.append(f'{rel}: 不要通过包名引用自己所在的模块：{spec}')
          elif pkg not in ALLOWED[name]:
            problems.append(f'{rel}: {name} 不允许依赖 {pkg}')
          elif pkg not in deps:
            problems.append(f'{rel}: 用了 {pkg}，但 {mod_dir}/oh-package.json5 里没有声明')
  if problems:
    print('依赖检查未通过：')
    for p in problems:
      print('  - ' + p)
    sys.exit(1)
  print('依赖检查通过：%d 个模块' % len(MODULES))


if __name__ == '__main__':
  main()
