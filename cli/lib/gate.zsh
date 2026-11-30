# 门禁：远控适配层的边界、命令行自检，再构建全部产物、跑全部测试。dev check 直接跑，release ship 出包前也跑

# 远控适配层的边界（docs/remotes/README.md「防回潮」）：核心不认识任何一家远控，适配器只从登记处接进来，
# 测试目标和目录对得上，每家远控的目标、登记、契约驱动齐全。类型引用编译器会拦，这里管编译器拦不到的
check_remote_boundaries() {
  local registry=Sources/Snug/App/Remotes.swift drivers=Tests/RemoteContractTests/RemoteDriver.swift
  # 一条 import 语句的开头：前面只许有空白、属性（@testable、@preconcurrency）、访问级别；import struct 这类写法也算。
  # 只认行首，注释里、字符串里的 import 不算
  local import_stmt='^[[:space:]]*(@[[:alnum:]_]+(\([^)]*\))?[[:space:]]+)*((public|package|internal|private|fileprivate)[[:space:]]+)?import[[:space:]]+((typealias|struct|class|enum|protocol|let|var|func)[[:space:]]+)?'
  # 名字检查放过的写法（awk 正则，区分大小写，先剔掉再查名字）。撞上和远控无关的子串时加在这里，写明是谁：
  # UUID；com.todesktop 是 Cursor 的 bundle（ToDesktop 打包），和远控 ToDesk 无关
  local allowed='UUID|uuid|com[.]todesktop[.]'

  # Package.swift 交给 SwiftPM 自己解析，不按文本猜写法：每个目标一行「类型 名字 路径 依赖」
  local manifest line kind name tpath deps
  manifest="$(swift package dump-package)" || die "SwiftPM 读不了 Package.swift"
  local -A path_of deps_of
  local -a declared actual
  for line in ${(f)"$(print -r -- "$manifest" | python3 -I $CLI/tools/package_targets.py)"}; do
    read -r kind name tpath deps <<< "$line"
    path_of[$name]=$tpath
    deps_of[$name]=$deps
    [[ $kind == test ]] && declared+=("$tpath")
  done
  local -a core=(${path_of[SnugCore]} ${path_of[SnugSystem]} ${path_of[SnugCoreTests]})
  local -a outside=($core ${path_of[Snug]} ${path_of[SnugRelease]})
  (( ${#core} == 3 && ${#outside} == 5 )) || die "Package.swift 里找不到 SnugCore、SnugSystem、SnugCoreTests、Snug、SnugRelease 之一"

  # grep 没命中（退出码 1）算干净；出错（2：目录不在、正则写错）不能当成干净
  local hits
  scan() { grep "$@" || (( $? == 1 )) || die "边界检查的 grep 出错：grep $*"; }

  # 各家远控的名字取自 Sources/Remotes 下的目录名，接一家新的不用改这里
  local -a families=(Sources/Remotes/*(/N:t))
  local family
  for family in $families; do
    [[ $family =~ '^[A-Za-z]+$' ]] || die "适配器的目录名只用英文字母：Sources/Remotes/$family"
  done
  if (( ${#families} )); then
    # 界面名（身份里的 displayName）也查：和目录名不沾边的（连连控）只按目录名查不出
    local -a names=(${(u)families} ${(f)"$(scan -rhoE 'displayName: "[^"]+"' Sources/Remotes/*/Logic | sed -E 's/^displayName: "(.*)"$/\1/')"})
    names=(${(u)names})
    hits="$(scan -rHniE "${(j:|:)names}" $core | awk -v names="${(Lj:|:)names}" -v allowed="$allowed" \
      '{ s = $0; sub(/^[^:]+:[0-9]+:/, "", s); if (s ~ /^[[:space:]]*\/\//) next; gsub(allowed, "", s); if (tolower(s) ~ names) print }')"
    [[ -z "$hits" ]] || die "核心、系统层、核心测试的代码里出现了远控的名字（${(j:、:)names}，大小写都算；出处写在单独一行的注释里）：\n$hits"
  fi
  hits="$(scan -rHnE "${import_stmt}Remote[A-Z]" $outside | scan -v "^$registry:")"
  [[ -z "$hits" ]] || die "只有 $registry 能 import 适配器（核心测试只用假远控）：\n$hits"
  hits="$(scan -rHnE "$import_stmt" Sources/Remotes/*/Logic(N) /dev/null \
    | scan -vE "^[^:]+:[0-9]+:${import_stmt#^}(Foundation|SnugCore)(\.[[:alnum:]_.]+)?[[:space:]]*(//.*)?\$")"
  [[ -z "$hits" ]] || die "适配器的纯逻辑（Logic）只能 import Foundation 和 SnugCore：\n$hits"

  # 声明的测试目标和 Tests/ 下的目录一一对应：没声明的目录 SwiftPM 不报错，里面的测试悄悄不跑
  actual=(Tests/*(/N) Tests/Remotes/*(/N))
  declared=(${(o)declared})
  actual=(${(o)${actual:#Tests/Remotes}})
  [[ "${(j: :)declared}" == "${(j: :)actual}" ]] || die "测试目标和 Tests/ 下的目录对不上：声明的 ${(j:、:)declared}；目录 ${(j:、:)actual}"

  # 每家远控按 Sources/Remotes 下的目录找：三个目标、纯逻辑只依赖 SnugCore、登记、契约驱动。
  # 登记、驱动只认注释以外的部分：注释掉的登记不算登记
  local live_registry live_drivers
  live_registry="$(sed -E 's#//.*##' $registry)"
  live_drivers="$(sed -E 's#//.*##' $drivers)"
  for family in $families; do
    local dir=Sources/Remotes/$family
    [[ ${path_of[Remote$family]-} == "$dir/Logic" ]] || die "缺目标 Remote$family（path: \"$dir/Logic\"）"
    [[ ${path_of[Remote${family}System]-} == "$dir/System" ]] || die "缺目标 Remote${family}System（path: \"$dir/System\"）"
    [[ ${path_of[Remote${family}Tests]-} == "Tests/Remotes/$family" ]] || die "缺测试目标 Remote${family}Tests（path: \"Tests/Remotes/$family\"）"
    [[ ${deps_of[Remote$family]} == SnugCore ]] || die "Remote$family 只能依赖 SnugCore（现在：${deps_of[Remote$family]}）"
    [[ ",${deps_of[RemoteContractTests]-}," == *",Remote$family,"* ]] || die "契约测试目标没依赖 Remote$family"
    print -r -- "$live_registry" | grep -qE "${import_stmt}Remote${family}System[[:space:]]*(//.*)?\$" \
      && print -r -- "$live_registry" | grep -q "${family}RemoteAdapter\.self" \
      || die "Remote$family 没在 $registry 登记（import Remote${family}System，all 里加 ${family}RemoteAdapter.self）"
    [[ -f Tests/RemoteContractTests/Drivers/${family}Driver.swift ]] || die "缺契约驱动 Tests/RemoteContractTests/Drivers/${family}Driver.swift"
    print -r -- "$live_drivers" | grep -q "${family}Driver()" || die "${family}Driver 没放进契约测试的 drivers（$drivers）"
  done
  # 反过来：叫 Remote… 的目标都得在 Sources/Remotes、Tests/Remotes 下（契约测试除外）
  for name in ${(k)path_of}; do
    [[ $name == Remote* && $name != RemoteContractTests ]] || continue
    [[ ${path_of[$name]} == Sources/Remotes/*/(Logic|System) || ${path_of[$name]} == Tests/Remotes/* ]] \
      || die "$name 不在 Sources/Remotes、Tests/Remotes 下（${path_of[$name]}）"
  done
}

# 命令行自己：每个 zsh 文件语法对；入口、每个分组、实验台的帮助都打得出来；不认识的分组、命令以非零退出。
# 分组按 cli/commands 下的文件找，加了文件没在入口登记会在这里报出来
check_cli() {
  local file group
  for file in snug $CLI/**/*.zsh; do zsh -n $file || die "命令行有语法错：$file"; done
  # 模块是在函数里加载的（use、group_main），readonly 在函数里定义的是局部变量，函数一返回就没了：模块里一律用 typeset -g
  local hits; hits="$(grep -nE '^[[:space:]]*(readonly|local|typeset)[[:space:]]' $CLI/**/*.zsh | grep -vE '^[^:]+:[0-9]+:[[:space:]]|typeset -g' || true)"
  [[ -z $hits ]] || die "cli/ 下的模块在顶层定义变量要用 typeset -g（readonly 在函数里加载时是局部变量）：\n$hits"
  ./snug help >/dev/null || die "snug help 打不出来"
  for group in $CLI/commands/*.zsh(:t:r); do
    ./snug $group help >/dev/null || die "snug $group help 打不出来（入口的 GROUP_SUMMARY 里登记了吗）"
    ! ./snug $group no-such-command >/dev/null 2>&1 || die "snug $group 遇到不认识的命令没有报错"
  done
  ./snug dev lab help >/dev/null || die "snug dev lab help 打不出来"
  ! ./snug no-such-group >/dev/null 2>&1 || die "snug 遇到不认识的分组没有报错"
}

run_gate() {
  step "远控适配层的边界"
  check_remote_boundaries
  step "命令行自检"
  check_cli
  step "swift build（全部产物）"
  swift build
  step "swift test"
  swift test
  step "命令行小程序的 Python 单测"
  python3 -B -m unittest discover -s $CLI/tools -p 'test_*.py'
  print -- "✅ check 通过"
}
