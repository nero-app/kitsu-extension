.PHONY: fetch generate build clean

MOON ?= $(or $(shell command -v moon 2>/dev/null),$(HOME)/.moon/bin/moon)
VERSION := $(shell sed -n 's/^version = "\([^"]*\)"$$/\1/p' moon.mod)

fetch:
	cd wit && wkg fetch . --type wit

generate:
	wit-bindgen moonbit --derive-debug -w bindings --project-name kitsu_extension --ignore-stub --ignore-module-file --out-dir . wit
	sed -i 's/@types/@http/g' interface/nero/extension/types/moon.pkg interface/nero/extension/types/*.mbt
	$(MOON) fmt

build:
	$(MOON) build --target wasm --release
	wasm-opt -Oz --enable-simd --enable-multivalue --enable-bulk-memory --enable-sign-ext --enable-mutable-globals --enable-reference-types --enable-nontrapping-float-to-int _build/wasm/release/build/gen/gen.wasm -o _build/gen.opt.wasm
	wasm-tools component embed wit _build/gen.opt.wasm --encoding utf16 -o _build/embedded.wasm
	wasm-tools component new _build/embedded.wasm -o _build/component.wasm
	wasm-tools metadata add --name kitsu-extension --version $(VERSION) _build/component.wasm -o kitsu-extension.wasm
	wasm-tools validate --features all kitsu-extension.wasm

clean:
	$(MOON) clean
	rm -f kitsu-extension.wasm
