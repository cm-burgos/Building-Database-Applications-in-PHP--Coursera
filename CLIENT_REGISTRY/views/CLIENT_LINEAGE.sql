-- =============================================================================
-- View : CLIENT_REGISTRY.CLIENT_LINEAGE
-- Purpose : Exposes the winning (golden-record) attribute for every client
--           per domain, together with the source-system lineage that
--           contributed each winning value.
--
-- Grain   : One row per (REG_KEY, RULE_DOMAIN_CODE)
--           A client with NAME + ADDRESS + CITIZENSHIP domains will therefore
--           produce three rows.
--
-- Lineage : The SOURCE_SYSTEM_CODE column (and SOURCE_CLIENT_ID when present)
--           carried on each SURVIVORSHIP row identifies WHICH source system
--           "won" the survivorship battle for that attribute domain.
--
-- Assumptions / things you must verify against your real DDL
-- (marked with ⚠ below):
--   ⚠  SURVIVORSHIP.SOURCE_SYSTEM_CODE  – source that contributed the record
--   ⚠  SURVIVORSHIP.SOURCE_CLIENT_ID    – that source system's own client id
--   ⚠  CLIENT_NAME column names         – FIRST_NAME, LAST_NAME, etc.
--   ⚠  CLIENT_ADDRESS column names      – ADDRESS_LINE_1, CITY, etc.
--   ⚠  CLIENT_CITIZENSHIP column names  – CITIZENSHIP_COUNTRY_CODE, etc.
--   ⚠  RULE_DOMAIN_CODE literal values  – 'NAME', 'ADDRESS', 'CITIZENSHIP'
-- =============================================================================

CREATE OR REPLACE VIEW CLIENT_REGISTRY.CLIENT_LINEAGE AS

-- ── Step 1: isolate only the winning survivorship rows ──────────────────────
WITH GOLDEN AS (
    SELECT
        REG_KEY,
        RULE_DOMAIN_CODE,
        CLIENT_ATTRIBUTE_ID,
        SOURCE_SYSTEM_CODE,          -- ⚠ adjust if named differently
        SOURCE_CLIENT_ID             -- ⚠ remove/rename if not present
    FROM CLIENT_REGISTRY.SURVIVORSHIP
    WHERE GR_IND = TRUE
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

-- Add further UNION ALL blocks here for each additional RULE_DOMAIN_CODE
-- (e.g. TAX_ID, PHONE, EMAIL, DATE_OF_BIRTH, etc.)
;
