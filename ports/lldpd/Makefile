# distclean removes everything configure and the build created, so the next
# build configures again. It replaces the recursive distclean of recurse.mk.
ifneq ($(filter distclean,$(MAKECMDGOALS)),)

.PHONY: distclean
distclean:
	find $(wildcard $(CURDIR)/nto-*) -mindepth 1 -maxdepth 1 ! -name GNUmakefile -exec rm -rf {} +

else

LIST=OS CPU VARIANT
MAKEFILE=GNUmakefile
ifndef QRECURSE
QRECURSE=recurse.mk
ifdef QCONFIG
QRDIR=$(dir $(QCONFIG))
endif
endif
include $(QRDIR)$(QRECURSE)

endif
