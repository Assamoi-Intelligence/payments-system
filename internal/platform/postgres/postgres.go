// Package postgres connects services to PostgreSQL through a pgx connection pool.
package postgres

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// NewPool creates a connection pool for the database at dsn, and checks that the
// database is reachable before returning
func NewPool(ctx context.Context, dsn string) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig(dsn)
	if err != nil {
		return nil, fmt.Errorf("postgres: parse dsn: %w", err)
	}
	// Pool sizing: a few warm connections, and a hard cap well below
	// Postgres's max_connections, so many replicas can share one server.
	cfg.MinConns = 2
	cfg.MaxConns = 10
	// Recycle connections now and then, so load rebalances after a failover.
	// The jitter stops every connection from reconnectiong at the same moment
	cfg.MaxConnLifetime = time.Hour
	cfg.MaxConnLifetimeJitter = 5 * time.Minute
	cfg.MaxConnIdleTime = 15 * time.Minute
	cfg.HealthCheckPeriod = 30 * time.Second

	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return nil, fmt.Errorf("postgres: create pool: %w", err)
	}

	// The pool connects lazily. Ping now, so a bad dsn or database that is
	// down fails at startup, instead of the first request
	pingCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	if err := pool.Ping(pingCtx); err != nil {
		pool.Close()
		return nil, fmt.Errorf("postgres ping %w", err)
	}
	return pool, nil
}
