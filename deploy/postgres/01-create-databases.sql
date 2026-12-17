-- Runs once, when the Postgres data volume is first created.
-- Once database per service: each service owns its data
create database wallet;
create database auth;
create database transfer;