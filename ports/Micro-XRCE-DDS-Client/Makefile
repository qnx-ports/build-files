# SPDX-License-Identifier: Apache-2.0
# Top of the tree. Running make here runs it in every variant folder below
# (nto-x86_64-o, nto-aarch64-le), with the same goals in the same order.
# The variant folders are tagged by OS, CPU and variant, so CPULIST (and
# EXCLUDE_CPULIST, OSLIST, VARIANTLIST) pick which of them make enters,
# for example: make CPULIST=x86_64 clean install
LIST = OS CPU VARIANT
include recurse.mk
