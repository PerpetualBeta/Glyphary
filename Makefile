# Glyphary — every glyph and emoji your Mac can show, in one grid.
#
# Release pipeline delegated to the shared `release.mk` from
# PerpetualBeta/jorvik-release. SPM project, embedded Sparkle,
# dual-ship (.zip + .pkg).

BUNDLE_NAME      := Glyphary
BUNDLE_TYPE      := app
PRODUCT_NAME     := Glyphary.app
BUNDLE_ID        := cc.jorviksoftware.Glyphary
BUILD_SYSTEM     := spm
SPM_PRODUCT      := Glyphary

PACKAGE_TYPE     := zip
ALSO_SHIP_PKG    := true
EMBEDDED_FRAMEWORKS := Sparkle
ENTITLEMENTS     := Glyphary.entitlements

include ../jorvik-release/release.mk
