"""lib/game/questions.dart -> supabase/migrations/..._questions.sql"""
import re, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
src = (root / "lib/game/questions.dart").read_text(encoding="utf-8")
items = re.findall(r'^\s*"(.*)",\s*$', src, re.M)
out = ["-- Otomatik üretildi: python3 tool/gen_questions_sql.py", "insert into public.questions (id, body) values"]
rows = [f"  ({i}, '{q.replace(chr(39), chr(39)*2)}')" for i, q in enumerate(items)]
out.append(",\n".join(rows))
out.append("on conflict (id) do update set body = excluded.body;\n")
(root / "supabase/migrations/20261129000002_emukim_questions.sql").write_text("\n".join(out), encoding="utf-8")
print(len(items), "soru")
