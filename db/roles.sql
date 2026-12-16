-- Least-privilege roles. Safe to run again: it is also how passwords are rotated.
-- Passwords come from the environment (read from Secrets Manager), never from git.
--   admin  : owns the schema (DDL)
--   app_rw : the application, DML only
--   app_ro : reporting, SELECT only
\getenv admin_pw ADMIN_PW
\getenv rw_pw RW_PW
\getenv ro_pw RO_PW

SELECT 'CREATE ROLE admin LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'admin') \gexec
SELECT 'CREATE ROLE app_rw LOGIN CONNECTION LIMIT 50' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_rw') \gexec
SELECT 'CREATE ROLE app_ro LOGIN CONNECTION LIMIT 10' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_ro') \gexec
-- Metrics exporter: no password, peer authentication over the local socket only.
SELECT 'CREATE ROLE postgres_exporter LOGIN IN ROLE pg_monitor' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'postgres_exporter') \gexec

ALTER ROLE admin PASSWORD :'admin_pw';
ALTER ROLE app_rw PASSWORD :'rw_pw';
ALTER ROLE app_ro PASSWORD :'ro_pw';

REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO admin, app_rw, app_ro, postgres_exporter;

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT USAGE, CREATE ON SCHEMA public TO admin;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

-- Tables that admin creates from now on get the right grants automatically.
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public GRANT SELECT ON TABLES TO app_ro;
