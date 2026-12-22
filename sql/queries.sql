-- Five queries supporting the use cases of the Kizilbayir monitoring system.
-- Run after 01_schema.sql, 02_alert_state_machine.sql and 03_seed_data.sql.
-- Thresholds are illustrative, not regulatory values. Distances use geography (metres).

SET search_path TO kizilbayir, public;

-- ---------------------------------------------------------------------------
-- Q1. Exposure around incidents
-- Use case: Run spatial query | SDG 15.5 (habitat degradation, threatened species)
-- For each incident: stations and species observations within 2 km, and how many
-- of those observations are threatened (VU, EN, CR). Top 10 by threatened species.
-- ---------------------------------------------------------------------------
SELECT i.incident_id,
       i.incident_type,
       i.occurred_at::date AS day,
       (SELECT count(*) FROM station s
         WHERE ST_DWithin(i.geom::geography, s.geom::geography, 2000)) AS stations_2km,
       (SELECT count(*) FROM species_observation o
         WHERE ST_DWithin(i.geom::geography, o.geom::geography, 2000)) AS observations_2km,
       (SELECT count(*) FROM species_observation o
         WHERE ST_DWithin(i.geom::geography, o.geom::geography, 2000)
           AND o.iucn_status IN ('VU', 'EN', 'CR')) AS threatened_2km
FROM incident i
ORDER BY threatened_2km DESC, observations_2km DESC, i.incident_id
LIMIT 10;
-- Insight: (fill in from the result)

-- ---------------------------------------------------------------------------
-- Q2. Threshold exceedances per zone and parameter
-- Use case: View compliance report, Configure thresholds | SDG 6.3, 15.3
-- ---------------------------------------------------------------------------
WITH threshold(parameter, limit_value) AS (
    VALUES ('impulse_noise', 100), ('PM10', 50),
           ('soil_perchlorate', 100), ('water_perchlorate', 15)
)
SELECT z.name AS zone,
       m.parameter,
       count(*) AS measurements,
       count(*) FILTER (WHERE m.value > t.limit_value) AS exceedances,
       round(100.0 * count(*) FILTER (WHERE m.value > t.limit_value) / count(*), 1) AS exceedance_pct,
       max(m.value) AS max_value,
       t.limit_value
FROM measurement m
JOIN station s   ON s.station_id = m.station_id
JOIN zone z      ON z.zone_id = s.zone_id
JOIN threshold t ON t.parameter = m.parameter
GROUP BY z.name, m.parameter, t.limit_value
HAVING count(*) FILTER (WHERE m.value > t.limit_value) > 0
ORDER BY exceedances DESC, exceedance_pct DESC;
-- Insight: (fill in from the result)

-- ---------------------------------------------------------------------------
-- Q3. Threatened species and distance to the test areas
-- Use case: View impact report | SDG 15.5 (Red List Index)
-- For each threatened species (VU, EN, CR): number of observations and distance
-- from the observations to the nearest launch pad or static test zone.
-- ---------------------------------------------------------------------------
SELECT o.species,
       o.iucn_status,
       count(*) AS observations,
       round((min(d.dist_m) / 1000)::numeric, 2) AS closest_km,
       round((avg(d.dist_m) / 1000)::numeric, 2) AS average_km
FROM species_observation o
CROSS JOIN LATERAL (
    SELECT min(ST_Distance(o.geom::geography, z.geom::geography)) AS dist_m
    FROM zone z
    WHERE z.zone_type IN ('launch_pad', 'static_test')
) d
WHERE o.iucn_status IN ('VU', 'EN', 'CR')
GROUP BY o.species, o.iucn_status
ORDER BY closest_km;
-- Insight: (fill in from the result)

-- ---------------------------------------------------------------------------
-- Q4. Alert handling performance per analyst
-- Use case: Review alert, Update alert status | accountability (alert_history)
-- Closed alerts, average hours from creation to closure, and how often an alert
-- returned from action_taken to under_review (re-review).
-- ---------------------------------------------------------------------------
WITH per_alert AS (
    SELECT a.alert_id,
           a.staff_id,
           a.created_at,
           max(h.changed_at) FILTER (WHERE h.new_status = 'closed') AS closed_at,
           count(*) FILTER (WHERE h.old_status = 'action_taken'
                             AND h.new_status = 'under_review') AS re_reviews
    FROM alert a
    JOIN alert_history h ON h.alert_id = a.alert_id
    GROUP BY a.alert_id, a.staff_id, a.created_at
)
SELECT s.full_name AS analyst,
       count(*) AS closed_alerts,
       round(avg(extract(epoch FROM p.closed_at - p.created_at) / 3600)::numeric, 1) AS avg_hours_to_close,
       sum(p.re_reviews) AS re_reviews
FROM per_alert p
JOIN staff s ON s.staff_id = p.staff_id
WHERE p.closed_at IS NOT NULL
GROUP BY s.full_name
ORDER BY avg_hours_to_close;
-- Insight: (fill in from the result)

-- ---------------------------------------------------------------------------
-- Q5. Soil and water exceedances and distance to the wetland
-- Use case: Run spatial query, View compliance report | SDG 6.3, 15.1
-- Every soil or water exceedance with the activity that preceded it and the
-- station's distance to the wetland, closest first.
-- ---------------------------------------------------------------------------
SELECT m.measurement_id,
       m.parameter,
       m.value,
       m.unit,
       m.measured_at::date AS day,
       a.activity_type,
       round((ST_Distance(s.geom::geography, w.geom::geography) / 1000)::numeric, 2) AS km_to_wetland
FROM measurement m
JOIN station s        ON s.station_id = m.station_id
JOIN zone w           ON w.zone_type = 'wetland'
LEFT JOIN activity a  ON a.activity_id = m.activity_id
WHERE (m.parameter = 'water_perchlorate' AND m.value > 15)
   OR (m.parameter = 'soil_perchlorate'  AND m.value > 100)
ORDER BY km_to_wetland, m.value DESC;
-- Insight: (fill in from the result)


