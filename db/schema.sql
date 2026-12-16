-- Application table, owned by "admin". The application (app_rw) has no DDL rights,
-- so the table is created here; it matches app/db.py.
CREATE TABLE IF NOT EXISTS items (
    id              serial PRIMARY KEY,
    title           varchar(200) NOT NULL,
    author          varchar(200) NOT NULL DEFAULT '',
    description     text         NOT NULL DEFAULT '',
    created_at      timestamp    NOT NULL DEFAULT (now() AT TIME ZONE 'utc'),
    attachment_key  varchar(300),
    attachment_name varchar(200),
    attachment_type varchar(100)
);
