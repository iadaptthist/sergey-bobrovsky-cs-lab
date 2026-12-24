-- 12. Ситуация усложняется ещё сильнее-3.

-- Задача 3*.
WITH squad_battle_stats AS (
    SELECT
        sb.squad_id,
        COUNT(sb.report_id) AS total_battles,
        SUM(CASE WHEN sb.outcome = 'Victory' THEN 1 ELSE 0 END) AS victories,
        SUM(sb.casualties) AS total_casualties,
        SUM(sb.enemy_casualties) AS total_enemy_casualties
    FROM squad_battles sb
    GROUP BY sb.squad_id
),
squad_member_stats AS (
    SELECT
        sm.squad_id,
        COUNT(DISTINCT sm.dwarf_id) AS total_members_ever,
        COUNT(DISTINCT CASE WHEN sm.exit_date IS NULL THEN sm.dwarf_id END) AS current_members
    FROM squad_members sm
    GROUP BY sm.squad_id
),
squad_equipment_stats AS (
    SELECT
        se.squad_id,
        AVG(e.quality) AS avg_equipment_quality
    FROM squad_equipment se
    JOIN equipment e ON se.equipment_id = e.equipment_id
    GROUP BY se.squad_id
),
squad_traning_stats AS (
    SELECT
        st.squad_id,
        COUNT(st.schedule_id) AS total_training_sessions,
        AVG(st.effectiveness::DECIMAL) AS avg_training_effectiveness
    FROM squad_traning st
    LEFT JOIN
        squad_battles sb ON st.squad_id = sb.squad_id
                            AND sb.date > st.date
    GROUP BY st.squad_id
),
squad_skill_stats AS (
    SELECT
        sm.squad_id,
        sm.dwarf_id,
        SUM(CASE WHEN ds.date > sm.join_date THEN ds.level ELSE 0 END) -
        SUM(CASE WHEN ds.date <= sm.join_date THEN ds.level ELSE 0 END) AS combat_skill_improvement
    FROM squad_members sm
    JOIN dwarf_skills ds ON sm.dwarf_id = ds.dwarf_id
    JOIN skills s ON ds.skill_id = s.skill_id
    WHERE s.category = 'Combat'
    GROUP BY sm.squad_id, sm.dwarf_id
)

SELECT
    ms.squad_id,
    ms.name AS squad_name,
    ms.formation_type,
    d.name AS leader_name,
    -- Статистика сражений
    COALESCE(sbs.total_battles, 0) AS total_battles,
    COALESCE(sbs.victories, 0) AS victories,
    COALESCE(ROUND((sbs.victories::DECIMAL / NULLIF(sbs.total_battles, 0)) * 100, 2), 0.00) AS victory_percentage,
    COALESCE(ROUND((sbs.total_casualties::DECIMAL / NULLIF(sms.total_members_ever, 0)) * 100, 2), 0.00) AS casualty_rate,
    COALESCE(ROUND((sbs.total_enemy_casualties::DECIMAL / NULLIF(sbs.total_casualties, 0)) * 100, 2), 0.00) AS casualty_exchange_ratio,
    -- Статистика отряда
    COALESCE(sms.current_members, 0) AS current_members,
    COALESCE(sms.total_members_ever, 0) AS total_members_ever,
    COALESCE(ROUND((sms.current_members::DECIMAL / NULLIF(sms.total_members_ever, 0)) * 100, 2), 0.00) AS retention_rate,
    -- Среднее качество снаряжения отряда
    COALESCE(ROUND(ses.avg_equipment_quality, 2), 0.00) AS avg_equipment_quality
    -- Статистика тренировок
    COALESCE(ses.total_training_sessions, 0) AS total_training_sessions
    COALESCE(ROUND(avg_training_effectiveness, 2), 0.00) AS avg_training_effectiveness,
    COALESCE(ROUND(CORR(st.effectiveness::DECIMAL, CASE WHEN sb.outcome = 'Victory' THEN 1 ELSE 0 END), 2), 0.00)
    AS training_battle_correlation,
    -- Средний прирост боевых навыков членов отряда
    COALESCE(ROUND(AVG(sss.combat_skill_improvement), 2), 0.00) AS avg_combat_skill_improvement,
    -- Расчёт эффективности отряда с учётом весовых коэффициентов
    ROUND(
        (sbs.victories::DECIMAL / NULLIF(sbs.total_battles, 0)) * 0.4 +
        (1 - (sbs.total_casualties::DECIMAL / NULLIF(sms.total_members_ever, 0))) * 0.3 +
        (sms.current_members::DECIMAL / NULLIF(sms.total_members_ever, 0)) * 0.1 +
        (ses.avg_equipment_quality::DECIMAL / 10) * 0.1 +
        (sts.avg_training_effectiveness) * 0.1, 3) AS overall_effectiveness_score,
    JSON_OBJECT(
        'member_ids', (
            SELECT JSON_ARRAYAGG(sm.dwarf_id)
            FROM squad_members sm
            WHERE sm.squad_id = ms.squad_id
                  AND sm.exit_date IS NULL
        ),
        'equipment_ids', (
            SELECT JSON_ARRAYAGG(se.equipment_id)
            FROM squad_equpment se
            WHERE se.squad_id = ms.squad_id
        ),
        'battle_report_ids', (
            SELECT JSON_ARRAYAGG(sb.report_id)
            FROM squad_battles sb
            WHERE sb.squad_id = ms.squad_id
        ),
        'training_ids',(
            SELECT JSON_ARRAYAGG(st.schedule_id)
            FROM squad_training st
            WHERE st.squad_id = ms.squad_id
        )
    ) AS related_entities
FROM military_squads ms
JOIN dwarves d ON ms.leader_id = d.dwarf_id
LEFT JOIN squad_battle_stats sbs ON ms.squad_id = sbs.squad_id
LEFT JOIN squad_member_stats sms ON ms.squad_id = sms.squad_id
LEFT JOIN squad_equipment_stats ses ON ms.squad_id = ses.squad_id
LEFT JOIN squad_traning_stats sts ON ms.squad_id = sts.squad_id
LEFT JOIN squad_skill_stats sss ON ms.squad_id = sss.squad_id
GROUP BY
    ms.squad_id,
    ms.name,
    ms.formation_type,
    d.name,
    sbs.total_battles,
    sbs.victories,
    sbs.total_casualties,
    sbs.total_enemy_casualties,
    sms.current_members,
    sms.total_members_ever,
    ses.avg_equipment_quality,
    sts.total_training_sessions,
    sts.avg_training_effectiveness,
    sts.training_battle_correlation
ORDER BY
    overall_effectiveness_score DESC;
