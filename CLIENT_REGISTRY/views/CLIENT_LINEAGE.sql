-- =============================================================================
-- View : CLIENT_REGISTRY.CLIENT_LINEAGE
-- Purpose : Exposes the winning (golden-record) attribute for every client
--           per domain, together with the source-system lineage that
--           contributed each winning value.
--
-- Grain   : One row per (REG_KEY, RULE_DOMAIN_CODE)
--           A client with NAME + ADDRESS + CITIZENSHIP domains produces
--           three rows.
--
-- Tie-break: When multiple rows share GR_IND = TRUE for the same
--           (REG_KEY, RULE_DOMAIN_CODE), the GOLDEN CTE keeps only the one
--           with the highest UPDATED_DATE (most-recently confirmed winner).
--           ⚠ Replace UPDATED_DATE with whatever timestamp/priority column
--             your SURVIVORSHIP table actually carries, or use CLIENT_ATTRIBUTE_ID
--             for a deterministic but arbitrary tie-break.
--
-- Lineage : SOURCE_SYSTEM_CODE (and SOURCE_CLIENT_ID when present) carried on
--           each SURVIVORSHIP row identifies WHICH source system won that domain.
--
-- Dynamic table names: Standard SQL resolves table names at parse time, not
--           runtime, so FROM 'CLIENT_' || RULE_DOMAIN_CODE is not possible in
--           a plain view. The UNION ALL blocks below are the SQL-native
--           equivalent: each branch handles one domain value and statically
--           names its attribute table.
--           See stored_procedures/SP_CLIENT_LINEAGE_DYNAMIC.sql for a Snowflake
--           Scripting procedure that builds and executes the SQL dynamically,
--           which may be useful if your domain list grows and changes often.
--
-- ⚠ Assumptions — verify all of these against your real DDL:
--   SURVIVORSHIP.SOURCE_SYSTEM_CODE
--   SURVIVORSHIP.SOURCE_CLIENT_ID    (remove if absent)
--   SURVIVORSHIP.UPDATED_DATE        (replace with your tiebreaker column)
--   CLIENT_NAME      column names: FIRST_NAME, LAST_NAME, MIDDLE_NAME, etc.
--   CLIENT_ADDRESS   column names: ADDRESS_LINE_1, CITY, POSTAL_CODE, etc.
--   CLIENT_CITIZENSHIP column names: CITIZENSHIP_COUNTRY_CODE, etc.
--   RULE_DOMAIN_CODE literal values: 'NAME', 'ADDRESS', 'CITIZENSHIP'
-- =============================================================================

CREATE OR REPLACE VIEW CLIENT_REGISTRY.CLIENT_LINEAGE AS

-- ── Step 1: one winning survivorship row per (REG_KEY, RULE_DOMAIN_CODE) ────
--
--   QUALIFY drops any duplicate GR_IND = TRUE rows that may exist for the same
--   client + domain. The ORDER BY picks which duplicate to keep.
--   ⚠ Adjust the ORDER BY to match your tiebreaker logic:
--       UPDATED_DATE DESC     → keep the most recently updated winner
--       CONFIDENCE_SCORE DESC → keep the highest-confidence winner
--       CLIENT_ATTRIBUTE_ID   → deterministic but arbitrary (last resort)
WITH GOLDEN AS (
    SELECT
        REG_KEY,
        RULE_DOMAIN_CODE,
        CLIENT_ATTRIBUTE_ID,
        SOURCE_SYSTEM_CODE,          -- ⚠ adjust if named differently
        SOURCE_CLIENT_ID             -- ⚠ remove/rename if not present
    FROM CLIENT_REGISTRY.SURVIVORSHIP
    WHERE GR_IND = TRUE
    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY REG_KEY, RULE_DOMAIN_CODE
        ORDER BY UPDATED_DATE DESC, CLIENT_ATTRIBUTE_ID DESC  -- ⚠ adjust tiebreaker
    ) = 1
)

-- ── NAME domain ─────────────────────────────────────────────────────────────
SELECT
    g.REG_KEY,
    g.RULE_DOMAIN_CODE,
    g.CLIENT_ATTRIBUTE_ID,

    -- Lineage: tells you WHERE this winning value came from
    g.SOURCE_SYSTEM_CODE,
    g.SOURCE_CLIENT_ID,              -- ⚠ remove if not present

    -- Name attributes                ⚠ adjust column names to match CLIENT_NAME
    n.FIRST_NAME,
    n.MIDDLE_NAME,
    n.LAST_NAME,
    n.NAME_PREFIX,                   -- ⚠ remove if not in your table
    n.NAME_SUFFIX,                   -- ⚠ remove if not in your table
    n.NAME_TYPE_CODE,                -- ⚠ e.g. LEGAL / PREFERRED / ALIAS

    -- Nulls for columns belonging to other domains
    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_1,
    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_2,
    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_3,
    CAST(NULL AS VARCHAR)            AS CITY,
    CAST(NULL AS VARCHAR)            AS STATE_PROVINCE_CODE,
    CAST(NULL AS VARCHAR)            AS POSTAL_CODE,
    CAST(NULL AS VARCHAR)            AS COUNTRY_CODE,
    CAST(NULL AS VARCHAR)            AS ADDRESS_TYPE_CODE,

    CAST(NULL AS VARCHAR)            AS CITIZENSHIP_COUNTRY_CODE,
    CAST(NULL AS VARCHAR)            AS CITIZENSHIP_STATUS_CODE,
    CAST(NULL AS DATE)               AS CITIZENSHIP_EFFECTIVE_DATE,
    CAST(NULL AS DATE)               AS CITIZENSHIP_EXPIRY_DATE

FROM GOLDEN g
JOIN CLIENT_REGISTRY.CLIENT_NAME n
    ON g.CLIENT_ATTRIBUTE_ID = n.CLIENT_ATTRIBUTE_ID  -- ⚠ verify FK column name
WHERE g.RULE_DOMAIN_CODE = 'NAME'                     -- ⚠ verify literal value

UNION ALL

-- ── ADDRESS domain ───────────────────────────────────────────────────────────
SELECT
    g.REG_KEY,
    g.RULE_DOMAIN_CODE,
    g.CLIENT_ATTRIBUTE_ID,

    g.SOURCE_SYSTEM_CODE,
    g.SOURCE_CLIENT_ID,

    CAST(NULL AS VARCHAR)            AS FIRST_NAME,
    CAST(NULL AS VARCHAR)            AS MIDDLE_NAME,
    CAST(NULL AS VARCHAR)            AS LAST_NAME,
    CAST(NULL AS VARCHAR)            AS NAME_PREFIX,
    CAST(NULL AS VARCHAR)            AS NAME_SUFFIX,
    CAST(NULL AS VARCHAR)            AS NAME_TYPE_CODE,

    -- Address attributes             ⚠ adjust column names to match CLIENT_ADDRESS
    a.ADDRESS_LINE_1,
    a.ADDRESS_LINE_2,
    a.ADDRESS_LINE_3,                -- ⚠ remove if not in your table
    a.CITY,
    a.STATE_PROVINCE_CODE,
    a.POSTAL_CODE,
    a.COUNTRY_CODE,
    a.ADDRESS_TYPE_CODE,             -- ⚠ e.g. HOME / WORK / MAILING

    CAST(NULL AS VARCHAR)            AS CITIZENSHIP_COUNTRY_CODE,
    CAST(NULL AS VARCHAR)            AS CITIZENSHIP_STATUS_CODE,
    CAST(NULL AS DATE)               AS CITIZENSHIP_EFFECTIVE_DATE,
    CAST(NULL AS DATE)               AS CITIZENSHIP_EXPIRY_DATE

FROM GOLDEN g
JOIN CLIENT_REGISTRY.CLIENT_ADDRESS a
    ON g.CLIENT_ATTRIBUTE_ID = a.CLIENT_ATTRIBUTE_ID  -- ⚠ verify FK column name
WHERE g.RULE_DOMAIN_CODE = 'ADDRESS'                  -- ⚠ verify literal value

UNION ALL

-- ── CITIZENSHIP domain ───────────────────────────────────────────────────────
SELECT
    g.REG_KEY,
    g.RULE_DOMAIN_CODE,
    g.CLIENT_ATTRIBUTE_ID,

    g.SOURCE_SYSTEM_CODE,
    g.SOURCE_CLIENT_ID,

    CAST(NULL AS VARCHAR)            AS FIRST_NAME,
    CAST(NULL AS VARCHAR)            AS MIDDLE_NAME,
    CAST(NULL AS VARCHAR)            AS LAST_NAME,
    CAST(NULL AS VARCHAR)            AS NAME_PREFIX,
    CAST(NULL AS VARCHAR)            AS NAME_SUFFIX,
    CAST(NULL AS VARCHAR)            AS NAME_TYPE_CODE,

    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_1,
    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_2,
    CAST(NULL AS VARCHAR)            AS ADDRESS_LINE_3,
    CAST(NULL AS VARCHAR)            AS CITY,
    CAST(NULL AS VARCHAR)            AS STATE_PROVINCE_CODE,
    CAST(NULL AS VARCHAR)            AS POSTAL_CODE,
    CAST(NULL AS VARCHAR)            AS COUNTRY_CODE,
    CAST(NULL AS VARCHAR)            AS ADDRESS_TYPE_CODE,

    -- Citizenship attributes         ⚠ adjust column names to match CLIENT_CITIZENSHIP
    c.CITIZENSHIP_COUNTRY_CODE,
    c.CITIZENSHIP_STATUS_CODE,       -- ⚠ e.g. ACTIVE / RENOUNCED / DUAL
    c.EFFECTIVE_DATE                 AS CITIZENSHIP_EFFECTIVE_DATE,
    c.EXPIRY_DATE                    AS CITIZENSHIP_EXPIRY_DATE

FROM GOLDEN g
JOIN CLIENT_REGISTRY.CLIENT_CITIZENSHIP c
    ON g.CLIENT_ATTRIBUTE_ID = c.CLIENT_ATTRIBUTE_ID  -- ⚠ verify FK column name
WHERE g.RULE_DOMAIN_CODE = 'CITIZENSHIP'              -- ⚠ verify literal value

-- ── Add further UNION ALL blocks for additional domains ──────────────────────
-- Pattern:
--   SELECT g.REG_KEY, g.RULE_DOMAIN_CODE, g.CLIENT_ATTRIBUTE_ID,
--          g.SOURCE_SYSTEM_CODE, g.SOURCE_CLIENT_ID,
--          CAST(NULL AS VARCHAR) AS FIRST_NAME, ... (all other domain columns)
--          x.<domain_column_1>, x.<domain_column_2>, ...
--   FROM GOLDEN g
--   JOIN CLIENT_REGISTRY.CLIENT_<DOMAIN> x
--       ON g.CLIENT_ATTRIBUTE_ID = x.CLIENT_ATTRIBUTE_ID
--   WHERE g.RULE_DOMAIN_CODE = '<DOMAIN>'
;
