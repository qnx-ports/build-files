# Initial cache for DCMTK 3.7.1. Set QNX_ARCH before loading with cmake -C.
set(DCMTK_NO_TRY_RUN TRUE CACHE BOOL "Use target probe answers")

# Check C1 ran config/tests/iconv.cc on x86_64. See the native cache values in
# evidence/first-checks/11-tryrun-native.txt.
if(QNX_ARCH STREQUAL "x86_64")
  set(DCMTK_ICONV_FLAGS_ANALYZED TRUE CACHE BOOL "C1 ran the iconv flags probe")
  set(DCMTK_FIXED_ICONV_CONVERSION_FLAGS "AbortTranscodingOnIllegalSequence"
      CACHE STRING "Result of the native C1 iconv flags probe")
endif()

# The bundled oficonv runs no iconv probes. C1 did not run lciconv.cc.
# Leave DCMTK_STDLIBC_ICONV_HAS_DEFAULT_ENCODING unset on both targets.
# Leave the iconv flags answers unset on Arm until measured there.
