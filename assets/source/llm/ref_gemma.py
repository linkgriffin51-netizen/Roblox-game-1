# Reference for the GPU Gemma 3 270M (godot/scripts/llm/gemma_gpu.gd): llama-cpp-python tokenization,
# last-position logits and a greedy answer, saved to ref/ref.json. Usage: python3 ref_gemma.py model.gguf
import json, sys
from llama_cpp import Llama
import numpy as np
m = Llama(model_path=sys.argv[1], n_ctx=1024, logits_all=True, verbose=False, n_threads=4)
tests = [
 "<bos><start_of_turn>user\nYou are a cheerful blue glass buddy who sells cosmetics in a sunny Frutiger Aero world. Answer in one or two short sentences.\n\nHi! What do you sell?<end_of_turn>\n<start_of_turn>model\n",
 "Hello  world!\n\n\tTabs, café, naïve — emoji 🙂 日本語 <b>bold</b>   three spaces.",
 "  leading spaces and trailing  ",
]
out = {"tok": [m.tokenize(t.encode(), add_bos=False, special=True) for t in tests]}
ids = out["tok"][0]
m.reset(); m.eval(ids)
lg = np.array(m.scores[len(ids)-1])
out["last_logits8"] = lg[:8].tolist()
out["top5"] = np.argsort(-lg)[:5].tolist()
gen = []
for k in range(14):
    nxt = int(np.argmax(m.scores[m.n_tokens-1]))
    gen.append(nxt)
    if nxt in (1, 106): break
    m.eval([nxt])
out["greedy"] = gen
out["greedy_text"] = m.detokenize(gen).decode(errors="replace")
json.dump(out, open("ref/ref.json", "w"))
print(json.dumps(out)[:1500])
