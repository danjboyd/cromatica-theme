include $(GNUSTEP_MAKEFILES)/common.make

BUNDLE_NAME = Cromatica
BUNDLE_EXTENSION = .theme
Cromatica_PRINCIPAL_CLASS = CromaticaTheme
Cromatica_OBJC_FILES = CromaticaTheme.m CromaticaPainter.m CromaticaMotion.m CromaticaWindow.m CromaticaPath.m CromaticaAlert.m CromaticaToken.m CromaticaKinds.m CromaticaIdentity.m
Cromatica_OBJCFLAGS += -Wall $(shell pkg-config --cflags fontconfig)
Cromatica_BUNDLE_LIBS += $(shell pkg-config --libs fontconfig x11)
Cromatica_RESOURCE_FILES = \
	Resources/CromaticaColors.plist \
	Resources/CromaticaColors-dark.plist \
	Resources/CromaticaColors-hc.plist \
	Resources/CromaticaColors-hc-dark.plist \
	Resources/CromaticaStates.plist \
	Resources/CromaticaStates-dark.plist \
	Resources/CromaticaStates-hc.plist \
	Resources/CromaticaStates-hc-dark.plist \
	Resources/CromaticaColors-a11y.plist \
	Resources/CromaticaStates-a11y.plist \
	Resources/CromaticaAppCategories.plist \
	Resources/ThemeSettings.plist \
	Resources/Fonts \
	Resources/Trellis \
	Resources/ThemeImages
Cromatica_LANGUAGES =

# Performance Dashboard signposts: make signposts=yes (see tooling/perf-dashboard.md)
PERFDASH_INCLUDE ?= $(HOME)/opt/perfdash/squashfs-root/usr/runtime/libgsperf/include
ifeq ($(signposts),yes)
ADDITIONAL_OBJCFLAGS += -DCROMATICA_SIGNPOSTS=1 -DGSP_SIGNPOST_DYNAMIC=1 -I$(PERFDASH_INCLUDE)
endif

include $(GNUSTEP_MAKEFILES)/bundle.make

tokens:
	python3 -I tools/gen-tokens.py
	python3 -I tools/gen-glyphs.py
