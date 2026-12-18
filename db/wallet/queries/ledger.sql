-- name: CreateTransaction :one
insert into transactions (description)
values ($1)
returning *;

-- name: CreateEntry :one
insert into entries (transaction_id, account_id, direction, amount, currency)
values ($1, $2, $3, $4, $5)
returning *;

-- name: ListEntriesByAccount :many
-- Newest first, one page at a time: pass the last id you saw as before_id.
select * from entries
where account_id = @account_id and id < @before_id
order by id desc 
limit @page_size;