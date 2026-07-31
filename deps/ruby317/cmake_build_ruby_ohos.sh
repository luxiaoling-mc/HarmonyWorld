#!/bin/bash
# ============================================================
# CRuby 交叉编译脚本 - 使用 linux-gnu 绕过 config.sub 检查
# ============================================================

export RUBY_SOURCE_DIR="$(pwd)"
export RUBY_BUILD_DIR="$RUBY_SOURCE_DIR/build/$OHOS_ARCH/build_ohos"
export RUBY_INSTALL_DIR="$RUBY_SOURCE_DIR/build/$OHOS_ARCH/install_ohos"
export OHOS_NDK="/c/D/command-line-tools/sdk/default/openharmony/native"

# 🔧 （记得修补config.sub 让其能识别ohos）
export BUILD_TRIPLE="x86_64-pc-linux-gnu"
if [ -z "$OHOS_ARCH" ]; then
    export OHOS_ARCH="arm64-v8a"
fi
case "$OHOS_ARCH" in
    "arm64-v8a")
        export HOST_TRIPLE="aarch64-linux-ohos"
        export TARGET_TRIPLE="aarch64-linux-ohos"
        ;;
    "armeabi-v7a")
        export HOST_TRIPLE="arm-linux-ohos"
        export TARGET_TRIPLE="arm-linux-ohos"
        ;;
    "x86_64")
        export HOST_TRIPLE="x86_64-linux-ohos"
        export TARGET_TRIPLE="x86_64-linux-ohos"
        ;;
    *)
        echo "❌ Unsupported architecture: $OHOS_ARCH"
        exit 1
        ;;
esac

export CC="$OHOS_NDK/llvm/bin/clang"
export CXX="$OHOS_NDK/llvm/bin/clang++"
export CPP="$OHOS_NDK/llvm/bin/clang-cpp"
export LD="$OHOS_NDK/llvm//bin/ld.lld"
export AR="$OHOS_NDK/llvm/bin/llvm-ar"
export AS="$OHOS_NDK/llvm/bin/llvm-as"
export RANLIB="$OHOS_NDK/llvm/bin/llvm-ranlib"
export NM="$OHOS_NDK/llvm/bin/llvm-nm"
export OBJCOPY="$OHOS_NDK/llvm/bin/llvm-objcopy"
export OBJDUMP="$OHOS_NDK/llvm/bin/llvm-objdump"
export STRIP="$OHOS_NDK/llvm/bin/llvm-strip"
export READELF="$OHOS_NDK/llvm/bin/llvm-readelf"

export SYSROOT="$OHOS_NDK/sysroot"

# 库在 aarch64-linux-ohos 目录下，但 host 用 linux-gnu
export CFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fPIC -D__OHOS__ -D_GNU_SOURCE -integrated-as"
export CXXFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fPIC -D__OHOS__ -D_GNU_SOURCE"
export ASFLAGS="--target=$HOST_TRIPLE --sysroot=$SYSROOT -integrated-as -fPIC"
export LDFLAGS="--target=$TARGET_TRIPLE --sysroot=$SYSROOT -fuse-ld=lld -L$SYSROOT/usr/lib/$TARGET_TRIPLE"

cd "$RUBY_SOURCE_DIR" || exit 1

echo "=========================================="
echo "  CRuby Cross Build for OpenHarmony"
echo "  Host (for configure): $HOST_TRIPLE"
echo "  Target (for clang):   $TARGET_TRIPLE"
echo "=========================================="

# 更新 config.sub（可选，但建议）
if [ -f "tool/config.sub" ]; then
    echo "📋 Updating config.sub..."
    cp tool/config.sub tool/config.sub.bak
    # 手动添加 ohos 支持
    sed -i 's/linux-gnu\* | linux-musl\*/linux-gnu* | linux-musl* | linux-ohos*/' tool/config.sub 2>/dev/null || true
fi

# 执行 autogen.sh
./autogen.sh || exit 1

mkdir -p "$RUBY_BUILD_DIR"
cd "$RUBY_BUILD_DIR" || exit 1

$RUBY_SOURCE_DIR/configure \
    --host=$HOST_TRIPLE \
    --build=$BUILD_TRIPLE \
    --prefix=$RUBY_INSTALL_DIR \
    --disable-install-doc \
    --with-baseruby=ruby \
	--disable-jit-support \
	--enable-shared \
    CC="$CC" \
    CXX="$CXX" \
    AR="$AR" \
    RANLIB="$RANLIB" \
    NM="$NM" \
    LD="$LD" \
    AS="$AS" \
    OBJCOPY="$OBJCOPY" \
    OBJDUMP="$OBJDUMP" \
    STRIP="$STRIP" \
    CFLAGS="$CFLAGS" \
    CXXFLAGS="$CXXFLAGS" \
	ASFLAGS="$ASFLAGS" \
    LDFLAGS="$LDFLAGS" || {
    echo "❌ configure failed!"
    cat config.log | tail -100
    exit 1
}

make -j8 V=1 || exit 1
make install || exit 1

echo "✅ Build complete!"
