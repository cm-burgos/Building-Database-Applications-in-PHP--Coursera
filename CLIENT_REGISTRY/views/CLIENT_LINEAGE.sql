-- =============================================================================
-- View : CLIENT_REGISTRY.CLIENT_LINEAGE
-- Purpose : Exposes the winning (golden-record) attributes for every client
--           per domain, together with the source-system lineage that
--           contributed each winning value.
--
-- Grain   : One row per winning CLIENT_ATTRIBUTE_ID
--           A client with two winning NAME records produces two NAME rows.
--
-- Lineage : SOURCE_SYSTEM_CODE (and SOURCE_CLIENT_ID when present) identifies
--           which source system won that attribute.
--
-- ⚠ Assumptions — verify all of these against your real DDL:
--   SURVIVORSHIP.SOURCE_SYSTEM_CODE
--   SURVIVORSHIP.SOURCE_CLIENT_ID    (remove if absent)
--   CLIENT_NAME      column names: FIRST_NAME, LAST_NAME, MIDDLE_NAME, etc.
--   CLIENT_ADDRESS   column names: ADDRESS_LINE_1, CITY, POSTAL_CODE, etc.
--   CLIENT_CITIZENSHIP column names: CITIZENSHIP_COUNTRY_CODE, etc.
--   RULE_DOMAIN_CODE literal values: 'NAME', 'ADDRESS', 'CITIZENSHIP'
-- =============================================================================

CREATE OR REPLACE VIEW CLIENT_REGISTRY.CLIENT_LINEAGE AS

-- ── CTE 1: all distinct winning CLIENT_ATTRIBUTE_IDs ────────────────────────
WITH GOLDEN AS (
    SELECT DISTINCT
        CLIENT_ATTRIBUTE_ID,
        REG_KEY,
        RULE_DOMAIN_CODE,
        SOURCE_SYSTEM_CODE,          -- ⚠ adjust if named differently
        SOURCE_CLIENT_ID             -- ⚠ remove/rename if not present
    FROM CLIENT_REGISTRY.SURVIVORSHIP
    WHERE GR_IND = TRUE
),

-- ── CTE 2: join each domain to its attribute table ───────────────────────────
--    Each branch filters GOLDEN to one domain and joins the matching table.
--    Columns belonging to other domains are NULL in that branch — the final
--    SELECT below picks only the columns you actually want to expose.
LINEAGE AS (

    -- NAME domain
    SELECT
        g.REG_KEY,
        g.RULE_DOMAIN_CODE,
        g.CLIENT_ATTRIBUTE_ID,
        g.SOURCE_SYSTEM_CODE,
        g.SOURCE_CLIENT_ID,          -- ⚠ remove if not present
        n.FIRST_NAME,
        n.MIDDLE_NAME,
        n.LAST_NAME,
        n.NAME_PREFIX,               -- ⚠ remove if not in your table
        n.NAME_SUFFIX,               -- ⚠ remove if not in your table
        n.NAME_TYPE_CODE,            -- ⚠ e.g. LEGAL / PREFERRED / ALIAS
        CAST(NULL AS VARCHAR)        AS ADDRESS_LINE_1,
        CAST(NULL AS VARCHAR)        AS ADDRESS_LINE_2,
        CAST(NULL AS VARCHAR)        AS CITY,
        CAST(NULL AS VARCHAR)        AS STATE_PROVINCE_CODE,
        CAST(NULL AS VARCHAR)        AS POSTAL_CODE,
        CAST(NULL AS VARCHAR)        AS COUNTRY_CODE,
        CAST(NULL AS VARCHAR)        AS ADDRESS_TYPE_CODE,
        CAST(NULL AS VARCHAR)        AS CITIZENSHIP_COUNTRY_CODE,
        CAST(NULL AS VARCHAR)        AS CITIZENSHIP_STATUS_CODE,
        CAST(NULL AS DATE)           AS CITIZENSHIP_EFFECTIVE_DATE,
        CAST(NULL AS DATE)           AS CITIZENSHIP_EXPIRY_DATE
    FROM GOLDEN g
    JOIN CLIENT_REGISTRY.CLIENT_NAME n
        ON g.CLIENT_ATTRIBUTE_ID = n.CLIENT_ATTRIBUTE_ID
    WHERE g.RULE_DOMAIN_CODE = 'NAME'

    UNION ALL

    -- ADDRESS domain
    SELECT
        g.REG_KEY,
        g.RULE_DOMAIN_CODE,
        g.CLIENT_ATTRIBUTE_ID,
        g.SOURCE_SYSTEM_CODE,
        g.SOURCE_CLIENT_ID,
        CAST(NULL AS VARCHAR)        AS FIRST_NAME,
        CAST(NULL AS VARCHAR)        AS MIDDLE_NAME,
        CAST(NULL AS VARCHAR)        AS LAST_NAME,
        CAST(NULL AS VARCHAR)        AS NAME_PREFIX,
        CAST(NULL AS VARCHAR)        AS NAME_SUFFIX,
        CAST(NULL AS VARCHAR)        AS NAME_TYPE_CODE,
        a.ADDRESS_LINE_1,
        a.ADDRESS_LINE_2,
        a.CITY,
        a.STATE_PROVINCE_CODE,
        a.POSTAL_CODE,
        a.COUNTRY_CODE,
        a.ADDRESS_TYPE_CODE,         -- ⚠ e.g. HOME / WORK / MAILING
        CAST(NULL AS VARCHAR)        AS CITIZENSHIP_COUNTRY_CODE,
        CAST(NULL AS VARCHAR)        AS CITIZENSHIP_STATUS_CODE,
        CAST(NULL AS DATE)           AS CITIZENSHIP_EFFECTIVE_DATE,
        CAST(NULL AS DATE)           AS CITIZENSHIP_EXPIRY_DATE
    FROM GOLDEN g
    JOIN CLIENT_REGISTRY.CLIENT_ADDRESS a
        ON g.CLIENT_ATTRIBUTE_ID = a.CLIENT_ATTRIBUTE_ID
    WHERE g.RULE_DOMAIN_CODE = 'ADDRESS'

    UNION ALL

    -- CITIZENSHIP domain
    SELECT
        g.REG_KEY,
        g.RULE_DOMAIN_CODE,
        g.CLIENT_ATTRIBUTE_ID,
        g.SOURCE_SYSTEM_CODE,
        g.SOURCE_CLIENT_ID,
        CAST(NULL AS VARCHAR)        AS FIRST_NAME,
        CAST(NULL AS VARCHAR)        AS MIDDLE_NAME,
        CAST(NULL AS VARCHAR)        AS LAST_NAME,
        CAST(NULL AS VARCHAR)        AS NAME_PREFIX,
        CAST(NULL AS VARCHAR)        AS NAME_SUFFIX,
        CAST(NULL AS VARCHAR)        AS NAME_TYPE_CODE,
        CAST(NULL AS VARCHAR)        AS ADDRESS_LINE_1,
        CAST(NULL AS VARCHAR)        AS ADDRESS_LINE_2,
        CAST(NULL AS VARCHAR)        AS CITY,
        CAST(NULL AS VARCHAR)        AS STATE_PROVINCE_CODE,
        CAST(NULL AS VARCHAR)        AS POSTAL_CODE,
        CAST(NULL AS VARCHAR)        AS COUNTRY_CODE,
        CAST(NULL AS VARCHAR)        AS ADDRESS_TYPE_CODE,
        c.CITIZENSHIP_COUNTRY_CODE,
        c.CITIZENSHIP_STATUS_CODE,
        c.EFFECTIVE_DATE             AS CITIZENSHIP_EFFECTIVE_DATE,
        c.EXPIRY_DATE                AS CITIZENSHIP_EXPIRY_DATE
    FROM GOLDEN g
    JOIN CLIENT_REGISTRY.CLIENT_CITIZENSHIP c
        ON g.CLIENT_ATTRIBUTE_ID = c.CLIENT_ATTRIBUTE_ID
    WHERE g.RULE_DOMAIN_CODE = 'CITIZENSHIP'

    -- Add further UNION ALL blocks here for each additional domain
)

-- ── Final SELECT: the columns the view exposes ───────────────────────────────
--    Trim this list to exactly what consumers need.
--    You can also add expressions here (e.g. FIRST_NAME || ' ' || LAST_NAME).
SELECT
    REG_KEY,
    RULE_DOMAIN_CODE,
    CLIENT_ATTRIBUTE_ID,
    SOURCE_SYSTEM_CODE,
    SOURCE_CLIENT_ID,                -- ⚠ remove if not present

    -- NAME fields (NULL for non-NAME rows)
    FIRST_NAME,
    MIDDLE_NAME,
    LAST_NAME,
    NAME_TYPE_CODE,

    -- ADDRESS fields (NULL for non-ADDRESS rows)
    ADDRESS_LINE_1,
    ADDRESS_LINE_2,
    CITY,
    STATE_PROVINCE_CODE,
    POSTAL_CODE,
    COUNTRY_CODE,
    ADDRESS_TYPE_CODE,

    -- CITIZENSHIP fields (NULL for non-CITIZENSHIP rows)
    CITIZENSHIP_COUNTRY_CODE,
    CITIZENSHIP_STATUS_CODE,
    CITIZENSHIP_EFFECTIVE_DATE,
    CITIZENSHIP_EXPIRY_DATE

FROM LINEAGE
ORDER BY REG_KEY, RULE_DOMAIN_CODE, CLIENT_ATTRIBUTE_ID;
