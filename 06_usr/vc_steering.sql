-- SQLBook: Code
/* @datacloud.settings
{
  "version": 1,
  "service": "BIG_QUERY",
  "connectionInfo": {
    "billingProjectId": "INHERIT"
  },
  "dialect": "GOOGLE_SQL"
}
*/

WITH
  base AS (
    SELECT *, LOWER(voucher_name) AS n
    FROM `loutruongdataplatform1.loutruong_dwd.dwd_loutruong_voucher_di`
    WHERE 1 = 1 AND lower(is_complete) = 'yes'
  ),
  tagged AS (
    SELECT
      *,  -- keep n; the v2 tagger needs it, dropped at the end
      CONCAT(voucher_discount_value / 1000, "k", " / ", voucher_mbs / 1000, "k")
        AS scheme,

      -- voucher_type (v1) — legacy taxonomy; channel tags (CRM) win over occasion (birthday)
      CASE
        WHEN n LIKE '%sorry%' THEN '06_Apology (Sorry)'
        WHEN n LIKE '%new customer%' AND n LIKE '%fresh%'
          THEN
            '05_Fresh Food'  -- Fresh New Customer → Fresh Food (above New Customer)
        WHEN n LIKE '%new customer%' THEN '01_New Customer'
        WHEN n LIKE '%next purchase%' THEN '09_Next Purchase'
        WHEN n LIKE '%livestream%' THEN '14_Livestream'
        WHEN
          REGEXP_CONTAINS(
            n,
            r'martech|\[zns\]|churn|ec voucher|moengage|\[moe\]|\[sms\]|zalo')
          THEN
            '04_CRM Push'  -- ABOVE birthday: "[ZNS] Member Birthday" = CRM push, not a store anniversary
        WHEN n LIKE '%birthday%' THEN '11_Store Birthday'
        WHEN REGEXP_CONTAINS(n, r'fresh|fruit festival') THEN '05_Fresh Food'
        WHEN n LIKE '%milk day%'
          THEN
            '03_Seasonal / Holiday / Thematic'  -- Mega extra Milk day → Seasonal (above Mega)
        WHEN n LIKE '%mega%' THEN '02_Mega Campaign'
        WHEN REGEXP_CONTAINS(n, r'minigame|lucky') THEN '07_Game / Minigame'
        WHEN n LIKE '%the1%' THEN '08_Loyalty (The1)'
        WHEN
          REGEXP_CONTAINS(
            n, r'vpbank|elmich|pns|pulse metrics| cp |partnership')
          THEN '10_Partnership'
        WHEN REGEXP_CONTAINS(n, r'opening|new store|new visual|renovation')
          THEN '12_Store Launch / Reno'
        WHEN
          REGEXP_CONTAINS(
            n,
            r'target store support|\[target store\]|target audience|special event|fair|support')
          THEN '13_Store Support & Targeting'
        WHEN
          REGEXP_CONTAINS(
            n,
            r'tet|year-end|tuần lễ vàng|8/3| mẹ|thiếu nhi|valentine|đại lễ|giỗ tổ|siêu sale|mở bát|international day|quốc tế|quốc khánh|khai xuân|festival|sale|deal|ưu đãi|tiệc sale|subcampaign|mừng|mooncake|trung thu|mid-autumn|tựu trường|12\.12')
          THEN '03_Seasonal / Holiday / Thematic'
        ELSE '99_Others'
        END AS voucher_type,

      -- clm_stage — WHO (lifecycle)
      CASE
        WHEN n LIKE '%new customer%' THEN 'New'
        WHEN REGEXP_CONTAINS(n, r'churn|winback') THEN 'Churn'
        WHEN REGEXP_CONTAINS(n, r'ec voucher|next purchase') THEN 'Existing'
        ELSE 'All'
        END AS clm_stage,

      -- division_scope
      CASE
        WHEN REGEXP_CONTAINS(n, r'fresh|fruit') THEN 'Fresh'
        WHEN REGEXP_CONTAINS(n, r'milk|dairy') THEN 'Dairy'
        ELSE 'Others'
        END AS division_scope,

      -- store_scope — [All] + untagged = Nationwide
      CASE
        WHEN REGEXP_CONTAINS(n, r'tier [1-4]|\[tier') THEN 'Targeted store tier'
        WHEN n LIKE '%target audience%' THEN 'Targeted audience'
        WHEN
          REGEXP_CONTAINS(
            n,
            r'\[target store|birthday store|livestream -|renovation|special event|fair|opening|new store|dedicated store')  -- NEW: [04_Dedicated Store] = store-targeted
          THEN 'Targeted store'
        ELSE 'Nationwide'
        END AS store_scope,

      -- banner / BU
      CASE
        WHEN REGEXP_CONTAINS(n, r'go! & top|go & top') THEN 'GO! + Tops'
        WHEN REGEXP_CONTAINS(n, r'tops|thao dien|tdn')
          THEN 'Tops'  -- NEW: tdn = Thao Dien (new naming)
        ELSE 'GO!'
        END AS bu
    FROM base
  ),
  retag AS (
    SELECT
      * EXCEPT (voucher_type),
      -- override: a Seasonal-themed sale running at the 25k/400k tier IS a Mega campaign
      CASE
        WHEN
          voucher_type = '03_Seasonal / Holiday / Thematic'
          AND scheme = '25k / 400k'
          THEN '02_Mega Campaign'
        ELSE voucher_type
        END AS voucher_type
    FROM tagged
  ),
  v2 AS (
    SELECT
      * EXCEPT (voucher_type, n),

      -- v1 = legacy taxonomy; NULL for vouchers named under the NEW convention
      IF(REGEXP_CONTAINS(n, r'^\[(0[1-5]_|fs\])'), NULL, voucher_type)
        AS voucher_type_v1,

      -- v2 = new 5-type taxonomy
      CASE
        -- (a) NEW naming (Jul-2026 onward): tag embedded at the start of the name
        WHEN STARTS_WITH(n, '[01_') THEN '01_New Customer'
        WHEN STARTS_WITH(n, '[02_') THEN '02_Omni Campaign'
        WHEN STARTS_WITH(n, '[03_') THEN '03_Fresh Food'
        WHEN STARTS_WITH(n, '[04_') THEN '04_Dedicated Store'
        WHEN STARTS_WITH(n, '[05_') THEN '05_Custom User'
        WHEN STARTS_WITH(n, '[fs]')
          THEN '99_Others'  -- [FS] flash sale: not in the 5-type model
        -- (b) override: SDA campaigns count as Omni Campaign, whatever their v1
        WHEN REGEXP_CONTAINS(n, r'\bsda\b')
          THEN '02_Omni Campaign'  -- NEW: \b = whole word only ("sda" also hides inside "tuesday"/"wednesday")
        -- (c) LEGACY names: v1 -> v2 per the proposal table
        WHEN voucher_type = '01_New Customer' THEN '01_New Customer'
        WHEN
          voucher_type IN (
            '02_Mega Campaign',
            '03_Seasonal / Holiday / Thematic')
          THEN '02_Omni Campaign'
        WHEN voucher_type IN ('05_Fresh Food', '04_CRM Push')
          THEN '03_Fresh Food'
        WHEN
          voucher_type IN (
            '13_Store Support & Targeting',
            '11_Store Birthday',
            '12_Store Launch / Reno')
          THEN '04_Dedicated Store'
        WHEN voucher_type IN ('06_Apology (Sorry)', '07_Game / Minigame')
          THEN '05_Custom User'
        -- removed / not in proposal: Partnership, Livestream, Loyalty (The1), Next Purchase, Others
        ELSE '99_Others'
        END AS voucher_type_v2
    FROM retag
  )
SELECT
  ds,
  customer_segment,
  voucher_type_v1,
  voucher_type_v2,
  clm_stage,
  division_scope,
  store_scope,
  bu,
  voucher_id,
  voucher_name,
  voucher_discount_value AS dv,
  voucher_mbs AS mov,
  scheme,
  voucher_discount_value * COUNT(DISTINCT order_no) AS spending,
  COUNT(DISTINCT order_no) AS ord_cnt,
  SUM(app_gmv) AS net_sales
FROM v2
GROUP BY
  ds,
  customer_segment,
  voucher_type_v1,
  voucher_type_v2,
  clm_stage,
  division_scope,
  store_scope,
  bu,
  voucher_id,
  voucher_name,
  voucher_discount_value,
  voucher_mbs,
  scheme
ORDER BY ds ASC, voucher_type_v2 ASC, net_sales DESC;