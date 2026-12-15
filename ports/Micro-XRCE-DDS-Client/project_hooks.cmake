# SPDX-License-Identifier: Apache-2.0
# Loaded at the end of every project() call (CMAKE_PROJECT_INCLUDE).
# On a Windows host CMake reads qcc's built-in header folder as
# "/usr/include"; packages found in the SDP (OpenSSL, through Fast-DDS)
# then put the C headers ahead of libc++'s, which libc++ refuses. Naming
# the real folder as built in stops that. On a Linux host it changes nothing.
if(QNX)
    foreach(_lang C CXX)
        list(APPEND CMAKE_${_lang}_IMPLICIT_INCLUDE_DIRECTORIES "${QNX_TARGET}/usr/include")
    endforeach()
endif()
