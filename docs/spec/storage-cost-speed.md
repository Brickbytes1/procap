# Data storage, cost and app speed

As of 2026-12-11. Written for the two partners and the developers who take over the code.

## Summary

- **Words and records** (profiles, posts' text, thoughts, achievements, teams, chats, points) live in the Supabase Postgres database.
- **Photos and files** live in Supabase Storage.
- **Costs:** under ₹15,000 a month up to 2,000 users. They reach about ₹6 per user per month at scale, and video is the biggest cost.
- **Nothing is deleted on a timer** (decision of 2026-12-11), so the activity log grows without limit. The plan below keeps that growth cheap without losing any data.
- **The three next steps:** small photo versions, the feed saved on the phone, and moving old activity months to file storage.

## Where everything is stored

| What | Where | Size, roughly |
|---|---|---|
| Profile details, posts' text, thoughts, achievements (portfolio), teams, likes, comments, chat messages, points, boosts | Supabase Postgres database | 1–2 KB per row |
| Activity events (views, likes, time in feed, taps) | The same database, one table split by month | About 200 bytes per event, the fastest-growing data |
| Profile photos, post photos, chat photos, stories, bytes, company logos, tours, group covers, RERA documents | Supabase Storage, one bucket each | 150–400 KB per photo after the app shrinks it |
| Videos (reels, lessons) | Planned: Bunny Stream. Not built yet | 5–20 MB per minute at 480p |

Rules that apply everywhere:
- Every table has row-level security.
- Phone numbers live only where the app cannot read them.
- Money is stored in paise, and times in UTC.

## What it costs

This is the whole monthly bill for running ProCap, from `docs/spec/architecture.md`. It covers:
- Supabase (database, login, chat, functions)
- video and photo delivery on Bunny
- OTP text messages
- web hosting on Vercel
- AI tagging
- monitoring and map tiles
- a 10% buffer

It assumes half of all users open the app each day. One-time costs (store accounts, company setup) are listed separately in the architecture doc. Video is about half of every total.

| Users | ₹ per month | ₹ per user |
|---|---|---|
| 2,000 | 13,500 | 6.8 |
| 5,000 | 26,800 | 5.4 |
| 10,000 | 60,100 | 6.0 |
| 50,000 | 2,79,700 | 5.6 |
| 1 lakh | 6,00,300 | 6.0 |
| 10 lakh | 58,99,500 | 5.9 |

What drives it:
- **Video delivery** is the largest line at every size.
- **The database:** Supabase Pro starts at $25 a month with 8 GB of database disk included. Extra disk costs about $0.125 per GB a month (approximate, check the current Supabase pricing page).
- **Photo delivery:** Bunny's prices are about $0.01 per GB stored and $0.03 per GB delivered in Asia, several times cheaper than delivery from Supabase.

**Effect of keeping all data.** At 1 lakh users the activity log grows by about 1 GB a day. After a year that is about 400 GB of database disk, roughly ₹5,000 a month and rising. This is an estimate: measure the real growth once there are real users.

## Keeping storage costs down without deleting anything

1. **Move old activity months to file storage.** Each month older than 90 days is copied to a compressed file in Storage, with people's ids kept, and its database table is then dropped. Nothing is lost: the files can be read back or exported. Database disk costs about 6 times more per GB than file storage, so this is the biggest saving.
2. **Move photos to Bunny Storage and its CDN,** as the architecture plan says. Delivery gets cheaper, and files come from servers close to users in India. This needs a paid Bunny account.
3. **Make small versions of each photo on upload,** for example 320 px for the feed and lists. Today a list downloads full-size photos and shrinks them on the phone.
4. **Videos:** 480p by default, reels at most 60 seconds, data-saver mode on by default. These are already in the plan.

## Loading the app fast as data grows

Speed budgets from `CLAUDE.md`: a usable screen in under 2 seconds on a cheap Android phone, feed and chat in under 1 second on 4G, server responses under 300 ms.

Already in place:
- Every list loads 10–25 items at a time, with a cursor.
- Queries use indexes.
- Leaderboards and counts are worked out ahead of time by background jobs.
- Photos are drawn at the size shown on screen.
- Level rings load in one batched call per screen.
- Chats keep their last messages on the phone.

Still missing:
- **The feed saved on the phone:** the last feed shows instantly when the app opens and refreshes in the background, as chats already do.
- **Small photo versions** (step 3 above): the biggest speed gain on 4G and cheap phones.
- **A CDN for photos** (Bunny).
- **At about 1 lakh users:** a read-only copy of the database and a cache for popular feeds, as the architecture scaling plan says.

## Next steps and decisions needed

Recommended order:
1. Small photo versions on upload.
2. The feed saved on the phone.
3. Old activity months moved to file storage, ids kept.

Decisions needed:
- **Bunny account:** it's paid, so sign up only when you decide to.
- **Data export:** an admin-only export page, which BrickBytes wants later.
- **Deleted accounts:** they are still purged 30 days after the person asks, as India's DPDP Act requires. Keeping them would need a legal check first.
