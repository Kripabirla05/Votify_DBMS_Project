-- Votify DBMS Phase 4 SQL script
-- Execute supporting-table setup first, then stored programs and tests.
-- Review test IDs against your Phase 3 data before executing write operations.

USE Votify;
CREATE TABLE IF NOT EXISTS Category_Result_Report (
    Report_ID INT AUTO_INCREMENT PRIMARY KEY,
    ElectionID INT NOT NULL,
    CategoryID INT NOT NULL,
    CandidateAppID INT NOT NULL,
    Candidate_Name VARCHAR(101) NOT NULL,
    Candidate_Votes INT NOT NULL DEFAULT 0,
    Category_Total_Votes INT NOT NULL DEFAULT 0,
    Vote_Share_Percent DECIMAL(6,2) NOT NULL DEFAULT 0.00,
    Generated_At DATETIME NOT NULL,
    UNIQUE (CategoryID, CandidateAppID),
    FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE,
    FOREIGN KEY (CategoryID) REFERENCES CATEGORY(CategoryID) ON DELETE CASCADE,
    FOREIGN KEY (CandidateAppID) REFERENCES CANDIDATE(CandidateAppID) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS Category_Closure_Log (
    Closure_Log_ID INT AUTO_INCREMENT PRIMARY KEY,
    CategoryID INT NOT NULL,
    ElectionID INT NOT NULL,
    Previous_Status VARCHAR(20) NOT NULL,
    New_Status VARCHAR(20) NOT NULL,
    Cutoff_Date DATETIME NOT NULL,
    Processed_At DATETIME NOT NULL,
    FOREIGN KEY (CategoryID) REFERENCES CATEGORY(CategoryID) ON DELETE CASCADE,
    FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS Category_Audit_Log (
    Audit_ID INT AUTO_INCREMENT PRIMARY KEY,
    CategoryID INT NOT NULL,
    ElectionID INT NOT NULL,
    Old_Status VARCHAR(20) NOT NULL,
    New_Status VARCHAR(20) NOT NULL,
    Changed_At DATETIME NOT NULL,
    Change_Source VARCHAR(60) NOT NULL,
    FOREIGN KEY (CategoryID) REFERENCES CATEGORY(CategoryID) ON DELETE CASCADE,
    FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE
);
DROP PROCEDURE IF EXISTS Generate_Category_Result_Report;
DELIMITER //
CREATE PROCEDURE Generate_Category_Result_Report()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_election_id INT;
    DECLARE v_category_id INT;
    DECLARE v_candidate_id INT;
    DECLARE v_candidate_name VARCHAR(101);
    DECLARE v_candidate_votes INT DEFAULT 0;
    DECLARE v_total_votes INT DEFAULT 0;
    DECLARE v_share DECIMAL(6,2) DEFAULT 0.00;
    DECLARE v_cursor_open TINYINT DEFAULT 0;
    DECLARE v_err_msg VARCHAR(255);
    DECLARE candidate_cur CURSOR FOR
        SELECT e.ElectionID, cat.CategoryID, c.CandidateAppID,
               CONCAT(c.FirstName, ' ', c.LastName)
        FROM CATEGORY cat
        JOIN ELECTION e ON e.ElectionID = cat.ElectionID
        JOIN CANDIDATE c ON c.CategoryID = cat.CategoryID
        WHERE cat.Status = 'Closed'
          AND c.ApplicationStatus = 'Approved'
        ORDER BY e.ElectionID, cat.CategoryID, c.CandidateAppID;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        IF v_cursor_open = 1 THEN CLOSE candidate_cur; END IF;
        ROLLBACK;
        SELECT CONCAT('Result report failed: ',
               COALESCE(v_err_msg, 'Unknown error')) AS Error_Message;
    END;
    START TRANSACTION;
    DELETE FROM Category_Result_Report;
    OPEN candidate_cur;
    SET v_cursor_open = 1;
    read_loop: LOOP
        FETCH candidate_cur
        INTO v_election_id, v_category_id, v_candidate_id, v_candidate_name;
        IF v_done = 1 THEN LEAVE read_loop; END IF;
        SELECT COUNT(*) INTO v_candidate_votes
        FROM VOTE
        WHERE CandidateAppID = v_candidate_id
          AND CategoryID = v_category_id
          AND Status IN ('Verified', 'Audited');
        SELECT COUNT(*) INTO v_total_votes
        FROM VOTE
        WHERE CategoryID = v_category_id
          AND Status IN ('Verified', 'Audited');
        SET v_share = CASE WHEN v_total_votes = 0 THEN 0.00
            ELSE ROUND((v_candidate_votes * 100.0) / v_total_votes, 2) END;
        INSERT INTO Category_Result_Report
            (ElectionID, CategoryID, CandidateAppID, Candidate_Name,
             Candidate_Votes, Category_Total_Votes, Vote_Share_Percent,
             Generated_At)
        VALUES
            (v_election_id, v_category_id, v_candidate_id, v_candidate_name,
             v_candidate_votes, v_total_votes, v_share, NOW());
    END LOOP;
    CLOSE candidate_cur;
    SET v_cursor_open = 0;
    COMMIT;
    SELECT * FROM Category_Result_Report
    ORDER BY ElectionID, CategoryID, Candidate_Votes DESC;
END //
DELIMITER ;
CALL Generate_Category_Result_Report();
DROP PROCEDURE IF EXISTS Close_Expired_Voting_Categories;
DELIMITER //
CREATE PROCEDURE Close_Expired_Voting_Categories(IN p_cutoff_date DATETIME)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_category_id INT;
    DECLARE v_election_id INT;
    DECLARE v_old_status VARCHAR(20);
    DECLARE v_processed INT DEFAULT 0;
    DECLARE v_cursor_open TINYINT DEFAULT 0;
    DECLARE v_err_msg VARCHAR(255);
    DECLARE expired_cur CURSOR FOR
        SELECT CategoryID, ElectionID, Status
        FROM CATEGORY
        WHERE VotingEndDate < p_cutoff_date
          AND Status <> 'Closed'
        ORDER BY VotingEndDate, CategoryID;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        IF v_cursor_open = 1 THEN CLOSE expired_cur; END IF;
        ROLLBACK;
        SELECT CONCAT('Category closure failed: ',
               COALESCE(v_err_msg, 'Unknown error')) AS Error_Message;
    END;
    START TRANSACTION;
    OPEN expired_cur;
    SET v_cursor_open = 1;
    close_loop: LOOP
        FETCH expired_cur INTO v_category_id, v_election_id, v_old_status;
        IF v_done = 1 THEN LEAVE close_loop; END IF;
        UPDATE CATEGORY SET Status = 'Closed'
        WHERE CategoryID = v_category_id AND Status <> 'Closed';
        INSERT INTO Category_Closure_Log
            (CategoryID, ElectionID, Previous_Status, New_Status,
             Cutoff_Date, Processed_At)
        VALUES
            (v_category_id, v_election_id, v_old_status, 'Closed',
             p_cutoff_date, NOW());
        SET v_processed = v_processed + 1;
    END LOOP;
    CLOSE expired_cur;
    SET v_cursor_open = 0;
    COMMIT;
    SELECT v_processed AS Categories_Closed;
    SELECT * FROM Category_Closure_Log
    WHERE Cutoff_Date = p_cutoff_date
    ORDER BY Closure_Log_ID DESC;
END //
DELIMITER ;
CALL Close_Expired_Voting_Categories('2026-11-21 00:00:00');
DROP PROCEDURE IF EXISTS Cast_Vote;
DELIMITER //
CREATE PROCEDURE Cast_Vote(
    IN p_voter_id INT,
    IN p_candidate_app_id INT,
    IN p_category_id INT,
    OUT p_receipt_id INT,
    OUT p_result_message VARCHAR(255)
)
BEGIN
    DECLARE v_kyc_status VARCHAR(20);
    DECLARE v_account_status VARCHAR(20);
    DECLARE v_category_status VARCHAR(20);
    DECLARE v_vote_start DATETIME;
    DECLARE v_vote_end DATETIME;
    DECLARE v_election_status VARCHAR(20);
    DECLARE v_candidate_status VARCHAR(20);
    DECLARE v_existing_vote INT DEFAULT 0;
    DECLARE v_code VARCHAR(64);
    DECLARE v_err_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_receipt_id = NULL;
        SET p_result_message = CONCAT('Vote not recorded: ',
            COALESCE(v_err_msg, 'Database error'));
    END;
    SET p_receipt_id = NULL;
    SET p_result_message = 'Vote not recorded';
    START TRANSACTION;
    SELECT KYCStatus, AccountStatus INTO v_kyc_status, v_account_status
    FROM VOTER WHERE VoterID = p_voter_id FOR UPDATE;
    IF v_kyc_status <> 'Verified' OR v_account_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Voter is not verified or account is not active';
    END IF;
    SELECT cat.Status, cat.VotingStartDate, cat.VotingEndDate, e.Status
    INTO v_category_status, v_vote_start, v_vote_end, v_election_status
    FROM CATEGORY cat JOIN ELECTION e ON e.ElectionID = cat.ElectionID
    WHERE cat.CategoryID = p_category_id FOR UPDATE;
    IF v_category_status <> 'Active' OR v_election_status <> 'Active'
       OR NOW() < v_vote_start OR NOW() > v_vote_end THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Voting window is not currently active';
    END IF;
    SELECT ApplicationStatus INTO v_candidate_status
    FROM CANDIDATE
    WHERE CandidateAppID = p_candidate_app_id
      AND CategoryID = p_category_id;
    IF v_candidate_status <> 'Approved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Candidate is not approved for this category';
    END IF;
    SELECT COUNT(*) INTO v_existing_vote FROM VOTE
    WHERE VoterID = p_voter_id AND CategoryID = p_category_id;
    IF v_existing_vote > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'This voter has already voted in this category';
    END IF;
    SET v_code = SHA2(CONCAT(UUID(), '-', p_voter_id, '-',
                    p_category_id, '-', NOW(6)), 256);
    INSERT INTO VOTE
        (VoterID, CandidateAppID, CategoryID, VerificationCode, Status)
    VALUES
        (p_voter_id, p_candidate_app_id, p_category_id, v_code, 'Verified');
    SET p_receipt_id = LAST_INSERT_ID();
    SET p_result_message = 'Vote recorded successfully. Receipt generated.';
    COMMIT;
END //
DELIMITER ;
CALL Cast_Vote(1, 1, 1, @receipt, @message);
SELECT @receipt AS Receipt_ID, @message AS Result_Message;
DROP PROCEDURE IF EXISTS Review_Candidate_Application;
DELIMITER //
CREATE PROCEDURE Review_Candidate_Application(
    IN p_candidate_app_id INT,
    IN p_admin_id INT,
    IN p_decision VARCHAR(20),
    IN p_rejection_reason VARCHAR(255),
    OUT p_result_message VARCHAR(255)
)
BEGIN
    DECLARE v_current_status VARCHAR(20);
    DECLARE v_election_org_id INT;
    DECLARE v_admin_org_id INT;
    DECLARE v_err_msg VARCHAR(255);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_result_message = CONCAT('Review failed: ',
            COALESCE(v_err_msg, 'Database error'));
    END;
    SET p_result_message = 'Review not completed';
    IF p_decision NOT IN ('Approved', 'Rejected') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Decision must be Approved or Rejected';
    END IF;
    IF p_decision = 'Rejected'
       AND (p_rejection_reason IS NULL OR TRIM(p_rejection_reason) = '') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A rejection reason is required';
    END IF;
    START TRANSACTION;
    SELECT c.ApplicationStatus, creator.OrgID
    INTO v_current_status, v_election_org_id
    FROM CANDIDATE c
    JOIN CATEGORY cat ON cat.CategoryID = c.CategoryID
    JOIN ELECTION e ON e.ElectionID = cat.ElectionID
    JOIN ADMIN creator ON creator.AdminID = e.CreatedByAdminID
    WHERE c.CandidateAppID = p_candidate_app_id
    FOR UPDATE;
    SELECT OrgID INTO v_admin_org_id
    FROM ADMIN WHERE AdminID = p_admin_id;
    IF v_admin_org_id <> v_election_org_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Reviewing admin does not belong to election organisation';
    END IF;
    IF v_current_status <> 'Pending' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only Pending applications can be reviewed';
    END IF;
    UPDATE CANDIDATE
    SET ApplicationStatus = p_decision,
        RejectionReason = CASE WHEN p_decision = 'Rejected'
            THEN TRIM(p_rejection_reason) ELSE NULL END,
        ReviewedByAdminID = p_admin_id
    WHERE CandidateAppID = p_candidate_app_id
      AND ApplicationStatus = 'Pending';
    IF ROW_COUNT() <> 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Candidate application was not updated';
    END IF;
    SET p_result_message = CONCAT('Candidate application ',
                                  p_decision, ' successfully');
    COMMIT;
END //
DELIMITER ;
CALL Review_Candidate_Application(5, 2, 'Approved', NULL, @review_msg);
SELECT @review_msg AS Review_Result;
-- Rejection example: reason is mandatory
CALL Review_Candidate_Application(6, 3, 'Rejected',
     'Incomplete nomination form', @review_msg);
SELECT @review_msg AS Review_Result;
DROP FUNCTION IF EXISTS Get_Category_Turnout;
DELIMITER //
CREATE FUNCTION Get_Category_Turnout(p_category_id INT)
RETURNS DECIMAL(6,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_org_id INT;
    DECLARE v_eligible_voters INT DEFAULT 0;
    DECLARE v_voted_voters INT DEFAULT 0;
    SELECT creator.OrgID INTO v_org_id
    FROM CATEGORY cat
    JOIN ELECTION e ON e.ElectionID = cat.ElectionID
    JOIN ADMIN creator ON creator.AdminID = e.CreatedByAdminID
    WHERE cat.CategoryID = p_category_id;
    SELECT COUNT(*) INTO v_eligible_voters
    FROM VOTER
    WHERE OrgID = v_org_id
      AND KYCStatus = 'Verified'
      AND AccountStatus = 'Active';
    SELECT COUNT(DISTINCT vt.VoterID) INTO v_voted_voters
    FROM VOTE vt
    JOIN VOTER vr ON vr.VoterID = vt.VoterID
    WHERE vt.CategoryID = p_category_id
      AND vt.Status IN ('Verified', 'Audited')
      AND vr.OrgID = v_org_id
      AND vr.KYCStatus = 'Verified'
      AND vr.AccountStatus = 'Active';
    RETURN CASE WHEN v_eligible_voters = 0 THEN 0.00
        ELSE ROUND((v_voted_voters * 100.0) / v_eligible_voters, 2)
    END;
END //
DELIMITER ;
SELECT Get_Category_Turnout(1) AS Turnout_Percent;
DROP FUNCTION IF EXISTS Get_Candidate_Vote_Share;
DELIMITER //
CREATE FUNCTION Get_Candidate_Vote_Share(p_candidate_app_id INT)
RETURNS DECIMAL(6,2)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_category_id INT;
    DECLARE v_candidate_votes INT DEFAULT 0;
    DECLARE v_total_votes INT DEFAULT 0;
    SELECT CategoryID INTO v_category_id
    FROM CANDIDATE
    WHERE CandidateAppID = p_candidate_app_id;
    SELECT COUNT(*) INTO v_candidate_votes
    FROM VOTE
    WHERE CandidateAppID = p_candidate_app_id
      AND CategoryID = v_category_id
      AND Status IN ('Verified', 'Audited');
    SELECT COUNT(*) INTO v_total_votes
    FROM VOTE
    WHERE CategoryID = v_category_id
      AND Status IN ('Verified', 'Audited');
    RETURN CASE WHEN v_total_votes = 0 THEN 0.00
        ELSE ROUND((v_candidate_votes * 100.0) / v_total_votes, 2)
    END;
END //
DELIMITER ;
SELECT CandidateAppID, FirstName, LastName,
       Get_Candidate_Vote_Share(CandidateAppID) AS Vote_Share_Percent
FROM CANDIDATE
WHERE CategoryID = 1 AND ApplicationStatus = 'Approved';
DROP TRIGGER IF EXISTS trg_Before_Vote_Validate;
DELIMITER //
CREATE TRIGGER trg_Before_Vote_Validate
BEFORE INSERT ON VOTE
FOR EACH ROW
BEGIN
    DECLARE v_kyc_status VARCHAR(20);
    DECLARE v_account_status VARCHAR(20);
    DECLARE v_category_status VARCHAR(20);
    DECLARE v_vote_start DATETIME;
    DECLARE v_vote_end DATETIME;
    DECLARE v_election_status VARCHAR(20);
    DECLARE v_candidate_status VARCHAR(20);
    SELECT KYCStatus, AccountStatus
    INTO v_kyc_status, v_account_status
    FROM VOTER WHERE VoterID = NEW.VoterID;
    IF v_kyc_status <> 'Verified' OR v_account_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vote rejected: voter is not eligible';
    END IF;
    SELECT cat.Status, cat.VotingStartDate, cat.VotingEndDate, e.Status
    INTO v_category_status, v_vote_start, v_vote_end, v_election_status
    FROM CATEGORY cat
    JOIN ELECTION e ON e.ElectionID = cat.ElectionID
    WHERE cat.CategoryID = NEW.CategoryID;
    IF v_category_status <> 'Active' OR v_election_status <> 'Active'
       OR NOW() < v_vote_start OR NOW() > v_vote_end THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vote rejected: voting window is closed or inactive';
    END IF;
    SELECT ApplicationStatus INTO v_candidate_status
    FROM CANDIDATE
    WHERE CandidateAppID = NEW.CandidateAppID
      AND CategoryID = NEW.CategoryID;
    IF v_candidate_status <> 'Approved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Vote rejected: candidate is not approved for this post';
    END IF;
END //
DELIMITER ;
INSERT INTO VOTE
    (VoterID, CandidateAppID, CategoryID, VerificationCode, Status)
VALUES
    (1, 1, 1, SHA2(UUID(), 256), 'Verified');
DROP TRIGGER IF EXISTS trg_After_Category_Status_Audit;
DELIMITER //
CREATE TRIGGER trg_After_Category_Status_Audit
AFTER UPDATE ON CATEGORY
FOR EACH ROW
BEGIN
    IF NOT (OLD.Status <=> NEW.Status) THEN
        INSERT INTO Category_Audit_Log
            (CategoryID, ElectionID, Old_Status, New_Status,
             Changed_At, Change_Source)
        VALUES
            (NEW.CategoryID, NEW.ElectionID, OLD.Status, NEW.Status,
             NOW(), 'CATEGORY status update');
    END IF;
END //
DELIMITER ;
UPDATE CATEGORY
SET Status = 'Closed'
WHERE CategoryID = 1;
SELECT * FROM Category_Audit_Log
WHERE CategoryID = 1
ORDER BY Audit_ID DESC;