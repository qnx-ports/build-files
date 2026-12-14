cmake_minimum_required(VERSION 3.16)
project(qnx_mcap_port VERSION 2.2.0 LANGUAGES CXX)

include(GNUInstallDirs)
include(CMakePackageConfigHelpers)

set(MCAP_UPSTREAM_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/mcap"
    CACHE PATH "Path to pinned upstream foxglove/mcap checkout")
set(MCAP_ENABLE_LZ4 "AUTO" CACHE STRING "Enable LZ4 compression: ON, OFF, or AUTO")
set(MCAP_ENABLE_ZSTD "AUTO" CACHE STRING "Enable Zstd compression: ON, OFF, or AUTO")
option(MCAP_ARM64_CRC32 "Enable ARMv8 hardware CRC32 (-march=armv8-a+crc) on QNX aarch64le" ON)
option(MCAP_BUILD_TESTS "Build QNX MCAP port validation & benchmark tests" ON)
option(MCAP_BUILD_UPSTREAM_TESTS "Build upstream foxglove/mcap Catch2 unit_tests.cpp when Catch2 is available" ON)
set(CATCH2_INCLUDE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../../third_party/catch2/include"
    CACHE PATH "Include directory containing catch2/catch.hpp for upstream unit_tests.cpp")

set(MCAP_INCLUDE_DIR "${MCAP_UPSTREAM_DIR}/cpp/mcap/include")
if(NOT EXISTS "${MCAP_INCLUDE_DIR}/mcap/writer.hpp")
    message(FATAL_ERROR
        "Upstream foxglove/mcap headers not found at ${MCAP_INCLUDE_DIR}.\n"
        "Run scripts/fetch_mcap.sh first to fetch pinned upstream foxglove/mcap.")
endif()

add_library(mcap INTERFACE)
add_library(mcap::mcap ALIAS mcap)

target_compile_features(mcap INTERFACE cxx_std_17)
if(QNX)
    target_compile_definitions(mcap INTERFACE _QNX_SOURCE)
endif()

set(MCAP_USE_ARM64_CRC32 OFF)
if(QNX AND MCAP_ARM64_CRC32 AND (CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|aarch64le|arm64)$"))
    set(MCAP_USE_ARM64_CRC32 ON)
    target_compile_options(mcap INTERFACE $<$<COMPILE_LANGUAGE:CXX>:-march=armv8-a+crc>)
    message(STATUS "qnx-mcap: QNX ARMv8 hardware CRC32 ENABLED (-march=armv8-a+crc)")
endif()

target_include_directories(mcap INTERFACE
    $<BUILD_INTERFACE:${MCAP_INCLUDE_DIR}>
    $<INSTALL_INTERFACE:${CMAKE_INSTALL_INCLUDEDIR}>
)

# Resolve optional LZ4 backend
set(MCAP_HAS_LZ4 OFF)
if(NOT MCAP_ENABLE_LZ4 STREQUAL "OFF")
    find_path(LZ4_INCLUDE_DIR NAMES lz4.h)
    find_library(LZ4_LIBRARY NAMES lz4 liblz4)
    if(LZ4_INCLUDE_DIR AND LZ4_LIBRARY)
        set(MCAP_HAS_LZ4 ON)
        target_include_directories(mcap INTERFACE "$<BUILD_INTERFACE:${LZ4_INCLUDE_DIR}>")
        target_link_libraries(mcap INTERFACE
            "$<BUILD_INTERFACE:${LZ4_LIBRARY}>"
            "$<INSTALL_INTERFACE:-llz4>"
        )
        message(STATUS "qnx-mcap: LZ4 compression ENABLED (${LZ4_LIBRARY})")
    elseif(MCAP_ENABLE_LZ4 STREQUAL "ON")
        message(FATAL_ERROR "MCAP_ENABLE_LZ4=ON but liblz4 was not found.")
    else()
        message(STATUS "qnx-mcap: LZ4 not found, building with MCAP_COMPRESSION_NO_LZ4")
    endif()
endif()
if(NOT MCAP_HAS_LZ4)
    target_compile_definitions(mcap INTERFACE MCAP_COMPRESSION_NO_LZ4)
endif()

# Resolve optional Zstd backend
set(MCAP_HAS_ZSTD OFF)
if(NOT MCAP_ENABLE_ZSTD STREQUAL "OFF")
    find_path(ZSTD_INCLUDE_DIR NAMES zstd.h)
    find_library(ZSTD_LIBRARY NAMES zstd libzstd)
    if(ZSTD_INCLUDE_DIR AND ZSTD_LIBRARY)
        set(MCAP_HAS_ZSTD ON)
        target_include_directories(mcap INTERFACE "$<BUILD_INTERFACE:${ZSTD_INCLUDE_DIR}>")
        target_link_libraries(mcap INTERFACE
            "$<BUILD_INTERFACE:${ZSTD_LIBRARY}>"
            "$<INSTALL_INTERFACE:-lzstd>"
        )
        message(STATUS "qnx-mcap: Zstd compression ENABLED (${ZSTD_LIBRARY})")
    elseif(MCAP_ENABLE_ZSTD STREQUAL "ON")
        message(FATAL_ERROR "MCAP_ENABLE_ZSTD=ON but libzstd was not found.")
    else()
        message(STATUS "qnx-mcap: Zstd not found, building with MCAP_COMPRESSION_NO_ZSTD")
    endif()
endif()
if(NOT MCAP_HAS_ZSTD)
    target_compile_definitions(mcap INTERFACE MCAP_COMPRESSION_NO_ZSTD)
endif()

if(MCAP_HAS_LZ4 OR MCAP_HAS_ZSTD)
    target_link_directories(mcap INTERFACE $<INSTALL_INTERFACE:${CMAKE_INSTALL_LIBDIR}>)
endif()

# Exported CMake package & pkg-config metadata
set(MCAP_PC_CFLAGS "")
set(MCAP_PC_LIBS "")
if(QNX)
    string(APPEND MCAP_PC_CFLAGS " -D_QNX_SOURCE")
endif()
if(MCAP_USE_ARM64_CRC32)
    string(APPEND MCAP_PC_CFLAGS " -march=armv8-a+crc")
endif()
if(MCAP_HAS_LZ4 OR MCAP_HAS_ZSTD)
    string(APPEND MCAP_PC_LIBS " -L\${libdir}")
endif()
if(MCAP_HAS_LZ4)
    string(APPEND MCAP_PC_LIBS " -llz4")
else()
    string(APPEND MCAP_PC_CFLAGS " -DMCAP_COMPRESSION_NO_LZ4")
endif()
if(MCAP_HAS_ZSTD)
    string(APPEND MCAP_PC_LIBS " -lzstd")
else()
    string(APPEND MCAP_PC_CFLAGS " -DMCAP_COMPRESSION_NO_ZSTD")
endif()

configure_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/mcap.pc.in"
    "${CMAKE_CURRENT_BINARY_DIR}/mcap.pc"
    @ONLY
)

configure_package_config_file(
    "${CMAKE_CURRENT_SOURCE_DIR}/mcapConfig.cmake.in"
    "${CMAKE_CURRENT_BINARY_DIR}/mcapConfig.cmake"
    INSTALL_DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/mcap"
)

write_basic_package_version_file(
    "${CMAKE_CURRENT_BINARY_DIR}/mcapConfigVersion.cmake"
    VERSION ${PROJECT_VERSION}
    COMPATIBILITY SameMajorVersion
)

install(DIRECTORY "${MCAP_INCLUDE_DIR}/mcap"
    DESTINATION "${CMAKE_INSTALL_INCLUDEDIR}"
)
install(TARGETS mcap EXPORT mcapTargets)
install(EXPORT mcapTargets
    NAMESPACE mcap::
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/mcap"
)
install(FILES
    "${CMAKE_CURRENT_BINARY_DIR}/mcapConfig.cmake"
    "${CMAKE_CURRENT_BINARY_DIR}/mcapConfigVersion.cmake"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/cmake/mcap"
)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/mcap.pc"
    DESTINATION "${CMAKE_INSTALL_LIBDIR}/pkgconfig"
)

if(MCAP_BUILD_TESTS)
    add_executable(mcap_qnx_tests "${CMAKE_CURRENT_SOURCE_DIR}/tests/mcap_qnx_tests.cpp")
    target_link_libraries(mcap_qnx_tests PRIVATE mcap::mcap)
    install(TARGETS mcap_qnx_tests RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
endif()

add_executable(qnx_mcap_info "${CMAKE_CURRENT_SOURCE_DIR}/tools/qnx_mcap_info.cpp")
target_link_libraries(qnx_mcap_info PRIVATE mcap::mcap)
install(TARGETS qnx_mcap_info RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")

# Optional: build upstream foxglove/mcap Catch2 unit test suite (28 test cases, 1668 assertions)
if(NOT EXISTS "${CATCH2_INCLUDE_DIR}/catch2/catch.hpp")
    get_filename_component(_mcap_parent "${MCAP_UPSTREAM_DIR}" DIRECTORY)
    if(EXISTS "${_mcap_parent}/catch2/include/catch2/catch.hpp")
        set(CATCH2_INCLUDE_DIR "${_mcap_parent}/catch2/include")
    endif()
endif()
set(MCAP_UPSTREAM_UNIT_TESTS_SRC "${MCAP_UPSTREAM_DIR}/cpp/test/unit_tests.cpp")
if(MCAP_BUILD_UPSTREAM_TESTS)
    if(NOT EXISTS "${MCAP_UPSTREAM_UNIT_TESTS_SRC}")
        message(STATUS "qnx-mcap: ${MCAP_UPSTREAM_UNIT_TESTS_SRC} not found, skipping mcap_upstream_unit_tests")
    elseif(NOT EXISTS "${CATCH2_INCLUDE_DIR}/catch2/catch.hpp")
        # unit_tests.cpp includes the Catch2 v2 single header; Catch2 v3 (e.g. the
        # build-files Catch2 port) does not ship catch2/catch.hpp.
        message(STATUS "qnx-mcap: Catch2 v2 header catch2/catch.hpp not found in ${CATCH2_INCLUDE_DIR} "
                       "or ${_mcap_parent}/catch2/include, skipping mcap_upstream_unit_tests")
    else()
        add_executable(mcap_upstream_unit_tests "${MCAP_UPSTREAM_UNIT_TESTS_SRC}")
        target_include_directories(mcap_upstream_unit_tests PRIVATE "${CATCH2_INCLUDE_DIR}")
        target_link_libraries(mcap_upstream_unit_tests PRIVATE mcap::mcap)
        if(QNX)
            target_compile_definitions(mcap_upstream_unit_tests PRIVATE CATCH_CONFIG_NO_POSIX_SIGNALS)
        endif()
        install(TARGETS mcap_upstream_unit_tests RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}")
        message(STATUS "qnx-mcap: Upstream foxglove/mcap Catch2 unit_tests.cpp ENABLED")
    endif()
endif()
