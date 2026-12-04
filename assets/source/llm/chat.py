import json, sys, numpy as np
sys.argv=['x','../model/qwen.gguf']
exec(open('ref.py').read().split("if __name__")[0])
P = json.load(open('prompts.json'))
rng = np.random.default_rng(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
def sample(lg, recent, T=0.7, minp=0.05, pen=1.15):
    lg = lg.copy(); lg[151646:] = -1e30
    for t in set(recent): lg[t] = lg[t]/pen if lg[t] > 0 else lg[t]*pen
    m = lg.max(); ok = lg >= m + T*np.log(minp)
    s = np.where(ok, lg/T - np.log(-np.log(rng.random(lg.shape))), -np.inf)
    return int(s.argmax())
tests = [("buddy","Hi! Who are you?"),("buddy","What should I buy first?"),("customer_4","Here's your package!"),("customer_6","What do you like to do?"),("customer_2","How are you today?"),("customer_1","Do you know your neighbours?"),("buddy","Are you an AI?")]
print('prompt tokens', len(encode("<|im_start|>system\n"+P['buddy'][0]+"<|im_end|>\n")))
for cid, q in tests:
    sysp, ex = P[cid]
    text = "<|im_start|>system\n"+sysp+"<|im_end|>\n"
    for a, b in ex: text += "<|im_start|>user\n"+a+"<|im_end|>\n<|im_start|>assistant\n"+b+"<|im_end|>\n"
    ids = encode(text+"<|im_start|>user\n"+q+"<|im_end|>\n<|im_start|>assistant\n")
    m = Model()
    for t in ids: lg = m.step(t)
    out=[]
    for _ in range(60):
        n = sample(lg, out)
        if n in (151645,151643): break
        out.append(n); lg = m.step(n)
    print(f"[{cid}] {q}\n  -> {decode(out)!r}", flush=True)
