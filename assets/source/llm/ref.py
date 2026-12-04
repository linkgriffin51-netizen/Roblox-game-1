import sys, numpy as np, re
from gguf import GGUFReader
from gguf.quants import dequantize
M = sys.argv[1] if len(sys.argv) > 1 else '../model/qwen.gguf'
r = GGUFReader(M)
T = {t.name: t for t in r.tensors}
def W(name):
    t = T[name]
    return dequantize(t.data, t.tensor_type).reshape(list(reversed(t.shape.tolist()))).astype(np.float32)
def field(k):
    f = r.fields[k]; return [bytes(f.parts[i]).decode('utf-8', 'replace') for i in f.data]
tokens = field('tokenizer.ggml.tokens'); merges = field('tokenizer.ggml.merges')
from tokenizers import Tokenizer, models, pre_tokenizers, decoders, Regex
vocab = {t: i for i, t in enumerate(tokens)}
tok = Tokenizer(models.BPE(vocab, [tuple(m.split(' ', 1)) for m in merges], ignore_merges=False))
pat = r"(?i:'s|'t|'re|'ve|'m|'ll|'d)|[^\r\n\p{L}\p{N}]?\p{L}+|\p{N}| ?[^\s\p{L}\p{N}]+[\r\n]*|\s*[\r\n]+|\s+(?!\S)|\s+"
tok.pre_tokenizer = pre_tokenizers.Sequence([pre_tokenizers.Split(Regex(pat), 'isolated'), pre_tokenizers.ByteLevel(add_prefix_space=False, use_regex=False)])
tok.decoder = decoders.ByteLevel()
def encode(text):  # handles <|im_start|>/<|im_end|> specials
    out = []
    for part in re.split(r'(<\|im_start\|>|<\|im_end\|>)', text):
        if part in ('<|im_start|>', '<|im_end|>'): out.append(vocab[part])
        elif part: out += tok.encode(part).ids
    return out
def decode(ids): return tok.decode(ids)
emb = W('token_embd.weight')
L = []
for i in range(24):
    g = lambda n: W(f'blk.{i}.{n}')
    L.append({n: g(n) for n in ['attn_norm.weight','attn_q.weight','attn_q.bias','attn_k.weight','attn_k.bias','attn_v.weight','attn_v.bias','attn_output.weight','ffn_norm.weight','ffn_gate.weight','ffn_up.weight','ffn_down.weight']})
onorm = W('output_norm.weight')
def rms(x, w): return x / np.sqrt(np.mean(x * x) + 1e-6) * w
inv = 1e6 ** (-np.arange(0, 64, 2) / 64)
def rope(v, pos):  # v [heads, 64], neox
    a = pos * inv; c, s = np.cos(a), np.sin(a)
    x1, x2 = v[:, :32], v[:, 32:]
    return np.concatenate([x1 * c - x2 * s, x2 * c + x1 * s], 1)
class Model:
    def __init__(s): s.K = [[] for _ in range(24)]; s.V = [[] for _ in range(24)]; s.pos = 0
    def step(s, t, trace=None):
        x = emb[t].copy()
        for i, l in enumerate(L):
            h = rms(x, l['attn_norm.weight'])
            q = (l['attn_q.weight'] @ h + l['attn_q.bias']).reshape(14, 64)
            k = (l['attn_k.weight'] @ h + l['attn_k.bias']).reshape(2, 64)
            v = (l['attn_v.weight'] @ h + l['attn_v.bias']).reshape(2, 64)
            q = rope(q, s.pos); k = rope(k, s.pos)
            s.K[i].append(k); s.V[i].append(v)
            Ks = np.stack(s.K[i]); Vs = np.stack(s.V[i])  # [P,2,64]
            o = np.zeros((14, 64), np.float32)
            for hh in range(14):
                kv = hh // 7
                sc = Ks[:, kv] @ q[hh] / 8.0
                p = np.exp(sc - sc.max()); p /= p.sum()
                o[hh] = p @ Vs[:, kv]
            x = x + l['attn_output.weight'] @ o.reshape(-1)
            h = rms(x, l['ffn_norm.weight'])
            gg = l['ffn_gate.weight'] @ h; u = l['ffn_up.weight'] @ h
            x = x + l['ffn_down.weight'] @ (gg / (1 + np.exp(-gg)) * u)
            if trace is not None: trace.append(x.copy())
        s.pos += 1
        return emb @ rms(x, onorm)
if __name__ == '__main__':
    prompt = "<|im_start|>system\nYou are a cheerful blue glass buddy who sells cosmetics in a sunny Frutiger Aero world. Answer in one or two short sentences.<|im_end|>\n<|im_start|>user\nHi! What do you sell?<|im_end|>\n<|im_start|>assistant\n"
    ids = encode(prompt); print(len(ids), ids[:12])
    m = Model()
    for t in ids: lg = m.step(t)
    out = []
    for _ in range(40):
        n = int(lg.argmax()); 
        if n == 151645: break
        out.append(n); lg = m.step(n)
    print(repr(decode(out)))
