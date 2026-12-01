-- How long the platform took to get both jails ready, in ms, less the bots' own setup time
-- (Phase 10 health metrics). NULL for results recorded before this, and for matches that
-- never reached a jail.
ALTER TABLE results ADD COLUMN start_ms INTEGER;
