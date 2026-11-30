# 把 `swift package dump-package` 的 JSON（从标准输入读）摊成每个目标一行「类型 名字 路径 依赖」，给门禁的边界检查用
# （只由 cli/lib/gate.zsh 调；只用标准库）。没写 path 的目标按 SwiftPM 的默认位置补：测试在 Tests/<名字>，其余在 Sources/<名字>；
# 依赖用逗号连起来，没有依赖写 -
import json
import sys

for target in json.load(sys.stdin)["targets"]:
    deps = [next(iter(dep.values()))[0] for dep in target["dependencies"]]
    path = target.get("path") or ("Tests/" if target["type"] == "test" else "Sources/") + target["name"]
    print(target["type"], target["name"], path, ",".join(deps) or "-")
