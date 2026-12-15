-- Kizilbayir missile and rocket test range: environmental impact monitoring
-- Run in a new empty database. Tables live in their own schema so the ERD
-- stays free of PostGIS system tables.

CREATE EXTENSION IF NOT EXISTS postgis;
CREATE SCHEMA IF NOT EXISTS kizilbayir;
SET search_path TO kizilbayir, public;

CREATE TABLE staff (
    staff_id   serial PRIMARY KEY,
    full_name  text NOT NULL,
    role       text NOT NULL
               CHECK (role IN ('commander','analyst','field_team','auditor','admin'))
);

CREATE TABLE zone (
    zone_id    serial PRIMARY KEY,
    name       text NOT NULL UNIQUE,
    zone_type  text NOT NULL
               CHECK (zone_type IN ('launch_pad','static_test','impact','safety_corridor','wetland')),
    geom       geometry(Polygon, 4326) NOT NULL
);

CREATE TABLE activity (
    activity_id    serial PRIMARY KEY,
    zone_id        int NOT NULL REFERENCES zone(zone_id),
    activity_type  text NOT NULL
                   CHECK (activity_type IN ('test_firing','static_engine_test','debris_recovery')),
    start_time     timestamptz NOT NULL,
    end_time       timestamptz,
    CHECK (end_time IS NULL OR end_time >= start_time)
);

CREATE TABLE station (
    station_id   serial PRIMARY KEY,
    zone_id      int NOT NULL REFERENCES zone(zone_id),
    sensor_type  text NOT NULL
                 CHECK (sensor_type IN ('noise','dust','soil','water')),
    geom         geometry(Point, 4326) NOT NULL
);

CREATE TABLE measurement (
    measurement_id  bigserial PRIMARY KEY,
    station_id      int NOT NULL REFERENCES station(station_id),
    activity_id     int REFERENCES activity(activity_id),
    measured_at     timestamptz NOT NULL,
    parameter       text NOT NULL,
    value           numeric NOT NULL,
    unit            text NOT NULL
);

CREATE TABLE species_observation (
    obs_id       serial PRIMARY KEY,
    zone_id      int NOT NULL REFERENCES zone(zone_id),
    staff_id     int NOT NULL REFERENCES staff(staff_id),
    species      text NOT NULL,
    iucn_status  text NOT NULL
                 CHECK (iucn_status IN ('LC','NT','VU','EN','CR')),
    observed_on  date NOT NULL,
    geom         geometry(Point, 4326) NOT NULL
);

CREATE TABLE incident (
    incident_id    serial PRIMARY KEY,
    activity_id    int NOT NULL REFERENCES activity(activity_id),
    incident_type  text NOT NULL
                   CHECK (incident_type IN ('debris_fall','fire')),
    occurred_at    timestamptz NOT NULL,
    geom           geometry(Geometry, 4326) NOT NULL
);

CREATE TABLE alert (
    alert_id        serial PRIMARY KEY,
    measurement_id  bigint REFERENCES measurement(measurement_id),
    incident_id     int REFERENCES incident(incident_id),
    staff_id        int NOT NULL REFERENCES staff(staff_id),
    status          text NOT NULL DEFAULT 'open'
                    CHECK (status IN ('open','under_review','action_taken','closed')),
    created_at      timestamptz NOT NULL DEFAULT now(),
    CHECK (measurement_id IS NOT NULL OR incident_id IS NOT NULL)
);

CREATE TABLE alert_history (
    history_id  serial PRIMARY KEY,
    alert_id    int NOT NULL REFERENCES alert(alert_id),
    changed_by  int NOT NULL REFERENCES staff(staff_id),
    old_status  text
                CHECK (old_status IN ('open','under_review','action_taken','closed')),
    new_status  text NOT NULL
                CHECK (new_status IN ('open','under_review','action_taken','closed')),
    changed_at  timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX zone_geom_idx     ON zone                USING gist (geom);
CREATE INDEX station_geom_idx  ON station             USING gist (geom);
CREATE INDEX species_geom_idx  ON species_observation USING gist (geom);
CREATE INDEX incident_geom_idx ON incident            USING gist (geom);
