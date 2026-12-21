WITH
    t_dwd AS (
        SELECT
            *
        FROM
            (
                SELECT
                    *
                FROM
                    bigc_tracking_db.bigc_tracking.in_app_event_non_organic_androids
                WHERE
                    1 = 1
                    AND LOWER(is_primary_attribution) = 'true'
                UNION ALL
                SELECT
                    *
                FROM
                    bigc_tracking_db.bigc_tracking.in_app_event_non_organic_ios
                WHERE
                    1 = 1
                    AND LOWER(is_primary_attribution) = 'true'
                UNION ALL
                SELECT
                    *
                FROM
                    bigc_tracking_db.bigc_tracking.in_app_event_organic_androids
                WHERE
                    1 = 1
                    AND LOWER(is_primary_attribution) = 'true'
                UNION ALL
                SELECT
                    *
                FROM
                    bigc_tracking_db.bigc_tracking.in_app_event_organic_ios
                WHERE
                    1 = 1
                    AND LOWER(is_primary_attribution) = 'true'
            )
        WHERE
            1 = 1
            -- AND (event_time BETWEEN '2026-12-20 00:00:00+07' AND '2026-12-20 23:59:59+07')
            AND event_time = CURRENT_DATE - INTERVAL '1 day' --<< Rolling date D0 base
            -- AND (
            --     LOWER(event_name) IN ('click_home_tab_cirle')
            --     OR LOWER(event_name) LIKE 'circle_nav_%'
            -- )
    )
SELECT
    COALESCE(COALESCE(event_name, 'Unknown'), '00_all') AS event_name,
    COUNT(*)                                            AS event_cnt
FROM
    t_dwd
GROUP BY
    CUBE (COALESCE(event_name, 'Unknown'))
ORDER BY
    COUNT(*) DESC
LIMIT
    10
;

SELECT
    *
FROM
    (
        SELECT
            *
        FROM
            bigc_tracking_db.bigc_tracking.in_app_event_non_organic_androids
        WHERE
            1 = 1
            AND LOWER(is_primary_attribution) = 'true'
        UNION ALL
        SELECT
            *
        FROM
            bigc_tracking_db.bigc_tracking.in_app_event_non_organic_ios
        WHERE
            1 = 1
            AND LOWER(is_primary_attribution) = 'true'
        UNION ALL
        SELECT
            *
        FROM
            bigc_tracking_db.bigc_tracking.in_app_event_organic_androids
        WHERE
            1 = 1
            AND LOWER(is_primary_attribution) = 'true'
        UNION ALL
        SELECT
            *
        FROM
            bigc_tracking_db.bigc_tracking.in_app_event_organic_ios
        WHERE
            1 = 1
            AND LOWER(is_primary_attribution) = 'true'
    )
WHERE
    1 = 1
    -- AND (event_time BETWEEN '2026-12-20 00:00:00+07' AND '2026-12-20 23:59:59+07')
    AND event_time = CURRENT_DATE - INTERVAL '7 day' --<< Rolling date D0 base
    -- AND (
    --     LOWER(event_name) IN ('click_home_tab_cirle')
    --     OR LOWER(event_name) LIKE 'circle_nav_%'
    -- )
;