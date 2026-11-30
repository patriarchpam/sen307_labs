-- ============================================================================
-- VUA-SEN307 Lab 7: Views, Stored Procedures and Triggers (Week 9 / Week 10)
-- Name: Pam Patriarch Yeipyeng      Matric: VUG/SEN/24/12478
-- File: lab7_logic.sql
-- ============================================================================

USE sen307_vug_sen_24_12478;

-- ============================================================================
-- PART 1: A VIEW (student_course_summary)
-- ============================================================================

CREATE OR REPLACE VIEW student_course_summary AS
SELECT s.student_id,
       s.matric_no,
       s.full_name,
       COUNT(e.course_id) AS total_courses
FROM Student s
LEFT JOIN Enrolment e ON s.student_id = e.student_id
GROUP BY s.student_id, s.matric_no, s.full_name;

-- Use the view like a table:
SELECT * FROM student_course_summary ORDER BY total_courses DESC, full_name ASC;

-- Your turn: Use the view to list only the students with 3 or more courses
SELECT *
FROM student_course_summary
WHERE total_courses >= 3
ORDER BY total_courses DESC, full_name ASC;

-- Explanation (Why a VIEW is better than copying the same JOIN into every query):
-- 1. Reusability (DRY): Complex LEFT JOIN and GROUP BY logic is defined once in the
--    database and queried like a simple table, keeping queries short and readable.
-- 2. Maintainability: If the schema or summary logic ever changes, updating the view
--    definition updates every query that depends on it in one place.
-- 3. Consistency & Accuracy: Prevents bugs caused by forgetting LEFT JOIN (vs INNER JOIN)
--    or mistakenly writing COUNT(*) instead of COUNT(e.course_id) across multiple queries.
-- 4. Security / Encapsulation: Users can be granted SELECT access to the view without
--    exposing all underlying columns of the base tables.


-- ============================================================================
-- PART 2: A STORED PROCEDURE (enroll_student)
-- ============================================================================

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

-- Test with a valid call, then an invalid (duplicate) call:
-- Student 19 (Zainab Bello) is not yet enrolled in Course 2 (SEN301)
CALL enroll_student(19, 2);   -- expected: Enrolment successful
CALL enroll_student(19, 2);   -- expected: Student is already registered for this course


-- ============================================================================
-- PART 3: A TRIGGER (trg_enrolment_capacity)
-- Business rule: a course cannot have more than 40 students in a session.
-- ============================================================================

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


-- ============================================================================
-- PART 4: TESTING THE TRIGGER AND CLEANING UP
-- ============================================================================

-- 1. Create 40 temporary test students (CAP0001 to CAP0040)
SET SESSION cte_max_recursion_depth = 1000;
INSERT INTO Student (matric_no, full_name)
WITH RECURSIVE seq(n) AS (SELECT 1 UNION ALL SELECT n + 1 FROM seq WHERE n < 40)
SELECT CONCAT('CAP', LPAD(n, 4, '0')), CONCAT('Capacity Test ', n) FROM seq;

-- 2. Fill course 3 up to exactly 40 students
SET @needed = 40 - (SELECT COUNT(*) FROM Enrolment WHERE course_id = 3);
PREPARE fill FROM
  'INSERT INTO Enrolment (student_id, course_id)
   SELECT student_id, 3 FROM Student
   WHERE matric_no LIKE ''CAP%'' ORDER BY student_id LIMIT ?';
EXECUTE fill USING @needed;
DEALLOCATE PREPARE fill;

SELECT COUNT(*) AS students_in_course_3 FROM Enrolment WHERE course_id = 3;

-- 3. The 41st enrolment must be rejected by the trigger (Error 1644)
CALL enroll_student((SELECT student_id FROM Student WHERE matric_no = 'CAP0040'), 3);

-- 4. Remove the temporary test data
SET SQL_SAFE_UPDATES = 0;

DELETE FROM Enrolment
WHERE student_id IN (SELECT student_id FROM Student WHERE matric_no LIKE 'CAP%');

DELETE FROM Student WHERE matric_no LIKE 'CAP%';

SET SQL_SAFE_UPDATES = 1;

-- Confirm temporary CAP students are removed
SELECT COUNT(*) AS remaining_cap_students FROM Student WHERE matric_no LIKE 'CAP%';
SELECT COUNT(*) AS students_in_course_3_after_cleanup FROM Enrolment WHERE course_id = 3;
