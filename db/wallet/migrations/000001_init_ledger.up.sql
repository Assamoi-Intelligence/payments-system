
begin;

-- Debit or credit: two sides of every entry.
create type entry_direction as enum ('debit', 'credit');

-- An account is anything that holds money.
create table accounts (
    id                  uuid            primary key default gen_random_uuid(),
    owner_id            uuid,
    name                text            not null check (name <> ''),
    currency            text            not null check (currency ~ '^[A-Z]{3}$'),
    normal_balance      entry_direction not null,
    created_at          timestamptz     not null default now(),
    unique (id, currency)
);

create index accounts_owner_id_idx on accounts (owner_id);

-- The journal: one row per movement of money.
create table transactions (
    id              uuid        primary key default gen_random_uuid(),
    description     text        not null,
    created_at      timestamptz not null default now()
);

-- One line of a transaction.
create table entries (
    id                  bigint generated always as identity primary key,
    transaction_id      uuid                not null references transactions (id),
    account_id          uuid                not null,
    direction           entry_direction     not null,
    amount              bigint              not null check (amount > 0),
    currency            text                not null,
    created_at          timestamptz         not null default now(),

    foreign key (account_id, currency)
        references accounts (id, currency)
);

create index entries_transaction_id_idx on entries (transaction_id);
create index entries_account_id_idx on entries (account_id);

-- Check that every transaction has entries and is balanced.
create function check_transaction_balanced()
returns trigger
language plpgsql
as $$
declare
    tx_id uuid;
begin
    if TG_TABLE_NAME = 'transactions' then
        tx_id := NEW.id;
    else
        tx_id := NEW.transaction_id;
    end if;

    if not exists (
        select 1
        from entries
        where transaction_id = tx_id
    ) then
        raise exception 'transaction % has no entries', tx_id
            using errcode = 'check_violation';
    end if;

    if exists (
        select 1
        from entries
        where transaction_id = tx_id
        group by currency
        having sum(
            case direction
                when 'debit' then amount
                else -amount
            end
        ) <> 0
    ) then
        raise exception 'transaction % is not balanced', tx_id
            using errcode = 'check_violation';
    end if;

    return null;
end;
$$;

create constraint trigger transactions_balanced
    after insert on transactions
    deferrable initially deferred
    for each row
    execute function check_transaction_balanced();

create constraint trigger entries_balanced
    after insert on entries
    deferrable initially deferred
    for each row
    execute function check_transaction_balanced();

-- The ledger is append-only.
create function forbid_ledger_changes()
returns trigger
language plpgsql
as $$
begin
    raise exception
        '% is append-only, post a reversing transaction instead',
        TG_TABLE_NAME
        using errcode = 'restrict_violation';
end;
$$;

create trigger transactions_append_only
    before update or delete on transactions
    for each row
    execute function forbid_ledger_changes();

create trigger entries_append_only
    before update or delete on entries
    for each row
    execute function forbid_ledger_changes();

-- Balances are derived from entries, never stored.
create view account_balances as
select
    a.id as account_id,
    a.name,
    a.currency,
    coalesce(
        sum(
            case
                when e.direction = a.normal_balance then e.amount
                else -e.amount
            end
        ),
        0
    )::bigint as balance
from accounts a
left join entries e on e.account_id = a.id
group by
    a.id,
    a.name,
    a.currency,
    a.normal_balance;

commit;
