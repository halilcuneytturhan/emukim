"""lib/game/questions.dart -> supabase/migrations/20261129000004_emukim_questions_v2.sql

Kimlik = Dart listesindeki sıra. Kategori kodu = QCat adı ('is_' -> 'is').
"""
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "lib/game/questions.dart").read_text(encoding="utf-8")
items = re.findall(r'Question\(\s*QCat\.(\w+),\s*"(.*?)",?\s*\)', src, re.S)
q = lambda t: t.replace("'", "''")
rows = [f"  ({i}, '{q(t)}', '{c.replace('_', '')}')" for i, (c, t) in enumerate(items)]
out = [
    "-- Otomatik üretildi: python3 tool/gen_questions_sql.py",
    "insert into public.questions (id, body, category) values",
    ",\n".join(rows),
    "on conflict (id) do update set body = excluded.body, category = excluded.category;\n",
]
(root / "supabase/migrations/20261129000004_emukim_questions_v2.sql").write_text("\n".join(out), encoding="utf-8")
print(len(items), "soru")
