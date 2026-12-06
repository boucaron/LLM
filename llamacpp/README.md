# Llama.cpp configuration

Personal backup of my `llama-server` configuration profiles (format version 1) for the
Qwen 3.8 27B variants, as actually used on my machine.

**Heads up:** the `model` and `model-draft` paths are hard-coded absolute paths into my
local Hugging Face cache (including the snapshot hashes), so these files do **not**
work as-is on any other machine or cache. To use a profile, replace the `model` /
`model-draft` values with the paths to the corresponding GGUF files in your own cache.

The profile *settings* (context size, GPU layers, flash attention, q4_0 KV cache, MTP /
DFlash2 speculative decoding) are the ones tuned for the **RTX 5060 Ti 16 GB** benchmark
run described in the parent [README](../README.md).

## Relocating the model paths

`relocate.sh` rewrites only the `model` / `model-draft` lines of an ini, matching each GGUF
by file name under a Hugging Face cache root you provide; every other setting is kept:

```sh
cd llamacpp
./relocate.sh model.ini model.local.ini ~/.cache/huggingface/hub
llama-server --config model.local.ini --profile JBDRAFTBig_Qwen3.8-27B-GSQ-RCO-IQ3_XXS
```

Files that cannot be found under the given root are left as-is and marked `NOT FOUND`,
so you can see exactly which GGUFs still need to be downloaded. Output files like
`model.local.ini` are personal and should not be committed.
