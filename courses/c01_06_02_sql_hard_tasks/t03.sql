-- Занятие 3. 8. Ситуация усложняется ещё сильнее...

-- 1*
WITH member_stats AS (
    SELECT
        em.expedition_id,
        COUNT(em.dwarf_id) AS total_members,
        SUM(CASE WHEN em.survived = TRUE THEN 1 ELSE 0 END) AS survived_members,
        JSON_ARRAYAGG(em.dwarf_id) AS member_ids
    FROM
        expedition_members em
    GROUP BY
        em.expedition_id
),
artifact_stats AS (
    SELECT
        ea.expedition_id,
        COALESCE(SUM(ea.value), 0) AS artifacts_value,
        JSON_ARRAYAGG(ea.artifact_id) AS artifact_ids
    FROM
        expedition_artifacts ea
    GROUP BY
        ea.expedition_id
),
site_stats AS (
    SELECT
        es.expedition_id,
        COUNT(DISTINCT es.site_id) AS discovered_sites,
        JSON_ARRAYAGG(es.site_id) AS site_ids
    FROM
        expedition_sites es
    GROUP BY
        es.expedition_id
),
encounters_stats AS (
    SELECT
        ec.expedition_id,
        COUNT(ec.creature_id) AS total_encounters,
        SUM(CASE WHEN ec.outcome = 'success' THEN 1 ELSE 0 END) AS success_encounters
    FROM
        expedition_creatures ec
    GROUP BY
        ec.expedition_id
),
skill_stats AS (
    SELECT
        em.expedition_id,
        SUM(COALESCE(ds_after_exp.level, 0) - COALESCE(ds_before_exp.level, 0)) AS total_skill
    FROM
        expedition_members em
    JOIN
        dwarf_skills ds_before_exp ON em.dwarf_id = ds_before_exp.dwarf_id
    JOIN
        dwarf_skills ds_after_exp ON em.dwarf_id = ds_after_exp.dwarf_id
        AND ds_before_exp.skill_id = ds_after_exp.skill_id
    JOIN
        expeditions e ON em.expedition_id = e.expedition_id
    WHERE
        ds_before_exp.date < e.departure_date
        AND ds_after_exp.date > e.return_date
    GROUP BY
        em.expedition_id
)
SELECT
    e.expedition_id,
    e.destination,
    e.status,
    COALESCE(ROUND((CAST(ms.survived_members AS DECIMAL(10, 2)) /
        NULLIF(ms.total_members, 0)) * 100, 2), 0) AS survival_rate,
    arts.artifacts_value,
    sst.discovered_sites,
    COALESCE(ROUND((CAST(es.success_encounters AS DECIMAL(10, 2)) /
        NULLIF(es.total_encounters, 0)) * 100, 2), 0) AS encounter_success_rate,
    COALESCE(sks.total_skill, 0) AS skill_improvement,
    TIMESTAMPDIFF(DAY, e.departure_date, e.return_date) AS expedition_duration,
    ROUND(
        COALESCE(CAST(ms.survived_members AS DECIMAL(10, 2)) /
            NULLIF(ms.total_members, 0), 0) * 0.35 +
        COALESCE(CAST(es.success_encounters AS DECIMAL(10, 2)) /
            NULLIF(es.total_encounters, 0), 0) * 0.15 +
        (LEAST(CAST(arts.artifacts_value AS DECIMAL(10, 2)) / 100000.0, 1.0) * 0.25) +
        (LEAST(CAST(sst.discovered_sites AS DECIMAL(10, 2)) / 10.0, 1.0) * 0.10) +
        LEAST(COALESCE(CAST(sks.total_skill AS DECIMAL(10, 2)) /
            NULLIF(ms.total_members, 0), 0) / 40.0, 1.0) * 0.15, 2) AS overall_success_score,
    JSON_OBJECT(
        'member_ids', ms.member_ids,
        'artifact_ids', arts.artifact_ids,
        'site_ids', sst.site_ids
    ) AS related_entities
FROM
    expeditions e
LEFT JOIN
    member_stats ms ON e.expedition_id = ms.expedition_id
LEFT JOIN
    artifact_stats arts ON e.expedition_id = arts.expedition_id
LEFT JOIN
    site_stats sst ON e.expedition_id = sst.expedition_id
LEFT JOIN
    encounters_stats es ON e.expedition_id = es.expedition_id
LEFT JOIN
    skill_stats sks ON e.expedition_id = sks.expedition_id
ORDER BY
    overall_success_score DESC;
