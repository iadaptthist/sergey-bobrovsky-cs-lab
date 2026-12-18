-- Занятие 4. 10. Ситуация усложняется ещё сильнее-2

-- 2*
WITH workshop_stats AS (
    SELECT
        w.workshop_id,
        w.name AS workshop_name,
        w.type AS workshop_type,
        COUNT(DISTINCT wc.dwarf_id) AS num_craftsdwarves,
        SUM(wp.quantity) AS total_quantity_produced,
        SUM(p.value * wp.quantity) AS total_production_value,
        COUNT(DISTINCT wp.production_date) AS production_date_count,
        EXTRACT(DAY FROM (MAX(wp.production_date) - MIN(wc.assignment_date))) AS total_production_days
    FROM
        workshops w
    LEFT JOIN
        workshop_craftsdwarves wc ON w.workshop_id = wc.workshop_id
    LEFT JOIN
        workshop_products wp ON w.workshop_id = wp.workshop_id
    LEFT JOIN
        products p ON wp.product_id = p.product_id
    GROUP BY
        w.workshop_id
),
material_stats AS (
    SELECT
        w.workshop_id,
        SUM(CASE WHEN wm.is_input = TRUE THEN wm.quantity ELSE 0 END) AS total_materials_used,
        SUM(CASE WHEN wm.is_input = FALSE THEN wm.quantity ELSE 0 END) AS total_materials_produced
    FROM
        workshops w
    LEFT JOIN
        workshop_materials wm ON w.workshop_id = wm.workshop_id
    GROUP BY
        w.workshop_id
),
craftsdwarf_stats AS (
    SELECT
        wc.workshop_id,
        wc.dwarf_id,
        AVG(p.quality::INTEGER) AS avg_quality,
        AVG(ds.level) AS avg_skill_level
    FROM
        workshop_craftsdwarves wc
    JOIN
        dwarf_skills ds ON wc.dwarf_id = ds.dwarf_id
    JOIN
        skills s ON ds.skill_id = s.skill_id
    LEFT JOIN
        products p ON p.created_by = wc.dwarf_id
    WHERE
        s.category = 'Crafting'
    GROUP BY
        wc.workshop_id,
        wc.dwarf_id
)
SELECT
    ws.workshop_id,
    ws.workshop_name,
    ws.workshop_type,
    ws.num_craftsdwarves,
    COALESCE(ws.total_quantity_produced, 0) AS total_quantity_produced,
    COALESCE(ws.total_production_value, 0) AS total_production_value,
    COALESCE(ROUND(ws.total_quantity_produced::DECIMAL / NULLIF(ws.total_production_days, 0), 2),
        0) AS daily_production_rate,
    COALESCE(ROUND(ws.total_production_value::DECIMAL / NULLIF(ms.total_materials_used, 0), 2),
        0) AS value_per_material_unit,
    COALESCE(ROUND((ws.production_date_count::DECIMAL / NULLIF(ws.total_production_days, 0)) * 100, 2), 
        0) AS workshop_utilization_percent,
    COALESCE(ROUND(ms.total_materials_produced::DECIMAL / NULLIF(ms.total_materials_used, 0), 2),
        0) AS material_conversion_ratio,
    COALESCE(ROUND(AVG(cs.avg_skill_level), 2), 0) AS average_craftsdwarf_skill,
    AVG(cs.avg_skill_level / NULLIF(cs.avg_quality, 0)) AS skill_quality_correlation,
    JSON_OBJECT(
        'craftsdwarf_ids', (
        SELECT JSON_ARRAYAGG(wc.dwarf_id)
        FROM workshop_craftsdwarves wc
        WHERE wc.workshop_id = ws.workshop_id
        ),
        'product_ids', (
        SELECT JSON_ARRAYAGG(DISTINCT wp.product_id)
        FROM workshop_products wp
        WHERE wp.workshop_id = ws.workshop_id
        ),
        'material_ids', (
        SELECT JSON_ARRAYAGG(DISTINCT wm.material_id)
        FROM workshop_materials wm
        WHERE wm.workshop_id = ws.workshop_id
        ),
        'project_ids', (
        SELECT JSON_ARRAYAGG(p.project_id)
        FROM projects p
        WHERE p.workshop_id = ws.workshop_id
        )
    ) AS related_entities
FROM
    workshop_stats ws
LEFT JOIN
    material_stats ms ON ws.workshop_id = ms.workshop_id
LEFT JOIN
    craftsdwarf_stats cs ON ws.workshop_id = cs.workshop_id
GROUP BY
    ws.workshop_id,
    ws.workshop_name,
    ws.workshop_type,
    ws.num_craftsdwarves,
    ws.total_quantity_produced,
    ws.total_production_value,
    ws.total_production_days,
    ws.production_date_count,
    ms.total_materials_used,
    ms.total_materials_produced
ORDER BY
    ws.total_production_value DESC;
