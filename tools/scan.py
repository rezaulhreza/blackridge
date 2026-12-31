"""Finds two one-line traps in GDScript that compile but do the wrong thing.
1. `if a: if b: x` followed by `else` on the next line: the else belongs to the inner if.
2. `if a: if b: x; y`: y only runs when b is true. This one is a list to read, not always a fault."""
import glob, re
for p in sorted(glob.glob('src/**/*.gd', recursive=True)):
    L = [re.sub(r'"[^"]*"', '""', x) for x in open(p).read().split('\n')]
    for i, a in enumerate(L):
        b = L[i + 1] if i + 1 < len(L) else ''
        t = a
        for _ in range(4): t = re.sub(r'\([^()]*\)', '()', t)
        nested = re.match(r'(\t*)(?:if|elif|else|for)\b[^:]*:\s(?:.*?)\bif\b[^;]*?:\s', t)
        if nested and re.match(nested.group(1) + r'(else|elif)\b', b): print(f'ELSE  {p}:{i+1}')
        if re.search(r'\bif\b[^;]*?:\s+if\b[^;]*?:\s+[^;]*;\s*(?!\s*(return|break|continue)\s*$)\S', t): print(f'READ  {p}:{i+1}')
