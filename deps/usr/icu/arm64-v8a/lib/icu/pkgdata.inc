GENCCODE_ASSEMBLY_TYPE=-a gcc
SO=so
SOBJ=so
A=a
LIBPREFIX=lib
LIB_EXT_ORDER=.73.2
COMPILE=/home/admin/Downloads/sdk/linux//native/llvm/bin/aarch64-linux-ohos-clang -D_REENTRANT  -DU_HAVE_ELF_H=1 -DU_HAVE_STRTOD_L=1 -DU_HAVE_XLOCALE_H=0 -DU_HAVE_STRING_VIEW=1  -DU_ATTRIBUTE_DEPRECATED= -DOHOS_NDK -fPIC -D__MUSL__=1 -std=c11 -Wall -pedantic -Wshadow -Wpointer-arith -Wmissing-prototypes -Wwrite-strings   -c
LIBFLAGS=-I/home/admin/Downloads/tpc_c_cplusplus/lycium/usr/icu/arm64-v8a/include -DPIC -fPIC
GENLIB=/home/admin/Downloads/sdk/linux//native/llvm/bin/aarch64-linux-ohos-clang -DOHOS_NDK -fPIC -D__MUSL__=1 -std=c11 -Wall -pedantic -Wshadow -Wpointer-arith -Wmissing-prototypes -Wwrite-strings    -shared -Wl,-Bsymbolic
LDICUDTFLAGS=-nodefaultlibs -nostdlib
LD_SONAME=-Wl,-soname -Wl,
RPATH_FLAGS=
BIR_LDFLAGS=-Wl,-Bsymbolic
AR=/home/admin/Downloads/sdk/linux//native/llvm/bin/llvm-ar
ARFLAGS=r
RANLIB=/home/admin/Downloads/sdk/linux//native/llvm/bin/llvm-ranlib
INSTALL_CMD=/usr/bin/install -c
