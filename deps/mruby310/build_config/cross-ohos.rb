# build_configs/cross-ohos.rb
MRuby::CrossBuild.new("cross-ohos") do |conf|
  # ============================================================
  # 设置构建输出目录
  # ============================================================
  
  # 优先使用环境变量，否则使用默认值
  conf.build_dir = ENV['MRUBY_BUILD_DIR'] || "build/ohos"

  # ============================================================
  # 工具链配置 - 通过环境变量从 CMake 传递
  # ============================================================

  # 获取 CMake 传入的三元组，默认 arm64
  target_triple = ENV['OHOS_TRIPLE'] || 'aarch64-linux-ohos'

  # 获取鸿蒙 NDK 路径
  ohos_ndk = ENV['OHOS_NDK'] || '/path/to/ohos-sdk/native'
  ohos_ndk = ohos_ndk.gsub('\\', '/')

  # 工具链前缀
  toolchain_prefix = ENV['OHOS_TOOLCHAIN_PREFIX'] || 'llvm'

  if toolchain_prefix == 'llvm'
    # 使用 LLVM/Clang (鸿蒙官方推荐)
    clang_path = "#{ohos_ndk}/native/llvm/bin/clang"
    clangpp_path = "#{ohos_ndk}/native/llvm/bin/clang++"
    ar_path = "#{ohos_ndk}/native/llvm/bin/llvm-ar"

    conf.cc.command = clang_path
    conf.cxx.command = clangpp_path
    conf.linker.command = clangpp_path
    conf.archiver.command = ar_path

    # Clang 目标三元组
    conf.cc.flags << "--target=#{target_triple}"
    conf.cxx.flags << "--target=#{target_triple}"
    conf.linker.flags << "--target=#{target_triple}"

    # 系统根目录
    sysroot = "#{ohos_ndk}/native/sysroot"
    conf.cc.flags << "--sysroot=#{sysroot}"
    conf.cxx.flags << "--sysroot=#{sysroot}"
    conf.linker.flags << "--sysroot=#{sysroot}"
	
	# 🔧 添加：定义 PATH_MAX（如果 sysroot 中没有 limits.h）
	conf.cc.flags << "-DPATH_MAX=4096"
    conf.cxx.flags << "-DPATH_MAX=4096"

    # 🔧 添加：禁用 realpath 警告（或者定义 _POSIX_C_SOURCE）
    # 鸿蒙可能不支持 realpath，但 mruby-io 需要它
    conf.cc.flags << "-D_POSIX_C_SOURCE=200809L"
    conf.cxx.flags << "-D_POSIX_C_SOURCE=200809L"

    # 🔧 添加：允许使用 POSIX 函数
    conf.cc.flags << "-D_GNU_SOURCE"
    conf.cxx.flags << "-D_GNU_SOURCE"
  end

  # ============================================================
  # 编译选项
  # ============================================================

  # 启用 C11 标准
  conf.cc.flags << "-std=c11"
  conf.cxx.flags << "-std=c++14"

  # 优化选项
  conf.cc.flags << "-Os"  # 体积优化，鸿蒙设备存储有限
  conf.cc.flags << "-ffunction-sections"
  conf.cc.flags << "-fdata-sections"
  conf.linker.flags << "-Wl,--gc-sections"

  # 位置无关代码 (鸿蒙共享库需要)
  conf.cc.flags << "-fPIC"
  conf.cxx.flags << "-fPIC"
  conf.linker.flags << "-fPIC"

  # 调试信息 (可选)
  if ENV['DEBUG'] == 'true'
    conf.cc.flags << "-g"
    conf.cxx.flags << "-g"
  end

  # ============================================================
  # 特性配置
  # ============================================================

  # 使用默认 gembox
  conf.gembox "default"

  # 禁用不需要的功能以减小体积
  #conf.disable_cxx_exception     # 禁用 C++ 异常 (如果在 C++ 中使用)
  #conf.disable_cxx_exception     # 这行是示例，实际 mruby 的 API 可能不同
  # 注意：mruby 的 API 可能需要检查，以上为示意

  # 启用浮点数支持 (如果不需要可以禁用)
  #conf.enable_float

  # ============================================================
  # 输出配置
  # ============================================================

  # 静态库名称
  # conf.build_libmruby_static

  # 生成 MRB_API 头文件
  # conf.enable_debug  # 如果需要调试符号

  puts "=========================================="
  puts "  MRuby Cross Build: cross-ohos"
  puts "  Target: #{target_triple}"
  puts "  Toolchain: #{toolchain_prefix}"
  puts "  NDK: #{ohos_ndk}"
  puts "=========================================="
end
