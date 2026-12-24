# Environmental Impact Monitoring for a Missile and Rocket Test Range
Mevlüt Can Çınar - 2230674029


GMT 352 final project: a PostGIS-based information system at the intersection of defence industry and geomatics engineering.

## 1. Overview

Missile and rocket test by Roketsan ranges generate noise, particulate matter, propellant residues, debris and fire risk across large rural areas. This project designs a spatial database that records range activities and links them to environmental measurements, species observations and incidents, so that threshold exceedances can be detected, assigned and resolved.

The test range, Kizilbayir, is **fictional**. It is modelled on the geography of a semi-arid steppe basin in Central Anatolia. All data are synthetic and no real military coordinates are used.

## 2. SDG review

| SDG | Target | Indicator | Link to the system |
|---|---|---|---|
| **15 Life on land** (primary) | 15.1 Conservation and sustainable use of terrestrial ecosystems | 15.1.1 Forest area as a proportion of land area | Vegetation and land-cover observations per zone |
| | 15.3 Combat desertification, restore degraded land and soil | 15.3.1 Proportion of land that is degraded | Soil measurements and burned-area incidents |
| | 15.5 Reduce habitat degradation and halt biodiversity loss | 15.5.1 Red List Index | Species observations with IUCN status |
| **6 Clean water** | 6.3 Improve water quality by reducing pollution and minimizing release of hazardous chemicals | 6.3.2 Proportion of bodies of water with good ambient water quality | Surface and groundwater measurements, including propellant residues |
| **13 Climate action** (indirect) | 13.2 Integrate climate change measures into policies, strategies and planning | 13.2.2 Total greenhouse gas emissions per year | Fire incidents and burned-area records can feed emissions accounting |

SDG 13.2 is a national-policy target. The link above is indirect and is mentioned only as a supporting context.

Global context (UN SDG Report 2026): forest area was 31.8% of global land in 2025, a net loss of 203.1 million hectares since 1990, and the Red List Index fell from 0.80 in 1993 to below 0.75 in 2025.

## 3. Geospatial process

One test campaign drives the following process:

1. An **activity** (test firing, static engine test or debris recovery) is scheduled in a **zone**.
2. During and after the activity, **stations** record **measurements** (impulse noise, PM10, soil and water chemistry).
3. Field teams record **species observations** and **incidents** (debris fall, fire) with point or polygon geometry.
4. A measurement above its threshold, or any incident, creates an **alert**.
5. The alert is assigned to a staff member and moves through its lifecycle (open, under review, action taken, closed). Each status change is stored in `alert_history`.
6. Analysts run spatial queries, for example stations within a distance of an incident, or observations inside an impact zone, to assess ecological and community exposure.

## 4. Mini-world

Kizilbayir Missile and Rocket Test Range covers about 120 km². It contains a launch pad, a static engine test area, an impact area, a safety corridor and a wetland, surrounded by rangeland, farmland and two villages. An environmental monitoring unit operates fixed stations and collects field observations during every test campaign.

## 5. Actors and stakeholders

| Actor | DB role | Access level | Main goals |
|---|---|---|---|
| Range Commander | `commander` | Full | Schedules activities, reviews alert summaries and impact reports |
| Environmental Analyst | `analyst` | Full | Analyses measurements, configures thresholds, runs spatial queries |
| Field Team Member | `field_team` | Restricted | Records species observations, incidents and debris recovery |
| Regulatory Auditor | `auditor` | Restricted, read-only | Reviews compliance reports and exceedance history |
| Local Community Member | none | Public | Views filtered, aggregated environmental summaries |
| System Administrator | `admin` | System | Manages users, roles and the audit trail |
| Sensor Data Logger (system actor) | none | Write-only | Submits measurements automatically |

## 6. Legal and ethical analysis

### 6.1 Legal framework

- **Law No. 2565 on Military Forbidden Zones and Security Zones.** Military forbidden zones are established by Presidential decision, and their boundaries are defined by maps and coordinate lists attached to those decisions. In March 2026 the Adana Chief Public Prosecutor's Office stated that publicly sharing images of the location, security arrangements or physical structure of military installations poses a national security risk, and opened an investigation under Articles 7 and 25/A of this law. The public layer of this system therefore never exposes exact locations.
- **Environmental regulation of military activities.** The civilian environmental noise regulation of 2010 excluded noise from military activities in military areas, and the Turkish Armed Forces Environmental Audit Regulation covers noise control and pre-activity environmental impact checks for military activities. The system is designed to support records of this kind. The scope clause of the 2022 Environmental Noise Control Regulation should be read directly before final submission.
- **Law No. 6698 on the Protection of Personal Data (KVKK)** applies to staff records. The system stores only name and role.
- **Law No. 2872 (Environment Law)** and **Law No. 4982 (Right to Information)** frame public transparency, subject to the state-secret exception in the latter.

### 6.2 Ethical tensions and design responses

| Tension | Design response |
|---|---|
| Transparency to communities vs. confidentiality of defence data | Three access levels. The public view shows aggregated values and generalized geometry only. |
| Dual use: schedules and station locations may reveal sensitive information | No station coordinates, schedules or exact timestamps in the public layer. Delayed publication. |
| Personal data of staff | Data minimization. No staff names in the public layer. |
| Accountability for alert handling | Every status change is stored in `alert_history` with the responsible staff member and a timestamp. |
| False alarms and data quality | Thresholds are configurable and documented. Measurements are validated on entry. |
| Realism vs. safety of the case study | Fictional site, synthetic data. |

## 7. Requirements

### Functional

| ID | Requirement |
|---|---|
| FR-01 | The system shall store range zones with a type and polygon geometry. |
| FR-02 | The system shall record activities (test firing, static engine test, debris recovery) per zone with start and end times. |
| FR-03 | The system shall register monitoring stations with a sensor type and point location. |
| FR-04 | The system shall store measurements linked to a station and, optionally, to an activity. |
| FR-05 | The system shall record species observations with location, IUCN status and observer. |
| FR-06 | The system shall record incidents (debris fall, fire) linked to an activity, with point or polygon geometry. |
| FR-07 | The system shall create an alert when a measurement exceeds its threshold or an incident is recorded. |
| FR-08 | The system shall assign each alert to a staff member and track its status through open, under review, action taken and closed. |
| FR-09 | The system shall record every alert status change in an alert history with the responsible staff member and timestamp. |
| FR-10 | The system shall support spatial queries such as stations within a distance of an incident and observations inside a zone. |
| FR-11 | The system shall enforce role-based access at three levels: full, restricted and public. |
| FR-12 | The system shall provide a public summary containing aggregated values and generalized geometry only. |

### Non-functional

| ID | Requirement |
|---|---|
| NFR-01 | Confidentiality: public views shall not expose station coordinates, test schedules or staff names. |
| NFR-02 | Privacy: only the minimum personal data needed (name and role) shall be stored. |
| NFR-03 | Integrity: foreign keys and check constraints shall enforce valid data, including that an alert references a measurement or an incident. |
| NFR-04 | Spatial data shall use EPSG:4326 with GiST indexes. |
| NFR-05 | All data shall be synthetic and no real military coordinates shall be used. |

## 8. Planned deliverables

| Date | Deliverable |
|---|---|
| 8 Dec | This document in the GitHub repository |
| 15 Dec | ER diagram and three further diagrams (use-case, class, state-machine) |
| 22 Dec | PostGIS database, 200+ synthetic records and at least five queries |
| 27 Dec | Final report, maximum 10 pages |


# Environmental Impact Monitoring for a Missile and Rocket Test Range

GMT 352 final project: a PostGIS-based information system at the intersection of defence industry and geomatics engineering.

- Interactive map: Web_Interface/FPGIS.html (demo logins listed on the sign-in page) also / Live demo: https://mevluut.github.io/GIS_FP/Web_Interface/FPGIS.html

- Project definition, SDG review, legal/ethical analysis and requirements: [docs/project_definition.md](docs/project_definition.md)

All data are synthetic. The test range is fictional.
