# Table of test/benchmarks/results/scaling-native.json and scaling-mtk.json, used by report.py
import json, pathlib
R = pathlib.Path(__file__).parent.parent / "results"
def table():
    n = {(r["family"], r["size"]): r for r in json.loads((R / "scaling-native.json").read_text())}
    m = {(r["family"], r["size"]): r for r in json.loads((R / "scaling-mtk.json").read_text())}
    s = lambda x: f"{x:.2f} s"; ms = lambda x: f"{1e3*x:.2f} ms"
    L = ["| Model | Size | OpenDynamics: first result | then per run | ModelingToolkit: first result | then per run | Largest error |", "|---|---:|---:|---:|---:|---:|---:|"]
    for k in sorted(n):
        if k[0] == "warm-up": continue
        a, b = n[k], m.get(k)
        L.append(f"| {'Chain of stages' if k[0] == 'chain' else 'RLC ladder'} | {k[1]} | {s(a['assemble'] + a['native'] + a['first'])} | {ms(a['warm'])} | " + (f"{s(b['simplify'] + b['problem'] + b['first'])} | {ms(b['warm'])}" if b else "not measured | ") + f" | {max(a['error'], b['error'] if b else 0):.0e} |")
    return "\n".join(L)
if __name__ == "__main__": print(table())
