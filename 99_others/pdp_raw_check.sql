-- SQLBook: Code
-- Active: 1757065616767@@10.250.139.30@5432@bigc_tracking_db
--<< D-1 check 2: rows that is_primary_attribution = true cuts out, do they have a twin row that is kept?
WITH
    t_dwd AS (
        SELECT
            os,
            source_type,
            COALESCE(LOWER(is_primary_attribution), '(null)') AS is_primary_attribution,
            COALESCE(LOWER(is_retargeting), '(null)')         AS is_retargeting,
            appsflyer_id,
            event_time,
            event_value::TEXT                                 AS event_value
        FROM
            (
                SELECT 'android' AS os, 'non_organic' AS source_type, event_time, event_name, event_value, is_primary_attribution, is_retargeting, appsflyer_id
                FROM bigc_tracking_db.bigc_tracking.in_app_event_non_organic_androids
                UNION ALL
                SELECT 'ios' AS os, 'non_organic' AS source_type, event_time, event_name, event_value, is_primary_attribution, is_retargeting, appsflyer_id
                FROM bigc_tracking_db.bigc_tracking.in_app_event_non_organic_ios
                UNION ALL
                SELECT 'android' AS os, 'organic' AS source_type, event_time, event_name, event_value, is_primary_attribution, is_retargeting, appsflyer_id
                FROM bigc_tracking_db.bigc_tracking.in_app_event_organic_androids
                UNION ALL
                SELECT 'ios' AS os, 'organic' AS source_type, event_time, event_name, event_value, is_primary_attribution, is_retargeting, appsflyer_id
                FROM bigc_tracking_db.bigc_tracking.in_app_event_organic_ios
            )
        WHERE
            1 = 1
            AND (event_time BETWEEN CURRENT_DATE - INTERVAL '1 day' AND CURRENT_DATE - INTERVAL '1 second') --<< D-1
            AND LOWER(event_name) IN ('view_product')
    ),
    t_kept AS (
        SELECT DISTINCT
            os,
            appsflyer_id,
            event_time,
            event_value
        FROM
            t_dwd
        WHERE
            is_primary_attribution = 'true'
    )
SELECT
    t1.os,
    t1.source_type,
    t1.is_primary_attribution,
    t1.is_retargeting,
    COUNT(*)               AS event_cnt,
    COUNT(t2.appsflyer_id) AS has_twin_kept --<< Same device, same second, same event_value
FROM
    t_dwd AS t1
    LEFT JOIN t_kept AS t2 ON t1.is_primary_attribution <> 'true'
    AND t1.os = t2.os
    AND t1.appsflyer_id = t2.appsflyer_id
    AND t1.event_time = t2.event_time
    AND t1.event_value = t2.event_value
GROUP BY
    1,
    2,
    3,
    4
ORDER BY
    1,
    2,
    3,
    4
;

-- SQLBook: Code
-- Active: 1757065616767@@10.250.139.30@5432@bigc_tracking_db
--<< D-1 check: 1 raw line per event x OS, for every event that can be PDP or that carries a barcode
WITH
    t_dwd AS (
        SELECT
            *,
            COALESCE(LOWER(is_primary_attribution), 'null') = 'true' AS is_primary,
            CASE
                WHEN event_value IS JSON OBJECT THEN event_value::jsonb
                ELSE NULL
            END                                                      AS ev
        FROM
            (
                SELECT
                    TO_CHAR(event_time AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD') AS ds,
                    CASE
                        WHEN LOWER(event_name) IN (
                            'view_product', 'af_content_view', 'view_item', 'view_product_pwp', 'view_more_content', 'view_more_promotion',
                            'click_share_product', 'promotion_product_click', 'promotion_product_addtocart', 'promotion_product_more_click'
                        ) THEN '1_pdp'
                        WHEN LOWER(event_name) IN (
                            'screen_loaded_detail', 'landing_product_click', 'flashsale_landing_product_click', 'flashsale_promotion_product_click',
                            'add_to_favorite', 'add_to_cart', 'add_to_shopping_cart', 'af_add_to_cart', 'close_product_variation', 'scan_success'
                        ) THEN '2_need_check'
                        ELSE '3_other_has_barcode'
                    END                                                               AS grp,
                    LOWER(event_name)                                                 AS event_name,
                    os,
                    source_type,
                    is_primary_attribution,
                    event_value::TEXT                                                 AS event_value
                FROM
                    (
                        SELECT 'android' AS os, 'non_organic' AS source_type, event_time, event_name, event_value, is_primary_attribution
                        FROM bigc_tracking_db.bigc_tracking.in_app_event_non_organic_androids
                        UNION ALL
                        SELECT 'ios' AS os, 'non_organic' AS source_type, event_time, event_name, event_value, is_primary_attribution
                        FROM bigc_tracking_db.bigc_tracking.in_app_event_non_organic_ios
                        UNION ALL
                        SELECT 'android' AS os, 'organic' AS source_type, event_time, event_name, event_value, is_primary_attribution
                        FROM bigc_tracking_db.bigc_tracking.in_app_event_organic_androids
                        UNION ALL
                        SELECT 'ios' AS os, 'organic' AS source_type, event_time, event_name, event_value, is_primary_attribution
                        FROM bigc_tracking_db.bigc_tracking.in_app_event_organic_ios
                    )
                WHERE
                    1 = 1
                    AND (event_time BETWEEN CURRENT_DATE - INTERVAL '1 day' AND CURRENT_DATE - INTERVAL '1 second') --<< D-1
            )
        WHERE
            1 = 1
            AND (
                grp IN ('1_pdp', '2_need_check')
                OR event_value LIKE '%"barcode"%'
            )
    )
SELECT
    ds,
    grp,
    event_name,
    os,
    --<< is_primary_attribution = true
    COUNT(*) FILTER (WHERE is_primary)                                                                      AS event_cnt,
    COUNT(*) FILTER (WHERE is_primary AND NULLIF(TRIM(ev #>> '{metadata,barcode}'), '') IS NOT NULL)        AS has_barcode,
    LEFT(MAX(event_value) FILTER (WHERE is_primary AND ev IS NOT NULL), 600)                                AS raw_value,
    --<< Rows that is_primary_attribution = true cuts out, only to check the filter
    COUNT(*) FILTER (WHERE NOT is_primary AND source_type = 'non_organic')                                  AS cut_non_organic,
    COUNT(*) FILTER (WHERE NOT is_primary AND source_type = 'organic')                                      AS cut_organic
FROM
    t_dwd
GROUP BY
    ds,
    grp,
    event_name,
    os
ORDER BY
    grp ASC,
    event_name ASC,
    os ASC
;
