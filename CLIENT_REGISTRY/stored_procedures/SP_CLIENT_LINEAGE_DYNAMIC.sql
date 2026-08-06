-- =============================================================================
-- Stored Procedure : CLIENT_REGISTRY.SP_CLIENT_LINEAGE_DYNAMIC
-- Purpose : Demonstrates how to dynamically resolve 'CLIENT_' || RULE_DOMAIN_CODE
--           as a table name at runtime — something a plain SQL view cannot do.
--
-- How it works:
--   1. Query SURVIVORSHIP for distinct RULE_DOMAIN_CODE values (only GR winners).
--   2. For each domain, build a SELECT statement that joins to the matching
--      CLIENT_<DOMAIN> table, using EXECUTE IMMEDIATE to run dynamic SQL.
--   3. Insert each result set into a temp table, then return it.
--
-- Returns   : A result set with REG_KEY, RULE_DOMAIN_CODE, SOURCE_SYSTEM_CODE,
--             CLIENT_ATTRIBUTE_ID, and ATTRIBUTE_DETAIL (VARIANT with all
--             domain-specific columns as key-value pairs).
--
-- Invoke    : CALL CLIENT_REGISTRY.SP_CLIENT_LINEAGE_DYNAMIC();
--
-- ⚠ Assumptions — same as CLIENT_LINEAGE view:
--   SURVIVORSHIP.SOURCE_SYSTEM_CODE
--   SURVIVORSHIP.UPDATED_DATE (tiebreaker — adjust as needed)
--   Domain tables are named exactly CLIENT_<RULE_DOMAIN_CODE>
--   Each domain table has a CLIENT_ATTRIBUTE_ID column as the FK
-- =============================================================================

CREATE OR REPLACE PROCEDURE CLIENT_REGISTRY.SP_CLIENT_LINEAGE_DYNAMIC()
RETURNS TABLE (
    REG_KEY              VARCHAR,
    RULE_DOMAIN_CODE     VARCHAR,
    CLIENT_ATTRIBUTE_ID  VARCHAR,
    SOURCE_SYSTEM_CODE   VARCHAR,
    ATTRIBUTE_DETAIL     VARIANT     -- domain-specific columns packed as JSON
)
LANGUAGE SNOWFLAKE SCRIPTING
AS
$$
DECLARE
    -- Collect distinct domain codes present in the winning rows
    domain_cursor CURSOR FOR
        SELECT DISTINCT RULE_DOMAIN_CODE
        FROM CLIENT_REGISTRY.SURVIVORSHIP
        WHERE GR_IND = TRUE
        ORDER BY RULE_DOMAIN_CODE;

    domain_code   VARCHAR;
    table_name    VARCHAR;
    dyn_sql       VARCHAR;
    res           RESULTSET;
BEGIN
    -- Temp table to accumulate rows from every domain
    CREATE OR REPLACE TEMPORARY TABLE tmp_lineage (
        REG_KEY              VARCHAR,
        RULE_DOMAIN_CODE     VARCHAR,
        CLIENT_ATTRIBUTE_ID  VARCHAR,
        SOURCE_SYSTEM_CODE   VARCHAR,
        ATTRIBUTE_DETAIL     VARIANT
    );

    -- ── Loop over each domain ─────────────────────────────────────────────
    FOR domain_rec IN domain_cursor DO
        domain_code := domain_rec.RULE_DOMAIN_CODE;

        -- Construct the target table name: CLIENT_NAME, CLIENT_ADDRESS, etc.
        table_name := 'CLIENT_REGISTRY.CLIENT_' || domain_code;

        -- Build a SELECT that:
        --   • de-duplicates GR_IND = TRUE ties (same QUALIFY logic as the view)
        --   • joins to the dynamic attribute table
        --   • packs all attribute-table columns into a VARIANT via OBJECT_CONSTRUCT(*)
        --
        -- OBJECT_CONSTRUCT(*) serialises every column of the joined attribute row
        -- into a JSON object, so the procedure stays generic regardless of how
        -- many columns each domain table has.
        dyn_sql :=
            'INSERT INTO tmp_lineage
             WITH GOLDEN AS (
                 SELECT REG_KEY, RULE_DOMAIN_CODE, CLIENT_ATTRIBUTE_ID, SOURCE_SYSTEM_CODE
                 FROM CLIENT_REGISTRY.SURVIVORSHIP
                 WHERE GR_IND = TRUE
                   AND RULE_DOMAIN_CODE = ''' || domain_code || '''
                 QUALIFY ROW_NUMBER() OVER (
                     PARTITION BY REG_KEY, RULE_DOMAIN_CODE
                     ORDER BY UPDATED_DATE DESC, CLIENT_ATTRIBUTE_ID DESC
                 ) = 1
             )
             SELECT
                 g.REG_KEY,
                 g.RULE_DOMAIN_CODE,
                 g.CLIENT_ATTRIBUTE_ID,
                 g.SOURCE_SYSTEM_CODE,
                 OBJECT_CONSTRUCT(d.*)  AS ATTRIBUTE_DETAIL
             FROM GOLDEN g
             JOIN ' || table_name || ' d
                 ON g.CLIENT_ATTRIBUTE_ID = d.CLIENT_ATTRIBUTE_ID';

        EXECUTE IMMEDIATE dyn_sql;

    END FOR;

    -- Return the accumulated result
    res := (SELECT * FROM tmp_lineage ORDER BY REG_KEY, RULE_DOMAIN_CODE);
    RETURN TABLE(res);
END;
$$;


-- =============================================================================
-- How to read ATTRIBUTE_DETAIL back out
-- =============================================================================
--
-- The VARIANT column holds all domain-specific fields as JSON, e.g.:
--
--   For NAME:
--     { "FIRST_NAME": "Jane", "LAST_NAME": "Doe", "NAME_TYPE_CODE": "LEGAL", ... }
--
--   For ADDRESS:
--     { "ADDRESS_LINE_1": "123 Main St", "CITY": "Toronto", "POSTAL_CODE": "M5H 2N2", ... }
--
-- Access individual fields with colon notation:
--
--   SELECT
--       REG_KEY,
--       RULE_DOMAIN_CODE,
--       SOURCE_SYSTEM_CODE,
--       ATTRIBUTE_DETAIL:FIRST_NAME::VARCHAR   AS FIRST_NAME,
--       ATTRIBUTE_DETAIL:LAST_NAME::VARCHAR    AS LAST_NAME,
--       ATTRIBUTE_DETAIL:ADDRESS_LINE_1::VARCHAR AS ADDRESS_LINE_1
--   FROM TABLE(CLIENT_REGISTRY.SP_CLIENT_LINEAGE_DYNAMIC())
--   WHERE RULE_DOMAIN_CODE = 'NAME';
