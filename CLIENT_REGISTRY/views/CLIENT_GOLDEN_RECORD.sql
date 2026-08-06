-- =============================================================================
-- View : CLIENT_REGISTRY.CLIENT_GOLDEN_RECORD
-- Purpose : Pivoted / wide golden record — ONE row per client (REG_KEY),
--           combining all winning attributes side-by-side with their
--           individual source-system lineage columns.
--
-- Grain   : One row per REG_KEY
--
-- Relationship to CLIENT_LINEAGE:
--   CLIENT_LINEAGE (long/tall) is the canonical lineage view.
--   This view pivots it wide for consumption by reports or data exports
--   that expect one row = one client.
--
-- ⚠  All column name assumptions are the same as in CLIENT_LINEAGE.sql
-- =============================================================================

CREATE OR REPLACE VIEW CLIENT_REGISTRY.CLIENT_GOLDEN_RECORD AS

WITH GOLDEN AS (
    SELECT
        REG_KEY,
        RULE_DOMAIN_CODE,
        CLIENT_ATTRIBUTE_ID,
        SOURCE_SYSTEM_CODE,
        SOURCE_CLIENT_ID             -- ⚠ remove if not present
    FROM CLIENT_REGISTRY.SURVIVORSHIP
    WHERE GR_IND = TRUE
)

SELECT
    reg.REG_KEY,

    -- ── NAME ─────────────────────────────────────────────────────────────────
    n.FIRST_NAME,
    n.MIDDLE_NAME,
    n.LAST_NAME,
    n.NAME_TYPE_CODE,
    g_name.SOURCE_SYSTEM_CODE        AS NAME_SOURCE_SYSTEM,
    g_name.SOURCE_CLIENT_ID          AS NAME_SOURCE_CLIENT_ID,

    -- ── ADDRESS ──────────────────────────────────────────────────────────────
    a.ADDRESS_LINE_1,
    a.ADDRESS_LINE_2,
    a.CITY,
    a.STATE_PROVINCE_CODE,
    a.POSTAL_CODE,
    a.COUNTRY_CODE,
    a.ADDRESS_TYPE_CODE,
    g_addr.SOURCE_SYSTEM_CODE        AS ADDRESS_SOURCE_SYSTEM,
    g_addr.SOURCE_CLIENT_ID          AS ADDRESS_SOURCE_CLIENT_ID,

    -- ── CITIZENSHIP ───────────────────────────────────────────────────────────
    c.CITIZENSHIP_COUNTRY_CODE,
    c.CITIZENSHIP_STATUS_CODE,
    c.EFFECTIVE_DATE                 AS CITIZENSHIP_EFFECTIVE_DATE,
    c.EXPIRY_DATE                    AS CITIZENSHIP_EXPIRY_DATE,
    g_cit.SOURCE_SYSTEM_CODE         AS CITIZENSHIP_SOURCE_SYSTEM,
    g_cit.SOURCE_CLIENT_ID           AS CITIZENSHIP_SOURCE_CLIENT_ID

-- Base: all distinct clients that have at least one golden-record attribute
FROM (SELECT DISTINCT REG_KEY FROM CLIENT_REGISTRY.SURVIVORSHIP WHERE GR_IND = TRUE) reg

-- NAME
LEFT JOIN GOLDEN g_name
    ON reg.REG_KEY = g_name.REG_KEY
    AND g_name.RULE_DOMAIN_CODE = 'NAME'
LEFT JOIN CLIENT_REGISTRY.CLIENT_NAME n
    ON g_name.CLIENT_ATTRIBUTE_ID = n.CLIENT_ATTRIBUTE_ID

-- ADDRESS
LEFT JOIN GOLDEN g_addr
    ON reg.REG_KEY = g_addr.REG_KEY
    AND g_addr.RULE_DOMAIN_CODE = 'ADDRESS'
LEFT JOIN CLIENT_REGISTRY.CLIENT_ADDRESS a
    ON g_addr.CLIENT_ATTRIBUTE_ID = a.CLIENT_ATTRIBUTE_ID

-- CITIZENSHIP
LEFT JOIN GOLDEN g_cit
    ON reg.REG_KEY = g_cit.REG_KEY
    AND g_cit.RULE_DOMAIN_CODE = 'CITIZENSHIP'
LEFT JOIN CLIENT_REGISTRY.CLIENT_CITIZENSHIP c
    ON g_cit.CLIENT_ATTRIBUTE_ID = c.CLIENT_ATTRIBUTE_ID
;
