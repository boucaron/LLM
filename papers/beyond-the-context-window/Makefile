# Build the paper.
# tectonic is the default engine (brew install tectonic); it fetches its own bundle on first run.
# With a TeX distribution instead: make ENGINE=latexmk
PAPER = main
ENGINE ?= tectonic
SOURCES = $(PAPER).tex $(wildcard sections/*.tex) references.bib

.PHONY: all check view clean

all: $(PAPER).pdf

$(PAPER).pdf: $(SOURCES)
ifeq ($(ENGINE),tectonic)
	tectonic $(PAPER).tex
else
	latexmk -pdf -interaction=nonstopmode -halt-on-error $(PAPER).tex
endif

# Rebuild and report anything the engine complained about.
check:
	@tectonic $(PAPER).tex --keep-intermediates --keep-logs 2>&1 \
	  | grep -iE 'error|undefined|multiply|overfull' || echo "clean build"

view: $(PAPER).pdf
	@command -v open >/dev/null && open $(PAPER).pdf || true

# Artefacts only. Never a glob: `rm -f main.*` would delete main.tex.
clean:
	rm -f $(PAPER).pdf $(PAPER).aux $(PAPER).log $(PAPER).out $(PAPER).toc \
	      $(PAPER).bbl $(PAPER).blg $(PAPER).synctex.gz
