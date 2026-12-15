# SPDX-License-Identifier: Apache-2.0
# CMake toolchain file for QNX OS 8.0 (QNX SDP 8.0), shared by both CPU
# variants. The CPU comes in as QNX_CPUVARDIR, the SDP's folder name for it:
# x86_64 or aarch64le. common.mk passes the CPUVARDIR that QNX's make files
# work out from the variant folder's name, for example
#   cmake -DCMAKE_TOOLCHAIN_FILE=qnx-toolchain.cmake -DQNX_CPUVARDIR=x86_64 ...

set(CMAKE_SYSTEM_NAME QNX)

# The SDP's host folder (its tools) and target folder (headers, libraries)
# come from the environment that the SDP's setup prepares. Both are kept as
# CMake variables too, in CMake's own path form (forward slashes).
foreach(_qnx_var IN ITEMS QNX_HOST QNX_TARGET)
  if("$ENV{${_qnx_var}}" STREQUAL "")
    message(FATAL_ERROR
      "${_qnx_var} is not set in the environment. Set up the QNX SDP's "
      "environment (QNX_HOST and QNX_TARGET) before running CMake.")
  endif()
  file(TO_CMAKE_PATH "$ENV{${_qnx_var}}" ${_qnx_var})
endforeach()

# The CPU. The SDP names its folders by CPU and endianness (aarch64le), while
# CMake and the binutils use the bare CPU name (aarch64).
if(NOT QNX_CPUVARDIR)
  message(FATAL_ERROR
    "QNX_CPUVARDIR is not set. Pass -DQNX_CPUVARDIR=x86_64 or "
    "-DQNX_CPUVARDIR=aarch64le.")
elseif(QNX_CPUVARDIR STREQUAL "x86_64")
  set(CMAKE_SYSTEM_PROCESSOR x86_64)
elseif(QNX_CPUVARDIR STREQUAL "aarch64le")
  set(CMAKE_SYSTEM_PROCESSOR aarch64)
else()
  message(FATAL_ERROR
    "QNX_CPUVARDIR is ${QNX_CPUVARDIR}; this file knows x86_64 and aarch64le.")
endif()

# try_compile() reads this file again inside a small project of its own.
# Listing the CPU here makes CMake hand it over to that project.
list(APPEND CMAKE_TRY_COMPILE_PLATFORM_VARIABLES QNX_CPUVARDIR)
list(REMOVE_DUPLICATES CMAKE_TRY_COMPILE_PLATFORM_VARIABLES)

# Programs always run on the build machine, so they are never looked for in
# the target folders.
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)

# Looks up one of the SDP's host tools by name in QNX_HOST. find_program()
# adds the .exe of a Windows host by itself, so no name here carries it.
# The result is not left in the cache: the next run looks again, so a
# changed QNX_HOST takes effect.
function(_qnx_toolchain_find_tool out_var tool_name)
  find_program(_qnx_toolchain_tool NAMES "${tool_name}"
    PATHS "${QNX_HOST}/usr/bin" NO_DEFAULT_PATH)
  set(${out_var} "${_qnx_toolchain_tool}" PARENT_SCOPE)
  unset(_qnx_toolchain_tool CACHE)
  unset(_qnx_toolchain_tool)
endfunction()

# The compilers: qcc for C and q++ for C++, each told the target with -V
# (CMake turns CMAKE_<LANG>_COMPILER_TARGET into that option for qcc).
# Nothing here picks a C++ library, so q++ keeps its default one.
_qnx_toolchain_find_tool(_qnx_qcc qcc)
_qnx_toolchain_find_tool(_qnx_qxx q++)
if(NOT _qnx_qcc OR NOT _qnx_qxx)
  message(FATAL_ERROR
    "qcc or q++ was not found in ${QNX_HOST}/usr/bin. Check QNX_HOST.")
endif()
set(CMAKE_C_COMPILER "${_qnx_qcc}")
set(CMAKE_CXX_COMPILER "${_qnx_qxx}")
set(CMAKE_C_COMPILER_TARGET gcc_nto${QNX_CPUVARDIR})
set(CMAKE_CXX_COMPILER_TARGET gcc_nto${QNX_CPUVARDIR})

# The binutils carry the CPU as a prefix (ntox86_64-ar, ntoaarch64-ar).
# CMake guesses that prefix from qcc's name and target, but not from
# q++'s, so a C++-only project would end up with the host's tools. Naming
# them here works for every project. They go into the cache, where CMake's
# own search finds them already set; a value given on the command line
# wins. A tool that is missing is left for CMake to look for.
foreach(_qnx_tool IN ITEMS AR RANLIB NM OBJCOPY OBJDUMP READELF STRIP LINKER ADDR2LINE)
  if(_qnx_tool STREQUAL "LINKER")
    set(_qnx_tool_name ld)
  else()
    string(TOLOWER "${_qnx_tool}" _qnx_tool_name)
  endif()
  _qnx_toolchain_find_tool(_qnx_tool_path nto${CMAKE_SYSTEM_PROCESSOR}-${_qnx_tool_name})
  if(_qnx_tool_path)
    set(CMAKE_${_qnx_tool} "${_qnx_tool_path}" CACHE FILEPATH
      "QNX ${_qnx_tool_name} for ${QNX_CPUVARDIR}")
  endif()
endforeach()

# The SDP's target folder is the sysroot: qcc gets it, and every search for
# headers, libraries and packages is made under it.
set(CMAKE_SYSROOT "${QNX_TARGET}")

# Headers, libraries and packages are looked for only under the root paths
# (the sysroot and CMAKE_FIND_ROOT_PATH), never in the build machine's own
# folders.
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

# The root paths besides the sysroot:
#  - each folder of CMAKE_PREFIX_PATH, and the install folder. They hold
#    target files but lie on the build machine outside the SDP. As roots
#    they are searched as they are, instead of being moved under the
#    sysroot. The install folder is a root so that a project installed
#    earlier into the same tree is found even when CMAKE_PREFIX_PATH was
#    given without it.
#  - the SDP's folder for this CPU (QNX_TARGET/x86_64 and so on), which
#    holds the CPU's libraries and their CMake packages.
# CMake searches the roots in this order.
set(_qnx_roots)
foreach(_qnx_dir IN LISTS CMAKE_PREFIX_PATH CMAKE_INSTALL_PREFIX)
  if(_qnx_dir)
    file(TO_CMAKE_PATH "${_qnx_dir}" _qnx_dir)
    list(APPEND _qnx_roots "${_qnx_dir}")
  endif()
endforeach()
list(APPEND CMAKE_FIND_ROOT_PATH ${_qnx_roots} "${QNX_TARGET}/${QNX_CPUVARDIR}")
list(REMOVE_DUPLICATES CMAKE_FIND_ROOT_PATH)

unset(_qnx_var)
unset(_qnx_qcc)
unset(_qnx_qxx)
unset(_qnx_tool)
unset(_qnx_tool_name)
unset(_qnx_tool_path)
unset(_qnx_dir)
unset(_qnx_roots)
