CREATE DATABASE HospitalManagementDB;
use HospitalManagementDB;
CREATE TABLE patients (
    patient_id          INT             NOT NULL IDENTITY(1,1),
    first_name          NVARCHAR(50)    NOT NULL,
    last_name           NVARCHAR(50)    NOT NULL,
    gender              NVARCHAR(10)    NOT NULL,
    date_of_birth       DATE            NOT NULL,
    contact_number      NVARCHAR(20)    NOT NULL,
    address             NVARCHAR(255)   NOT NULL,
    registration_date   DATE            NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    insurance_provider  NVARCHAR(100)   NULL,
    insurance_number    NVARCHAR(50)    NULL,
    email               NVARCHAR(150)   NOT NULL,
 
    CONSTRAINT PK_patients            PRIMARY KEY (patient_id),
    CONSTRAINT UQ_patients_email      UNIQUE      (email),
    CONSTRAINT CHK_patients_gender    CHECK       (gender IN ('Male','Female','Other'))
);
CREATE TABLE doctors (
    doctor_id           INT             NOT NULL IDENTITY(1,1),
    first_name          NVARCHAR(50)    NOT NULL,
    last_name           NVARCHAR(50)    NOT NULL,
    specialization      NVARCHAR(100)   NOT NULL,
    phone_number        NVARCHAR(20)    NOT NULL,
    years_experience    TINYINT         NOT NULL,
    hospital_branch     NVARCHAR(100)   NOT NULL,
    email               NVARCHAR(150)   NOT NULL,
 
    CONSTRAINT PK_doctors             PRIMARY KEY (doctor_id),
    CONSTRAINT UQ_doctors_email       UNIQUE      (email),
    CONSTRAINT CHK_doctors_experience CHECK       (years_experience >= 0 AND years_experience <= 60)
);
CREATE TABLE appointments (
    appointment_id      INT             NOT NULL IDENTITY(1,1),
    patient_id          INT             NOT NULL,
    doctor_id           INT             NOT NULL,
    appointment_date    DATE            NOT NULL,
    appointment_time    TIME(0)         NOT NULL,
    reason_for_visit    NVARCHAR(255)   NOT NULL,
    status              NVARCHAR(20)    NOT NULL DEFAULT 'Scheduled',
 
    CONSTRAINT PK_appointments        PRIMARY KEY (appointment_id),
    CONSTRAINT FK_appt_patient        FOREIGN KEY (patient_id)  REFERENCES patients (patient_id),
    CONSTRAINT FK_appt_doctor         FOREIGN KEY (doctor_id)   REFERENCES doctors  (doctor_id),
    CONSTRAINT CHK_appt_status        CHECK       (status IN ('Scheduled','Completed','Cancelled','No-Show'))
);
CREATE TABLE treatments (
    treatment_id        INT             NOT NULL IDENTITY(1,1),
    appointment_id      INT             NOT NULL,
    treatment_type      NVARCHAR(100)   NOT NULL,
    description         NVARCHAR(500)   NULL,
    cost                DECIMAL(10,2)   NOT NULL,
    treatment_date      DATE            NOT NULL,
 
    CONSTRAINT PK_treatments          PRIMARY KEY (treatment_id),
    CONSTRAINT FK_treat_appointment   FOREIGN KEY (appointment_id) REFERENCES appointments (appointment_id),
    CONSTRAINT CHK_treatments_cost    CHECK       (cost >= 0)
);
CREATE TABLE billing (
    bill_id             INT             NOT NULL IDENTITY(1,1),
    patient_id          INT             NOT NULL,
    treatment_id        INT             NOT NULL,
    bill_date           DATE            NOT NULL DEFAULT CAST(GETDATE() AS DATE),
    amount              DECIMAL(10,2)   NOT NULL,
    payment_method      NVARCHAR(50)    NULL,
    payment_status      NVARCHAR(20)    NOT NULL DEFAULT 'Pending',
 
    CONSTRAINT PK_billing             PRIMARY KEY (bill_id),
    CONSTRAINT FK_bill_patient        FOREIGN KEY (patient_id)   REFERENCES patients   (patient_id),
    CONSTRAINT FK_bill_treatment      FOREIGN KEY (treatment_id) REFERENCES treatments (treatment_id),
    CONSTRAINT CHK_billing_amount     CHECK       (amount >= 0),
    CONSTRAINT CHK_billing_status     CHECK       (payment_status IN ('Paid','Pending','Overdue','Waived')),
    CONSTRAINT CHK_billing_method     CHECK       (payment_method IN (
                                          'Credit Card','Debit Card','Cash',
                                          'Insurance','Bank Transfer','Online Payment'))
);
CREATE INDEX IX_appointments_patient   ON appointments (patient_id);
CREATE INDEX IX_appointments_doctor    ON appointments (doctor_id);
CREATE INDEX IX_appointments_date      ON appointments (appointment_date);
CREATE INDEX IX_appointments_status    ON appointments (status);
CREATE INDEX IX_treatments_appointment ON treatments   (appointment_id);
CREATE INDEX IX_treatments_type        ON treatments   (treatment_type);
CREATE INDEX IX_billing_patient        ON billing      (patient_id);
CREATE INDEX IX_billing_status         ON billing      (payment_status);
CREATE INDEX IX_billing_date           ON billing      (bill_date);
