# Build the paper.
# tectonic is the default engine (brew install tectonic); it fetches its own bundle on first run.
# With a TeX distribution instead: make ENGINE=latexmk
PAPER = main
# Name of the delivered PDF. Tectonic always names its output after the input file, so for that
# engine the build writes $(PAPER).pdf and we copy it; latexmk writes $(OUTPUT).pdf directly.
OUTPUT = beyond-the-context-window
ENGINE ?= tectonic
SOURCES = $(PAPER).tex $(wildcard sections/*.tex) references.bib

.PHONY: all check view clean

all: $(OUTPUT).pdf

$(OUTPUT).pdf: $(SOURCES)
ifeq ($(ENGINE),tectonic)
	tectonic $(PAPER).tex
	cp -f $(PAPER).pdf $@
else
	latexmk -pdf -jobname=$(OUTPUT) -interaction=nonstopmode -halt-on-error $(PAPER).tex
endif

# Rebuild and report anything the engine complained about.
check:
	@tectonic $(PAPER).tex --keep-intermediates --keep-logs 2>&1 \
	  | grep -iE 'error|undefined|multiply|overfull' || echo "clean build"

view: $(OUTPUT).pdf
	@command -v open >/dev/null && open $(OUTPUT).pdf || true

# Artefacts only. Never a glob: `rm -f main.*` would delete main.tex.
clean:
	rm -f $(OUTPUT).pdf $(PAPER).pdf $(PAPER).aux $(PAPER).log $(PAPER).out $(PAPER).toc \
	      $(PAPER).bbl $(PAPER).blg $(PAPER).synctex.gz
