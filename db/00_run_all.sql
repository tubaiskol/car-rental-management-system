/* Rebuilds the local demo database, loads sample data, and runs the tests.
   Run this script with sqlcmd from the db directory. */
:setvar DbName "CarRentalDemo"
:setvar SqlDir "."

SET NOCOUNT OFF;
PRINT '##### Car Rental database run started: ' + CONVERT(varchar(19), SYSDATETIME(), 120)
    + ' | server ' + @@SERVERNAME + ' | ' + CAST(SERVERPROPERTY('ProductVersion') AS varchar(30));
GO
PRINT '##### 01_create_database';
:r $(SqlDir)/01_create_database.sql
PRINT '##### 02_tables';
:r $(SqlDir)/02_tables.sql
PRINT '##### 03_data';
:r $(SqlDir)/03_data.sql
-- If you split the data file, list every part here in load order, e.g.
-- :r $(SqlDir)/03b_data_orders.sql
PRINT '##### 04_functions';
:r $(SqlDir)/04_functions.sql
PRINT '##### 05_views';
:r $(SqlDir)/05_views.sql
PRINT '##### 06_procedures';
:r $(SqlDir)/06_procedures.sql
PRINT '##### 07_triggers';
:r $(SqlDir)/07_triggers.sql
PRINT '##### 08_indexes';
:r $(SqlDir)/08_indexes.sql
PRINT '##### 09_security';
:r $(SqlDir)/09_security.sql
PRINT '##### 10_tests';
:r $(SqlDir)/10_tests.sql
PRINT '##### 99_summary';
:r $(SqlDir)/99_summary.sql
PRINT '##### Car Rental database run finished: ' + CONVERT(varchar(19), SYSDATETIME(), 120);
GO
