#!/bin/bash
#
# Relocate the hard-coded model paths in a llama.cpp config .ini
# (format version 1) to GGUF files found under a Hugging Face cache root.
#
# The committed model.ini files contain absolute paths from the original
# machine (Windows HF cache with snapshot hashes). This script keeps every
# other setting (context size, KV cache, speculative decoding, ...) and
# replaces only the model / model-draft paths, matching each GGUF by its
# file name under the cache root you provide.
#
# Usage:
#   ./relocate.sh <input.ini> <output.ini> <hf-cache-root>
#
# Example:
#   ./relocate.sh model.ini model.local.ini ~/.cache/huggingface/hub
#
# Then run:
#   llama-server --config model.local.ini --profile <ProfileName>

set -euo pipefail

if [[ $# -ne 3 ]]; then
    echo "Usage: $0 <input.ini> <output.ini> <hf-cache-root>"
    exit 1
fi

IN="$1"
OUT="$2"
ROOT="$3"

[[ -f "$IN" ]]  || { echo "ERROR: input not found: $IN"; exit 1; }
[[ -d "$ROOT" ]] || { echo "ERROR: cache root not found: $ROOT"; exit 1; }

# Build an index of GGUF files under the cache root, keyed by file name.
INDEX=$(mktemp)
trap 'rm -f "$INDEX"' EXIT
find "$ROOT" -type f -name '*.gguf' -print \
    | while IFS= read -r f; do
        printf '%s\t%s\n' "$(basename "$f")" "$f"
      done > "$INDEX"

count=0
missing=0

while IFS= read -r line; do
    line=${line%$'\r'}   # tolerate CRLF line endings
    case "$line" in
        model\ =*|model-draft\ =*) ;;
        *) printf '%s\n' "$line" >> "$OUT"; continue ;;
    esac

    key=${line%%=*}                       # "model" or "model-draft"
    key=${key%"${key##*[![:space:]]}"}    # rtrim (handles trailing space before '=')
    old=${line#*=}
    old=${old#"${old%%[![:space:]]*}"}    # ltrim
    # Split on both '/' and '\' so Windows-style paths work too.
    base=${old##*[\\/]}

    new=$(awk -F'\t' -v b="$base" '$1==b {print $2; exit}' "$INDEX")

    if [[ -n "$new" ]]; then
        printf '%s = %s\n' "$key" "$new" >> "$OUT"
        count=$((count + 1))
    else
        printf '%s = %s   # NOT FOUND under %s\n' "$key" "$old" "$ROOT" >> "$OUT"
        missing=$((missing + 1))
    fi
done < "$IN"

echo
echo "Wrote: $OUT"
echo "Relocated paths: $count"
if [[ $missing -gt 0 ]]; then
    echo "WARNING: $missing model file(s) not found under $ROOT (left as-is, marked NOT FOUND)."
    echo "Download the missing GGUFs or point the cache root at a directory that contains them."
fi