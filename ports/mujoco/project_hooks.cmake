# This file needs to be set as CMAKE_PROJECT_INCLUDE, which will load
# the following code at the end of every project() call.
if (QNX)
    # ---- muslflt linkage ----
    # MuJoCo writes and parses numbers with printf/strtod (XML, model files), and its
    # tests compare the text exactly. libmuslflt gives QNX the same floating point
    # conversion results as other platforms, so the build stops without it.
    find_library(MUSLFLT NAMES libmuslflt.a)
    if (MUSLFLT)
        message(STATUS "Using libmuslflt for correct floating point conversion behavior on QNX")
        add_link_options(-Wl,--whole-archive "${MUSLFLT}" -Wl,--no-whole-archive)
    else()
        message(FATAL_ERROR "libmuslflt not found. Build ports/muslflt first and set MUSLFLT_ROOT to where it is installed (see README.md)")
    endif()

    # ---- miniz: GNU C90 instead of strict C90 ----
    # miniz sets CMAKE_C_STANDARD 90, and MuJoCo turns C extensions off, so miniz
    # compiles with -std=c90. QNX 8.0's <time.h> and <stdlib.h> define static inline
    # functions, and strict C90 has no inline keyword. With extensions on, miniz gets
    # -std=gnu90, which accepts inline and is still C90.
    if (PROJECT_NAME STREQUAL "miniz")
        set(CMAKE_C_EXTENSIONS ON)
    endif()

    # ---- googletest: POSIX regex is in libregex on QNX ----
    # googletest uses regcomp()/regexec()/regfree(). On QNX these are in libregex, not
    # libc, so every test program failed to link. Linking libregex to the gtest library
    # (gmock links gtest) passes it on to the test programs; libmujoco does not need it.
    if (PROJECT_NAME STREQUAL "gtest")
        link_libraries(regex)
    endif()
endif()
