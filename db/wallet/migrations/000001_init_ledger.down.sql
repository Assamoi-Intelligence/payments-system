begin;

drop view if exists account_balances;

drop table if exists entries;
drop table if exists transactions;
drop table if exists accounts;

drop function if exists forbid_ledger_changes();
drop function if exists check_transaction_balanced();

drop type if exists entry_direction;

commit;