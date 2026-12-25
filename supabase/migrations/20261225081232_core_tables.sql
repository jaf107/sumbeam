-- Every row belongs to one person, and nobody can read or change another person's rows.
-- Amounts are whole minor units (poisha, cents).

create table public.accounts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  type text not null check (type in ('cash', 'bank', 'wallet', 'card', 'savings', 'loan', 'investment')),
  tails text[] not null default '{}',
  senders text[] not null default '{}',
  aliases text[] not null default '{}',
  currency text not null default 'BDT' check (currency ~ '^[A-Z]{3}$'),
  opening_minor bigint,
  opening_at timestamptz,
  hidden boolean not null default false,
  created_at timestamptz not null default now(),
  unique (id, user_id)
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name text not null,
  position int not null default 0,
  hidden boolean not null default false,
  unique (id, user_id),
  unique (user_id, name)
);

-- The original message, with long card and account numbers masked before saving. Never edited.
create table public.messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  channel text not null,
  sender text not null,
  external_id text not null,
  received_at timestamptz not null,
  body text not null,
  created_at timestamptz not null default now(),
  unique (id, user_id),
  unique (user_id, channel, external_id)
);
create index messages_by_time on public.messages (user_id, received_at desc);

create table public.entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  kind text not null check (kind in ('spend', 'cash_withdrawal', 'card_payment', 'transfer', 'transfer_out', 'transfer_in', 'money_in', 'refund')),
  from_account uuid,
  to_account uuid,
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null default 'BDT' check (currency ~ '^[A-Z]{3}$'),
  taka_minor bigint,
  happened_at timestamptz not null,
  arrived_at timestamptz,
  party text,
  note text,
  source text not null default 'message' check (source in ('message', 'manual')),
  created_at timestamptz not null default now(),
  unique (id, user_id),
  foreign key (from_account, user_id) references public.accounts (id, user_id),
  foreign key (to_account, user_id) references public.accounts (id, user_id),
  check (from_account is distinct from to_account or from_account is null)
);
create index entries_by_time on public.entries (user_id, happened_at desc);
create index entries_from on public.entries (from_account, user_id);
create index entries_to on public.entries (to_account, user_id);

create table public.entry_messages (
  user_id uuid not null references auth.users (id) on delete cascade,
  entry_id uuid not null,
  message_id uuid not null,
  primary key (entry_id, message_id),
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete cascade,
  foreign key (message_id, user_id) references public.messages (id, user_id) on delete cascade
);
create index entry_messages_message on public.entry_messages (message_id, user_id);
create index entry_messages_user on public.entry_messages (user_id);

create table public.entry_categories (
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  entry_id uuid not null,
  category_id uuid not null,
  amount_minor bigint not null check (amount_minor > 0),
  primary key (entry_id, category_id),
  foreign key (entry_id, user_id) references public.entries (id, user_id) on delete cascade,
  foreign key (category_id, user_id) references public.categories (id, user_id) on delete cascade
);
create index entry_categories_category on public.entry_categories (category_id, user_id);
create index entry_categories_user on public.entry_categories (user_id);

-- Inbox questions and the person's answers. An answer can be cleared to undo it.
create table public.questions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  type text not null,
  key text not null,
  detail jsonb not null,
  answer jsonb,
  answered_at timestamptz,
  created_at timestamptz not null default now(),
  unique (user_id, key)
);

-- Gmail access. Tokens live in Vault, and only the server can see this table.
create table public.gmail_connections (
  user_id uuid primary key references auth.users (id) on delete cascade,
  email text not null,
  token_secret_id uuid not null,
  history_id text,
  last_synced_at timestamptz,
  last_error text,
  created_at timestamptz not null default now()
);

alter table public.accounts enable row level security;
alter table public.categories enable row level security;
alter table public.messages enable row level security;
alter table public.entries enable row level security;
alter table public.entry_messages enable row level security;
alter table public.entry_categories enable row level security;
alter table public.questions enable row level security;
alter table public.gmail_connections enable row level security;

revoke all on public.accounts, public.categories, public.messages, public.entries, public.entry_messages,
  public.entry_categories, public.questions, public.gmail_connections from anon, authenticated;

grant select, insert, update, delete on public.accounts, public.categories, public.entries, public.entry_categories to authenticated;
grant select on public.messages, public.entry_messages, public.questions to authenticated;
grant update (answer, answered_at) on public.questions to authenticated;
grant select, insert, update, delete on public.accounts, public.categories, public.messages, public.entries, public.entry_messages,
  public.entry_categories, public.questions, public.gmail_connections to service_role;

create policy own_rows on public.accounts for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_rows on public.categories for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_rows on public.entries for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy own_rows on public.entry_categories for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy read_own on public.messages for select to authenticated using (user_id = (select auth.uid()));
create policy read_own on public.entry_messages for select to authenticated using (user_id = (select auth.uid()));
create policy read_own on public.questions for select to authenticated using (user_id = (select auth.uid()));
create policy answer_own on public.questions for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy server_only on public.gmail_connections for all to authenticated using (false) with check (false);
