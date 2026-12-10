-- Gives the profile's Team tab something to show on the demo project: a made-up team tree around the demo login
-- (+91 99999 00001). Suresh leads Pooja, who leads the demo person; under them Gaurav and Hemant, each with a team of
-- their own; and an invite from Nisha waiting. Everyone in it shows their team to everyone.
-- Written straight into the tables, past the Silver and Bronze checks, because demo people have few points.
-- Demo project only: psql "$DEMO_DB_URL" -v ON_ERROR_STOP=1 -f supabase/demo/demo_teams.sql

insert into public.team_links (leader_id, member_id, created_at, accepted_at)
select ('d0000000-0000-4000-8000-0000000000' || leader)::uuid, ('d0000000-0000-4000-8000-0000000000' || member)::uuid,
       now() - make_interval(days => days), case when accepted then now() - make_interval(days => days) end
from (values ('07', '10', 60, true), ('10', '01', 45, true), ('01', '19', 30, true), ('01', '21', 20, true),
             ('19', '23', 15, true), ('19', '31', 10, true), ('21', '27', 5, true), ('20', '01', 1, false))
     as links (leader, member, days, accepted)
on conflict do nothing;

insert into public.team_settings (user_id, visibility)
select ('d0000000-0000-4000-8000-0000000000' || person)::uuid, 'everyone'
from unnest(array['01', '07', '10', '19', '21', '23', '27', '31']) person
on conflict (user_id) do update set visibility = excluded.visibility;
