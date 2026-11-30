# VUA-SEN307 Database Systems — Lab 7 Practical Lab Report
**Lab 7: Views, Stored Procedures and Triggers (Week 9 / Week 10 Submission)**

---

### Student Information
- **Name:** Pam Patriarch Yeipyeng
- **Matriculation Number:** VUG/SEN/24/12478
- **Department:** Department of Software Engineering
- **Institution:** Veritas University, Abuja
- **Course:** VUA-SEN307 Database Systems (Year 2026/2027)
- **Database:** `sen307_vug_sen_24_12478`

---

## 1. Objectives & Overview
The objectives of this practical session were to:
1. Create a reusable database `VIEW` (`student_course_summary`) that simplifies a frequently used `LEFT JOIN` and `GROUP BY` query.
2. Write a parameterized **Stored Procedure** (`enroll_student`) that uses `IF NOT EXISTS` conditional logic to prevent duplicate course registrations cleanly.
3. Implement a `BEFORE INSERT` **Trigger** (`trg_enrolment_capacity`) that automatically enforces a business rule (maximum capacity of 40 students per course per academic session) using `SIGNAL SQLSTATE '45000'`.
4. Test the stored procedure and trigger with both valid and invalid inputs, verify **Error 1644**, and clean up temporary `CAP%` test records.

---

## 2. Part 1: Creating and Querying a View (`student_course_summary`)

### View Definition
```sql
CREATE OR REPLACE VIEW student_course_summary AS
SELECT s.student_id,
       s.matric_no,
       s.full_name,
       COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e ON s.student_id = e.student_id
GROUP BY s.student_id, s.matric_no, s.full_name;
```

### "Your Turn": Students with 3 or More Courses
```sql
SELECT *
FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC, full_name ASC;
```
```text
+------------+------------------+------------------------+---------------+
| student_id | matric_no        | full_name              | total_courses |
+------------+------------------+------------------------+---------------+
|          8 | VUG/CSC/24/12008 | Aisha Mohammed         |             3 |
|          9 | VUG/AIN/24/12009 | Babatunde Ogunleye     |             3 |
|         12 | VUG/AIN/24/12012 | Blessing Eze           |             3 |
|          6 | VUG/CSC/24/12006 | Fatima Abubakar        |             3 |
|          7 | VUG/CSC/24/12007 | Kelechi Nnaji          |             3 |
|         10 | VUG/AIN/24/12010 | Nneka Chukwu           |             3 |
|          3 | VUG/SEN/24/12478 | Pam Patriarch Yeipyeng |             3 |
|         11 | VUG/AIN/24/12011 | Usman Garba            |             3 |
+------------+------------------+------------------------+---------------+
8 rows in set (0.00 sec)
```

### Why a View Is Better Than Copying the Same `JOIN` into Every Query
1. **Reusability (Don't Repeat Yourself):** Complex multi-table `LEFT JOIN` and `GROUP BY` logic is written once and queried like a simple table (`SELECT * FROM student_course_summary WHERE total_courses >= 3`).
2. **Centralized Maintainability:** If the underlying table structure or aggregation rule changes, updating the view definition updates every dependent report automatically.
3. **Consistency & Error Prevention:** Eliminates the risk of accidentally writing `INNER JOIN` (which drops zero-enrolment students) or `COUNT(*)` instead of `COUNT(e.course_id)` in individual queries.
4. **Security & Abstraction:** Database administrators can grant users `SELECT` privileges on the summary view without exposing raw underlying tables.

---

## 3. Part 2: Stored Procedure (`enroll_student`)

### Procedure Definition
```sql
DROP PROCEDURE IF EXISTS enroll_student;

DELIMITER //
CREATE PROCEDURE enroll_student(IN p_student_id INT, IN p_course_id INT)
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM Enrolment
    WHERE student_id = p_student_id AND course_id = p_course_id
  ) THEN
    INSERT INTO Enrolment (student_id, course_id) VALUES (p_student_id, p_course_id);
    SELECT 'Enrolment successful' AS message;
  ELSE
    SELECT 'Student is already registered for this course' AS message;
  END IF;
END //
DELIMITER ;
```

### Valid Call vs. Duplicate (Rejected) Call
```sql
CALL enroll_student(19, 2);   -- First call (valid)
```
```text
+----------------------+
| message              |
+----------------------+
| Enrolment successful |
+----------------------+
1 row in set (0.01 sec)
Query OK, 0 rows affected (0.01 sec)
```

```sql
CALL enroll_student(19, 2);   -- Second call (duplicate rejected)
```
```text
+-----------------------------------------------+
| message                                       |
+-----------------------------------------------+
| Student is already registered for this course |
+-----------------------------------------------+
1 row in set (0.00 sec)
Query OK, 0 rows affected (0.00 sec)
```

---

## 4. Part 3 & Part 4: Capacity Trigger (`trg_enrolment_capacity`) and Testing

### Trigger Definition
```sql
DROP TRIGGER IF EXISTS trg_enrolment_capacity;

DELIMITER //
CREATE TRIGGER trg_enrolment_capacity
BEFORE INSERT ON Enrolment
FOR EACH ROW
BEGIN
  DECLARE current_count INT;

  SELECT COUNT(*) INTO current_count
  FROM Enrolment
  WHERE course_id = NEW.course_id
    AND academic_session = NEW.academic_session;

  IF current_count >= 40 THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Enrolment rejected: course has reached its maximum capacity of 40 students';
  END IF;
END //
DELIMITER ;
```

### Trigger Capacity Test (Filling Course 3 to 40 Students, Rejecting the 41st)
```sql
SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;
```
```text
+----------------------+
| students_in_course_3 |
+----------------------+
|                   40 |
+----------------------+
```

```sql
-- Attempt to enrol 41st student into Course 3 via stored procedure
CALL enroll_student((SELECT student_id FROM Student WHERE matric_no = 'CAP0040'), 3);
```
```text
ERROR 1644 (45000): Enrolment rejected: course has reached its maximum capacity of 40 students
```

### Cleanup Verification (Removing Temporary `CAP%` Students)
```sql
SET SQL_SAFE_UPDATES = 0;
DELETE FROM Enrolment
WHERE student_id IN (SELECT student_id FROM Student WHERE matric_no LIKE 'CAP%');
DELETE FROM Student WHERE matric_no LIKE 'CAP%';
SET SQL_SAFE_UPDATES = 1;

SELECT COUNT(*) AS remaining_cap_students FROM Student WHERE matric_no LIKE 'CAP%';
```
```text
+------------------------+
| remaining_cap_students |
+------------------------+
|                      0 |
+------------------------+
```

---

## 5. Submission Checklist Verification
- [x] **`lab7_logic.sql`**: Saved in both `week10/lab7_logic.sql` and `week09/lab7_logic.sql` with the view, the stored procedure, the trigger, and all test + cleanup statements.
- [x] **Screenshot of a successful `enroll_student` call**: Saved as `enroll_student_successful.png` and `enroll_student_valid_and_duplicate.png`.
- [x] **Screenshot of a rejected call (duplicate enrolment, and Error 1644 capacity rejection)**: Saved as `enroll_student_duplicate_rejected.png` and `error_1644_capacity_rejected.png`.
- [x] **Temporary `CAP` students removed**: Verified with cleanup `DELETE` statements and count confirmation (`0` remaining).
- [x] **All files pushed to GitHub**: Committed and pushed to `main`.
