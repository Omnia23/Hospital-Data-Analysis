
USE HospitalManagementDB;
GO

-- ════════════════════════════════════════════════════════════
-- QUERY 01 — Total Revenue per Month
--            Shows monthly revenue trend from paid bills
-- ════════════════════════════════════════════════════════════
SELECT
    YEAR(b.bill_date)                          AS bill_year,
    MONTH(b.bill_date)                         AS bill_month,
    DATENAME(MONTH, b.bill_date)               AS month_name,
    COUNT(b.bill_id)                           AS total_bills,
    SUM(b.amount)                              AS total_revenue,
    SUM(SUM(b.amount)) OVER (
        PARTITION BY YEAR(b.bill_date)
        ORDER BY MONTH(b.bill_date)
        ROWS UNBOUNDED PRECEDING
    )                                          AS cumulative_revenue_ytd
FROM billing b
WHERE b.payment_status = 'Paid'
GROUP BY
    YEAR(b.bill_date),
    MONTH(b.bill_date),
    DATENAME(MONTH, b.bill_date)
ORDER BY
    bill_year,
    bill_month;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 02 — Top 5 Doctors by Number of Appointments
--            Includes completion rate per doctor
-- ════════════════════════════════════════════════════════════
SELECT TOP 5
    d.doctor_id,
    d.first_name + ' ' + d.last_name          AS doctor_name,
    d.specialization,
    d.hospital_branch,
    COUNT(a.appointment_id)                    AS total_appointments,
    SUM(CASE WHEN a.status = 'Completed' THEN 1 ELSE 0 END)
                                               AS completed,
    CAST(
        SUM(CASE WHEN a.status = 'Completed' THEN 1.0 ELSE 0 END)
        / COUNT(a.appointment_id) * 100
    AS DECIMAL(5,2))                           AS completion_rate_pct,
    RANK() OVER (ORDER BY COUNT(a.appointment_id) DESC)
                                               AS appointment_rank
FROM doctors d
JOIN appointments a ON a.doctor_id = d.doctor_id
GROUP BY
    d.doctor_id, d.first_name, d.last_name,
    d.specialization, d.hospital_branch
ORDER BY total_appointments DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 03 — Most Common Treatment Types
--            Ranked by frequency and total revenue generated
-- ════════════════════════════════════════════════════════════
SELECT
    t.treatment_type,
    COUNT(t.treatment_id)                      AS treatment_count,
    CAST(AVG(t.cost) AS DECIMAL(10,2))         AS avg_cost,
    CAST(SUM(t.cost) AS DECIMAL(12,2))         AS total_revenue,
    RANK() OVER (ORDER BY COUNT(t.treatment_id) DESC)
                                               AS frequency_rank,
    RANK() OVER (ORDER BY SUM(t.cost) DESC)    AS revenue_rank
FROM treatments t
GROUP BY t.treatment_type
ORDER BY treatment_count DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 04 — Revenue by Doctor
--            Total revenue generated through each doctor's
--            appointments → treatments → billing
-- ════════════════════════════════════════════════════════════
SELECT
    d.doctor_id,
    d.first_name + ' ' + d.last_name          AS doctor_name,
    d.specialization,
    d.hospital_branch,
    COUNT(DISTINCT a.appointment_id)           AS total_appointments,
    COUNT(t.treatment_id)                      AS total_treatments,
    CAST(SUM(b.amount) AS DECIMAL(12,2))       AS total_revenue,
    CAST(AVG(b.amount) AS DECIMAL(10,2))       AS avg_revenue_per_bill,
    DENSE_RANK() OVER (ORDER BY SUM(b.amount) DESC)
                                               AS revenue_rank
FROM doctors d
JOIN appointments  a ON a.doctor_id     = d.doctor_id
JOIN treatments    t ON t.appointment_id = a.appointment_id
JOIN billing       b ON b.treatment_id  = t.treatment_id
WHERE b.payment_status = 'Paid'
GROUP BY
    d.doctor_id, d.first_name, d.last_name,
    d.specialization, d.hospital_branch
ORDER BY total_revenue DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 05 — Patients with the Most Hospital Visits
--            Top 20 most frequent patients
-- ════════════════════════════════════════════════════════════
SELECT TOP 20
    p.patient_id,
    p.first_name + ' ' + p.last_name          AS patient_name,
    p.gender,
    DATEDIFF(YEAR, p.date_of_birth, GETDATE()) AS age,
    p.insurance_provider,
    COUNT(a.appointment_id)                    AS total_visits,
    SUM(CASE WHEN a.status = 'Completed' THEN 1 ELSE 0 END)
                                               AS completed_visits,
    MIN(a.appointment_date)                    AS first_visit,
    MAX(a.appointment_date)                    AS last_visit,
    DATEDIFF(DAY,
        MIN(a.appointment_date),
        MAX(a.appointment_date))               AS days_as_patient
FROM patients p
JOIN appointments a ON a.patient_id = p.patient_id
GROUP BY
    p.patient_id, p.first_name, p.last_name,
    p.gender, p.date_of_birth, p.insurance_provider
ORDER BY total_visits DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 06 — Unpaid Bills Analysis
--            All bills with status Pending or Overdue,
--            with patient and treatment details
-- ════════════════════════════════════════════════════════════
SELECT
    b.bill_id,
    p.first_name + ' ' + p.last_name          AS patient_name,
    p.contact_number,
    p.email,
    t.treatment_type,
    b.bill_date,
    b.amount,
    b.payment_status,
    DATEDIFF(DAY, b.bill_date, GETDATE())      AS days_outstanding,
    CASE
        WHEN DATEDIFF(DAY, b.bill_date, GETDATE()) > 90 THEN 'Critical'
        WHEN DATEDIFF(DAY, b.bill_date, GETDATE()) > 30 THEN 'High'
        ELSE 'Normal'
    END                                        AS urgency_flag
FROM billing b
JOIN patients   p ON p.patient_id   = b.patient_id
JOIN treatments t ON t.treatment_id = b.treatment_id
WHERE b.payment_status IN ('Pending', 'Overdue')
ORDER BY b.amount DESC, days_outstanding DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 07 — Average Treatment Cost by Type and Specialization
--            Helps identify the most expensive care areas
-- ════════════════════════════════════════════════════════════
SELECT
    d.specialization,
    t.treatment_type,
    COUNT(t.treatment_id)                      AS treatment_count,
    CAST(MIN(t.cost)  AS DECIMAL(10,2))        AS min_cost,
    CAST(AVG(t.cost)  AS DECIMAL(10,2))        AS avg_cost,
    CAST(MAX(t.cost)  AS DECIMAL(10,2))        AS max_cost,
    CAST(STDEV(t.cost) AS DECIMAL(10,2))       AS cost_std_dev,
    CAST(
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY t.cost)
        OVER (PARTITION BY d.specialization, t.treatment_type)
    AS DECIMAL(10,2))                          AS median_cost
FROM treatments    t
JOIN appointments  a ON a.appointment_id = t.appointment_id
JOIN doctors       d ON d.doctor_id      = a.doctor_id
GROUP BY d.specialization, t.treatment_type
ORDER BY d.specialization, avg_cost DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 08 — Appointments per Department (Specialization)
--            Breakdown by status within each specialty
-- ════════════════════════════════════════════════════════════
SELECT
    d.specialization,
    COUNT(a.appointment_id)                    AS total_appointments,
    SUM(CASE WHEN a.status = 'Completed'  THEN 1 ELSE 0 END) AS completed,
    SUM(CASE WHEN a.status = 'Scheduled'  THEN 1 ELSE 0 END) AS scheduled,
    SUM(CASE WHEN a.status = 'Cancelled'  THEN 1 ELSE 0 END) AS cancelled,
    SUM(CASE WHEN a.status = 'No-Show'    THEN 1 ELSE 0 END) AS no_show,
    CAST(
        SUM(CASE WHEN a.status = 'Cancelled' THEN 1.0 ELSE 0 END)
        / COUNT(a.appointment_id) * 100
    AS DECIMAL(5,2))                           AS cancellation_rate_pct,
    CAST(
        SUM(CASE WHEN a.status = 'Completed' THEN 1.0 ELSE 0 END)
        / COUNT(a.appointment_id) * 100
    AS DECIMAL(5,2))                           AS completion_rate_pct
FROM appointments a
JOIN doctors d ON d.doctor_id = a.doctor_id
GROUP BY d.specialization
ORDER BY total_appointments DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 09 — Appointment Cancellation Rate by Month & Branch
--            Identifies operational problem periods
-- ════════════════════════════════════════════════════════════
SELECT
    d.hospital_branch,
    YEAR(a.appointment_date)                   AS appt_year,
    MONTH(a.appointment_date)                  AS appt_month,
    DATENAME(MONTH, a.appointment_date)        AS month_name,
    COUNT(a.appointment_id)                    AS total_appointments,
    SUM(CASE WHEN a.status = 'Cancelled' THEN 1 ELSE 0 END)
                                               AS cancellations,
    CAST(
        SUM(CASE WHEN a.status = 'Cancelled' THEN 1.0 ELSE 0 END)
        / COUNT(a.appointment_id) * 100
    AS DECIMAL(5,2))                           AS cancellation_rate_pct,
    AVG(
        SUM(CASE WHEN a.status = 'Cancelled' THEN 1.0 ELSE 0 END)
        / COUNT(a.appointment_id) * 100
    ) OVER (
        PARTITION BY d.hospital_branch
        ORDER BY YEAR(a.appointment_date), MONTH(a.appointment_date)
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    )                                          AS rolling_3m_cancel_rate
FROM appointments a
JOIN doctors d ON d.doctor_id = a.doctor_id
GROUP BY
    d.hospital_branch,
    YEAR(a.appointment_date),
    MONTH(a.appointment_date),
    DATENAME(MONTH, a.appointment_date)
ORDER BY d.hospital_branch, appt_year, appt_month;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 10 — Revenue by Payment Method
--            Helps finance team understand cash flow sources
-- ════════════════════════════════════════════════════════════
SELECT
    b.payment_method,
    COUNT(b.bill_id)                           AS total_transactions,
    CAST(SUM(b.amount)  AS DECIMAL(12,2))      AS total_revenue,
    CAST(AVG(b.amount)  AS DECIMAL(10,2))      AS avg_transaction_value,
    CAST(MIN(b.amount)  AS DECIMAL(10,2))      AS min_amount,
    CAST(MAX(b.amount)  AS DECIMAL(10,2))      AS max_amount,
    CAST(
        SUM(b.amount) * 100.0
        / SUM(SUM(b.amount)) OVER ()
    AS DECIMAL(5,2))                           AS revenue_share_pct
FROM billing b
WHERE b.payment_status = 'Paid'
GROUP BY b.payment_method
ORDER BY total_revenue DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 11 — Daily & Weekly Appointment Trends
--            Identifies busiest days and weeks of the year
-- ════════════════════════════════════════════════════════════
SELECT
    a.appointment_date,
    DATENAME(WEEKDAY, a.appointment_date)      AS day_of_week,
    DATEPART(WEEK,    a.appointment_date)      AS week_number,
    YEAR(a.appointment_date)                   AS appt_year,
    COUNT(a.appointment_id)                    AS daily_appointments,
    SUM(COUNT(a.appointment_id)) OVER (
        ORDER BY a.appointment_date
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    )                                          AS rolling_7day_total,
    AVG(CAST(COUNT(a.appointment_id) AS FLOAT)) OVER (
        ORDER BY a.appointment_date
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    )                                          AS rolling_30day_avg
FROM appointments a
WHERE a.status IN ('Completed', 'Scheduled')
GROUP BY a.appointment_date
ORDER BY a.appointment_date;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 12 — Patient Retention Analysis
--            Classifies patients by visit frequency and
--            identifies those not seen in 12+ months
-- ════════════════════════════════════════════════════════════
WITH patient_visits AS (
    SELECT
        p.patient_id,
        p.first_name + ' ' + p.last_name      AS patient_name,
        p.insurance_provider,
        COUNT(a.appointment_id)                AS total_visits,
        MIN(a.appointment_date)                AS first_visit_date,
        MAX(a.appointment_date)                AS last_visit_date,
        DATEDIFF(MONTH,
            MIN(a.appointment_date),
            MAX(a.appointment_date))           AS patient_tenure_months
    FROM patients p
    LEFT JOIN appointments a
        ON a.patient_id = p.patient_id
        AND a.status    = 'Completed'
    GROUP BY p.patient_id, p.first_name, p.last_name, p.insurance_provider
)
SELECT
    pv.*,
    DATEDIFF(DAY, pv.last_visit_date, GETDATE())
                                               AS days_since_last_visit,
    CASE
        WHEN pv.total_visits = 0              THEN 'Never Visited'
        WHEN pv.total_visits = 1              THEN 'One-Time Patient'
        WHEN pv.total_visits BETWEEN 2 AND 5  THEN 'Occasional Patient'
        WHEN pv.total_visits BETWEEN 6 AND 15 THEN 'Regular Patient'
        ELSE                                       'Loyal Patient'
    END                                        AS patient_segment,
    CASE
        WHEN DATEDIFF(DAY, pv.last_visit_date, GETDATE()) > 365
        THEN 'At Risk of Churn'
        ELSE 'Active'
    END                                        AS retention_flag
FROM patient_visits pv
ORDER BY pv.total_visits DESC, days_since_last_visit DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 13 — Doctor Performance Dashboard
--            Composite score: appointments, treatments,
--            revenue and avg patient satisfaction proxy
-- ════════════════════════════════════════════════════════════
WITH doctor_stats AS (
    SELECT
        d.doctor_id,
        d.first_name + ' ' + d.last_name      AS doctor_name,
        d.specialization,
        d.hospital_branch,
        d.years_experience,
        COUNT(DISTINCT a.appointment_id)       AS total_appointments,
        COUNT(DISTINCT t.treatment_id)         AS total_treatments,
        COUNT(DISTINCT a.patient_id)           AS unique_patients,
        CAST(SUM(b.amount) AS DECIMAL(12,2))   AS total_revenue,
        CAST(AVG(b.amount) AS DECIMAL(10,2))   AS avg_bill_value,
        SUM(CASE WHEN a.status = 'Completed' THEN 1 ELSE 0 END)
                                               AS completed_appts,
        SUM(CASE WHEN a.status = 'Cancelled' THEN 1 ELSE 0 END)
                                               AS cancelled_appts
    FROM doctors       d
    LEFT JOIN appointments  a ON a.doctor_id     = d.doctor_id
    LEFT JOIN treatments    t ON t.appointment_id = a.appointment_id
    LEFT JOIN billing       b ON b.treatment_id  = t.treatment_id
                              AND b.payment_status = 'Paid'
    GROUP BY
        d.doctor_id, d.first_name, d.last_name,
        d.specialization, d.hospital_branch, d.years_experience
)
SELECT
    ds.*,
    CAST(
        ds.completed_appts * 100.0
        / NULLIF(ds.total_appointments, 0)
    AS DECIMAL(5,2))                           AS completion_rate_pct,
    CAST(
        ds.total_revenue
        / NULLIF(ds.total_appointments, 0)
    AS DECIMAL(10,2))                          AS revenue_per_appointment,
    NTILE(4) OVER (ORDER BY ds.total_revenue)  AS revenue_quartile,
    NTILE(4) OVER (ORDER BY ds.total_appointments)
                                               AS volume_quartile
FROM doctor_stats ds
ORDER BY ds.total_revenue DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 14 — Most Profitable Treatments
--            Combines frequency × average cost to find
--            the highest-value treatment categories
-- ════════════════════════════════════════════════════════════
WITH treatment_revenue AS (
    SELECT
        t.treatment_type,
        COUNT(t.treatment_id)                  AS treatment_count,
        CAST(AVG(t.cost)  AS DECIMAL(10,2))    AS avg_cost,
        CAST(SUM(t.cost)  AS DECIMAL(12,2))    AS total_potential_revenue,
        CAST(SUM(
            CASE WHEN b.payment_status = 'Paid'
                 THEN b.amount ELSE 0 END
        ) AS DECIMAL(12,2))                    AS total_collected_revenue,
        SUM(CASE WHEN b.payment_status = 'Paid'    THEN 1 ELSE 0 END) AS paid_count,
        SUM(CASE WHEN b.payment_status = 'Pending' THEN 1 ELSE 0 END) AS pending_count,
        SUM(CASE WHEN b.payment_status = 'Overdue' THEN 1 ELSE 0 END) AS overdue_count
    FROM treatments t
    LEFT JOIN billing b ON b.treatment_id = t.treatment_id
    GROUP BY t.treatment_type
)
SELECT
    tr.*,
    CAST(
        tr.total_collected_revenue * 100.0
        / NULLIF(tr.total_potential_revenue, 0)
    AS DECIMAL(5,2))                           AS collection_efficiency_pct,
    CAST(
        tr.total_collected_revenue
        / NULLIF(tr.treatment_count, 0)
    AS DECIMAL(10,2))                          AS collected_revenue_per_treatment,
    RANK() OVER (ORDER BY tr.total_collected_revenue DESC)
                                               AS profitability_rank
FROM treatment_revenue tr
ORDER BY total_collected_revenue DESC;
GO


-- ════════════════════════════════════════════════════════════
-- QUERY 15 — Peak Appointment Hours & Time-Slot Utilization
--            Reveals busiest time slots across all branches
-- ════════════════════════════════════════════════════════════
WITH hourly_data AS (
    SELECT
        DATEPART(HOUR, a.appointment_time)     AS appt_hour,
        d.hospital_branch,
        COUNT(a.appointment_id)                AS total_appointments,
        SUM(CASE WHEN a.status = 'Completed' THEN 1 ELSE 0 END)
                                               AS completed,
        SUM(CASE WHEN a.status = 'No-Show'   THEN 1 ELSE 0 END)
                                               AS no_shows
    FROM appointments a
    JOIN doctors d ON d.doctor_id = a.doctor_id
    GROUP BY DATEPART(HOUR, a.appointment_time), d.hospital_branch
)
SELECT
    hd.appt_hour,
    CAST(hd.appt_hour AS VARCHAR) + ':00 - '
        + CAST(hd.appt_hour + 1 AS VARCHAR) + ':00'
                                               AS time_slot,
    hd.hospital_branch,
    hd.total_appointments,
    hd.completed,
    hd.no_shows,
    CAST(
        hd.total_appointments * 100.0
        / SUM(hd.total_appointments) OVER (PARTITION BY hd.hospital_branch)
    AS DECIMAL(5,2))                           AS slot_share_pct,
    RANK() OVER (
        PARTITION BY hd.hospital_branch
        ORDER BY hd.total_appointments DESC
    )                                          AS hour_rank_in_branch,
    CASE
        WHEN RANK() OVER (
            PARTITION BY hd.hospital_branch
            ORDER BY hd.total_appointments DESC
        ) <= 3 THEN 'Peak'
        WHEN RANK() OVER (
            PARTITION BY hd.hospital_branch
            ORDER BY hd.total_appointments DESC
        ) <= 6 THEN 'Moderate'
        ELSE        'Off-Peak'
    END                                        AS slot_category
FROM hourly_data hd
ORDER BY hd.hospital_branch, hd.appt_hour;
GO

