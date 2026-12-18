-- name: CreateAccount :one
insert into accounts (owner_id, name, currency, normal_balance)
values ($1, $2, $3, $4)
returning *;

-- name: GetAccount :one
select * from accounts
where id = $1;

-- name: ListAccountsByOwner :many
select * from accounts
where owner_id = @owner_id::uuid
order by created_at;

-- name: GetAccountBalance :one
select * from account_balances
where account_id = $1;

