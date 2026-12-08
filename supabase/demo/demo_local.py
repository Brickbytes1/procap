"""Local stack only: loads demo_data.sql onto the person already signed in with test number 919999900001, then
adds photos (profile photos, post photos, bytes) so every screen has something to show.

    python supabase/demo/demo_local.py <your user id> <folder with me.jpg and p01.jpg ... p10.jpg>

Run it once on a local database that has no demo data yet (`supabase db reset` clears it). Needs Docker
(container supabase_db_procap) and the local Supabase stack. Uses only the Python standard library.
"""

import json
import re
import secrets
import subprocess
import sys
import urllib.request
import uuid
from pathlib import Path

DB_CONTAINER = "supabase_db_procap"
API_URL = "http://127.0.0.1:57321"
# The local stack's well-known demo service key (the same on every machine; never a real project's key).
SERVICE_KEY = (
    "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImV4cCI6"
    "MTk4MzgxMjk5Nn0.EGIM96RAZx35lJzdJsyH-qQwv8Hdp7fsn3W0YpN81IU"
)
DEMO_PERSON = "d0000000-0000-4000-8000-000000000001"
HERE = Path(__file__).parent


def person(n: int) -> str:
    return f"d0000000-0000-4000-8000-{n:012d}"


def post(n: int) -> str:
    return f"d1000000-0000-4000-8000-{n:012d}"


def psql(sql: str) -> str:
    result = subprocess.run(
        ["docker", "exec", "-i", DB_CONTAINER, "psql", "-U", "postgres", "-v", "ON_ERROR_STOP=1", "-qAt"],
        input=sql.encode(), capture_output=True, check=False)
    if result.returncode != 0:
        sys.exit(result.stderr.decode())
    return result.stdout.decode()


def demo_sql(me: str) -> str:
    sql = (HERE / "demo_data.sql").read_text(encoding="utf-8")
    # The demo person already exists as you: no new sign-in or profile row for them.
    sql = sql.replace(f"  ('{DEMO_PERSON}', '919999900001'),\n", "")
    sql = re.sub(rf"  \('{DEMO_PERSON}', 'Aarav Mehta'[^\n]*\n", "", sql)
    sql = sql.replace(DEMO_PERSON, me).replace("Aarav", "Navya")
    # A direct chat's key lists its two people in sorted order, as start_direct_conversation builds it.
    return re.sub(r"'([0-9a-f-]{36}):([0-9a-f-]{36})'", lambda m: "'" + ":".join(sorted(m.groups())) + "'", sql)


def jpeg_size(data: bytes) -> tuple[int, int]:
    """Width and height from the JPEG's frame header."""
    i = 2
    while i < len(data):
        marker, length = data[i + 1], int.from_bytes(data[i + 2:i + 4], "big")
        if 0xC0 <= marker <= 0xCF and marker not in (0xC4, 0xC8, 0xCC):
            return int.from_bytes(data[i + 7:i + 9], "big"), int.from_bytes(data[i + 5:i + 7], "big")
        i += 2 + length
    raise ValueError("not a JPEG")


def upload(bucket: str, path: str, data: bytes) -> None:
    request = urllib.request.Request(
        f"{API_URL}/storage/v1/object/{bucket}/{path}", data=data, method="POST",
        headers={"apikey": SERVICE_KEY, "Authorization": f"Bearer {SERVICE_KEY}", "Content-Type": "image/jpeg",
                 "x-upsert": "true", "cache-control": "max-age=31536000"})
    urllib.request.urlopen(request).read()


def main() -> None:
    me, photos = sys.argv[1], Path(sys.argv[2])
    uuid.UUID(me)
    psql(demo_sql(me))
    psql(f"""update public.profiles set verified = true, headline = 'Residential broker · Jaipur West',
      bio = 'Plots, resale flats and home loans across Jaipur. Site visits every weekend.',
      company_name = 'Jain Realty', skills = '{{Plots,Resale flats,Home loans}}', experience_years = 6,
      education = 'B.Com, University of Rajasthan' where id = '{me}';""")

    sql = []
    # Profile photos: yours from the folder; the made-up associates' from free stock portraits (demo_photos.txt).
    upload("avatars", f"{me}/avatar", (photos / "me.jpg").read_bytes())
    sql.append(f"update public.profiles set avatar_path = '{me}/avatar' where id = '{me}';")
    for line in (HERE / "demo_photos.txt").read_text().splitlines():
        if " avatar " not in line or line.startswith(("#", DEMO_PERSON)):
            continue
        who, _, url = line.split()
        url = url.replace("w=1200", "w=512").replace("h=1200", "h=512")
        upload("avatars", f"{who}/avatar", urllib.request.urlopen(url).read())
        sql.append(f"update public.profiles set avatar_path = '{who}/avatar' where id = '{who}';")

    # Post photos: one per post; the full photo and its preview are the same file here.
    photo_posts = [1, 2, 5, 6, 13, 14, 9, 18, 4, 11, 7, 15]
    for index, number in enumerate(photo_posts):
        data = (photos / f"p{index % 10 + 1:02d}.jpg").read_bytes()
        width, height = jpeg_size(data)
        author = psql(f"select author_id from public.posts where id = '{post(number)}'").strip()
        photo_id = secrets.token_hex(16)
        upload("post-photos", f"{author}/{photo_id}", data)
        upload("post-photos", f"{author}/{photo_id}-preview", data)
        entry = json.dumps([{"id": photo_id, "width": width, "height": height}])
        sql.append(f"update public.posts set photos = '{entry}' where id = '{post(number)}';")

    # Bytes for six associates, live for the next day.
    shapes = ["blob", "star", "arch", "ticket", "burst", "blob"]
    for index, who in enumerate([person(n) for n in (2, 4, 5, 6, 8, 10)]):
        path = f"{who}/{uuid.uuid4()}.jpg"
        upload("bytes", path, (photos / f"p{(index + 3) % 10 + 1:02d}.jpg").read_bytes())
        sql.append(f"insert into public.bytes (author_id, media_path, shape, created_at, expires_at) values "
                   f"('{who}', '{path}', '{shapes[index]}', now() - interval '{index} hours', "
                   f"now() - interval '{index} hours' + interval '24 hours');")

    psql("begin;\n" + "\n".join(sql) + "\ncommit;")
    print("Demo data loaded.")


if __name__ == "__main__":
    main()
