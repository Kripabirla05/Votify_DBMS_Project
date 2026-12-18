# Votify DBMS Project

This package contains the DBMS documentation and SQL scripts available from the submitted project files.

## Files
- `Votify_DBMS_All_Phases_Combined.pdf` — combined Phase 1–4 project report.
- `Votify_DBMS_Phase_3_All_SQL.sql` — Phase 3 table creation, sample inserts, JOIN queries, constraint demonstrations, and lossless-join/FD checks extracted from the Phase 3 section of the report.
- `Votify_DBMS_Phase_4_All_SQL.sql` — supplied Phase 4 stored-program SQL script.

## MySQL run order
1. Open MySQL Workbench and run `Votify_DBMS_Phase_3_All_SQL.sql` from top to bottom for schema, sample data, and queries.
2. The Phase 3 section 9.2 statements are intentional negative constraint tests. Run them individually; constraint errors are expected demonstrations. Do not treat those expected errors as a failure of the regular schema setup.
3. Run `Votify_DBMS_Phase_4_All_SQL.sql` after Phase 3 has created and populated the Votify schema.

## Scope note
The available upload contains the combined report and Phase 4 SQL file. The Phase 3 SQL in this package is transcribed from the Phase 3 SQL sections of the combined report. This package does not include the React application source code or separate Phase 1/2 SQL exports because those files were not present in the supplied materials.
