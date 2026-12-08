-- Q&A: associates ask the community a question under a topic, others answer, everyone upvotes useful questions and
-- answers, and the asker marks one answer as the one that solved it. The Feed's Q&A pill lists them by Top, New or
-- Unsolved.

create table public.questions (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  topic text not null check (topic in ('rera_legal', 'home_loans', 'taxes_fees', 'rentals', 'land', 'society')),
  title text not null check (char_length(title) between 10 and 150 and title ~ '[^[:space:]]'),
  body text check (char_length(body) between 1 and 2000 and body ~ '[^[:space:]]'),
  -- Kept by the triggers below; nobody writes them directly.
  upvote_count integer not null default 0 check (upvote_count >= 0),
  answer_count integer not null default 0 check (answer_count >= 0),
  accepted_answer_id uuid,
  created_at timestamptz not null default now(),
  hidden_at timestamptz
);

create table public.answers (
  id uuid primary key default gen_random_uuid(),
  question_id uuid not null references public.questions (id) on delete cascade,
  author_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) between 1 and 2000 and body ~ '[^[:space:]]'),
  upvote_count integer not null default 0 check (upvote_count >= 0),
  created_at timestamptz not null default now(),
  hidden_at timestamptz
);

alter table public.questions
  add constraint questions_accepted_answer_fk foreign key (accepted_answer_id) references public.answers (id) on delete set null;

create table public.question_votes (
  question_id uuid not null references public.questions (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (question_id, user_id)
);

create table public.answer_votes (
  answer_id uuid not null references public.answers (id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (answer_id, user_id)
);

-- The three sorts, each by its own cursor: New (created_at, id), Top (upvote_count, created_at, id),
-- Unsolved (created_at, id among questions without an accepted answer). Topic filters use the same orders.
create index questions_new_idx on public.questions (created_at desc, id desc) where hidden_at is null;
create index questions_top_idx on public.questions (upvote_count desc, created_at desc, id desc) where hidden_at is null;
create index questions_unsolved_idx on public.questions (created_at desc, id desc)
  where hidden_at is null and accepted_answer_id is null;
create index questions_topic_idx on public.questions (topic, created_at desc, id desc) where hidden_at is null;
create index questions_author_idx on public.questions (author_id, created_at desc);
-- A question's answers: most upvoted first.
create index answers_question_idx on public.answers (question_id, upvote_count desc, created_at, id);
create index answers_author_idx on public.answers (author_id, created_at desc);
create index question_votes_user_idx on public.question_votes (user_id, created_at desc);
create index answer_votes_user_idx on public.answer_votes (user_id, created_at desc);

alter table public.questions enable row level security;
alter table public.answers enable row level security;
alter table public.question_votes enable row level security;
alter table public.answer_votes enable row level security;
revoke all on public.questions, public.answers, public.question_votes, public.answer_votes from anon, authenticated;
grant select, delete on public.questions, public.answers to authenticated;
grant insert (topic, title, body) on public.questions to authenticated;
grant insert (question_id, body) on public.answers to authenticated;
grant select, delete on public.question_votes, public.answer_votes to authenticated;
grant insert (question_id) on public.question_votes to authenticated;
grant insert (answer_id) on public.answer_votes to authenticated;

-- Profiles' own rule hides deleted and suspended people, so their questions and answers disappear with them.
create policy "Signed-in people see questions by people they can see" on public.questions for select to authenticated
  using (hidden_at is null and exists (select 1 from public.profiles p where p.id = questions.author_id));
create policy "People ask as themselves" on public.questions for insert to authenticated
  with check (author_id = (select auth.uid()));
create policy "People delete their own questions" on public.questions for delete to authenticated
  using (author_id = (select auth.uid()));

create policy "Signed-in people see answers on questions they can see" on public.answers for select to authenticated
  using (hidden_at is null
    and exists (select 1 from public.profiles p where p.id = answers.author_id)
    and exists (select 1 from public.questions q where q.id = answers.question_id));
create policy "People answer as themselves, on questions they can see" on public.answers for insert to authenticated
  with check (author_id = (select auth.uid()) and exists (select 1 from public.questions q where q.id = answers.question_id));
create policy "People delete their own answers" on public.answers for delete to authenticated
  using (author_id = (select auth.uid()));

-- Votes are private: a person sees only their own (to light up the button); totals are on the rows.
create policy "People see their own question votes" on public.question_votes for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People upvote questions they can see, not their own" on public.question_votes for insert to authenticated
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.questions q where q.id = question_votes.question_id and q.author_id <> (select auth.uid())));
create policy "People take back their own question votes" on public.question_votes for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "People see their own answer votes" on public.answer_votes for select to authenticated
  using (user_id = (select auth.uid()));
create policy "People upvote answers they can see, not their own" on public.answer_votes for insert to authenticated
  with check (user_id = (select auth.uid())
    and exists (select 1 from public.answers a where a.id = answer_votes.answer_id and a.author_id <> (select auth.uid())));
create policy "People take back their own answer votes" on public.answer_votes for delete to authenticated
  using (user_id = (select auth.uid()));

create trigger questions_rate_limit before insert on public.questions
  for each row execute function private.enforce_rate_limit('author_id', '10', '1 day');
create trigger answers_rate_limit before insert on public.answers
  for each row execute function private.enforce_rate_limit('author_id', '50', '1 day');
create trigger question_votes_rate_limit before insert on public.question_votes
  for each row execute function private.enforce_rate_limit('user_id', '300', '1 day');
create trigger answer_votes_rate_limit before insert on public.answer_votes
  for each row execute function private.enforce_rate_limit('user_id', '300', '1 day');

-------------------------------------------------------------------------------
-- Counters, and notifying the asker of a new answer.
-------------------------------------------------------------------------------
create function private.count_question_vote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.questions set upvote_count = upvote_count + 1 where id = new.question_id;
  else
    update public.questions set upvote_count = greatest(upvote_count - 1, 0) where id = old.question_id;
  end if;
  return null;
end;
$$;
revoke execute on function private.count_question_vote () from public;
create trigger question_votes_count after insert or delete on public.question_votes
  for each row execute function private.count_question_vote();

create function private.count_answer_vote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.answers set upvote_count = upvote_count + 1 where id = new.answer_id;
  else
    update public.answers set upvote_count = greatest(upvote_count - 1, 0) where id = old.answer_id;
  end if;
  return null;
end;
$$;
revoke execute on function private.count_answer_vote () from public;
create trigger answer_votes_count after insert or delete on public.answer_votes
  for each row execute function private.count_answer_vote();

create function private.count_answer()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    update public.questions set answer_count = answer_count + 1 where id = new.question_id;
    perform private.notify(
      (select q.author_id from public.questions q where q.id = new.question_id),
      'question_answered', jsonb_build_object('question_id', new.question_id), new.author_id, new.id);
  else
    update public.questions set answer_count = greatest(answer_count - 1, 0) where id = old.question_id;
  end if;
  return null;
end;
$$;
revoke execute on function private.count_answer () from public;
create trigger answers_count after insert or delete on public.answers
  for each row execute function private.count_answer();

-- The asker marks the answer that solved their question (or another one later). Notifies its author.
-- Errors: 'answer_not_found', 'not_your_question'.
create function public.accept_answer(target_answer uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := (select auth.uid());
  found_answer public.answers;
begin
  select a.* into found_answer from public.answers a
    join public.questions q on q.id = a.question_id
    where a.id = target_answer and a.hidden_at is null and q.hidden_at is null;
  if found_answer.id is null then
    raise exception 'answer_not_found' using errcode = 'P0002';
  end if;
  update public.questions set accepted_answer_id = target_answer
    where id = found_answer.question_id and author_id = me;
  if not found then
    raise exception 'not_your_question' using errcode = '42501';
  end if;
  perform private.notify(found_answer.author_id, 'answer_accepted',
    jsonb_build_object('question_id', found_answer.question_id), me, target_answer);
end;
$$;
revoke execute on function public.accept_answer (uuid) from public, anon;
grant execute on function public.accept_answer (uuid) to authenticated;
