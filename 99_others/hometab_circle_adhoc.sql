WITH
    t_dwd AS (
        SELECT
            ds,
            COALESCE(NULLIF(TRIM(ev #>> '{metadata,name}'), ''), 'Unknown')                 AS icon_name,
            COALESCE(NULLIF(TRIM(ev #>> '{metadata,tracking_id}'), ''), '(no tracking_id)') AS tracking_id
        FROM
            (
                SELECT
                    TO_CHAR(event_time AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD') AS ds,
                    CASE
                        WHEN event_value IS JSON OBJECT THEN event_value::jsonb
                        ELSE NULL
                    END AS ev
                FROM
                    (
                        SELECT
                            *
                        FROM
                            bigc_tracking_db.bigc_tracking.in_app_event_non_organic_androids
                        WHERE
                            LOWER(is_primary_attribution) = 'true'
                        UNION ALL
                        SELECT
                            *
                        FROM
                            bigc_tracking_db.bigc_tracking.in_app_event_non_organic_ios
                        WHERE
                            LOWER(is_primary_attribution) = 'true'
                        UNION ALL
                        SELECT
                            *
                        FROM
                            bigc_tracking_db.bigc_tracking.in_app_event_organic_androids
                        WHERE
                            LOWER(is_primary_attribution) = 'true'
                        UNION ALL
                        SELECT
                            *
                        FROM
                            bigc_tracking_db.bigc_tracking.in_app_event_organic_ios
                        WHERE
                            LOWER(is_primary_attribution) = 'true'
                    )
                WHERE
                    1 = 1
                    AND (event_time BETWEEN '2026-11-01 00:00:00+07' AND '2026-12-21 23:59:59+07')
                    AND LOWER(event_name) IN ('click_home_tab_cirle')
                    -- AND (
                    --     LOWER(event_name) IN ('click_home_tab_cirle')
                    --     OR LOWER(event_name) LIKE 'circle_nav_%'
                    -- )
            )
    )
SELECT
    ds,
    COALESCE(icon_name, '00_all')   AS icon_name,
    COALESCE(tracking_id, '00_all') AS tracking_id,
    COUNT(*)                        AS event_cnt
FROM
    t_dwd
GROUP BY
    ds,
    CUBE (icon_name, tracking_id)
ORDER BY
    ds ASC,
    COALESCE(icon_name, '00_all') ASC,
    COALESCE(tracking_id, '00_all') ASC,
    event_cnt DESC
;