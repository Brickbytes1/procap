"""Local stack only: gives the people you follow (and you) live stories, so the stories row on Home has something to
show. Stories last 24 hours, so run it again whenever they have run out; it clears the old demo stories first.

    python supabase/demo/demo_stories.py <your user id>

Reuses the post photos already in local storage (from demo_local.py). Needs Docker (container supabase_db_procap)
and the local Supabase stack. Uses only the Python standard library.
"""

import sys
import urllib.request
import uuid

from demo_local import API_URL, SERVICE_KEY, psql


def download_post_photo(author: str, photo_id: str) -> bytes:
    return urllib.request.urlopen(f"{API_URL}/storage/v1/object/public/post-photos/{author}/{photo_id}").read()


def upload_story(path: str, data: bytes) -> None:
    request = urllib.request.Request(
        f"{API_URL}/storage/v1/object/stories/{path}", data=data, method="POST",
        headers={"apikey": SERVICE_KEY, "Authorization": f"Bearer {SERVICE_KEY}", "Content-Type": "image/jpeg",
                 "x-upsert": "true"})
    urllib.request.urlopen(request).read()


def main() -> None:
    me = sys.argv[1]
    uuid.UUID(me)
    photos = [line.split("|") for line in psql(
        "select author_id, photos->0->>'id' from public.posts where photos <> '[]' order by created_at desc limit 20;"
    ).split()]
    followed = psql(f"select followee_id from public.follows where follower_id = '{me}' order by created_at;").split()
    if not photos or not followed:
        sys.exit("Load the demo first (demo_local.py): no post photos or nobody followed.")

    # The people you follow get one story each, the first two get a second; you get one too. The last person's
    # are already seen, so the row shows both a bright outline and a faded one.
    authors = [*followed, *followed[:2], me]
    sql = ["delete from public.stories where author_id in (" + ", ".join(f"'{a}'" for a in {*authors}) + ");"]
    for index, author in enumerate(authors):
        story_id = uuid.uuid4()
        path = f"{author}/{story_id}.jpg"
        upload_story(path, download_post_photo(*photos[index % len(photos)]))
        sql.append(f"insert into public.stories (id, author_id, media_path, created_at, expires_at) values "
                   f"('{story_id}', '{author}', '{path}', now() - interval '{index * 40} minutes', "
                   f"now() - interval '{index * 40} minutes' + interval '24 hours');")
        if author == followed[-1]:
            sql.append(f"insert into public.story_views (story_id, viewer_id) values ('{story_id}', '{me}');")
    psql("begin;\n" + "\n".join(sql) + "\ncommit;")
    print(f"{len(authors)} stories added.")


if __name__ == "__main__":
    main()
