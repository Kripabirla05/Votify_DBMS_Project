-- VOTIFY DBMS PROJECT - PHASE 3 SQL
-- Source: Phase 3 section of Votify_DBMS_All_Phases_Combined.pdf
-- MySQL 8.0
-- Run CREATE TABLE statements first, then INSERT statements, then JOIN/view checks.
-- IMPORTANT: Section 9.2 contains deliberate constraint-violation tests.
-- Run those tests one at a time; errors there are expected demonstrations.

CREATE DATABASE IF NOT EXISTS Votify;
USE Votify;

-- 7. SQL CREATE TABLE Statements
-- Votify Phase 3: normalized schema (MySQL 8)
CREATE TABLE ORGANISATION (
   OrgID INT AUTO_INCREMENT PRIMARY KEY,
   OrgName VARCHAR(150) NOT NULL,
   OrgType VARCHAR(50) NOT NULL,
   RegisteredDate DATE NOT NULL,
   ContactEmail VARCHAR(100) NOT NULL UNIQUE,
   CONSTRAINT CHK_OrgType CHECK (OrgType IN ('Club','Union','Committee','Institution','Housing Society','Corporate'))
);

CREATE TABLE ADMIN (
   AdminID INT AUTO_INCREMENT PRIMARY KEY,
   OrgID INT NOT NULL,
   FirstName VARCHAR(50) NOT NULL,
   LastName VARCHAR(50) NOT NULL,
   Email VARCHAR(100) NOT NULL UNIQUE,
   Phone VARCHAR(15) NOT NULL,
   SecurityToken VARCHAR(255) NOT NULL,
   JoinedDate DATE NOT NULL,
   FOREIGN KEY (OrgID) REFERENCES ORGANISATION(OrgID) ON DELETE RESTRICT
);

CREATE TABLE ELECTION (
   ElectionID INT AUTO_INCREMENT PRIMARY KEY,
   CreatedByAdminID INT NOT NULL,
   ElectionName VARCHAR(150) NOT NULL,
   StartDate DATETIME NOT NULL,
   EndDate DATETIME NOT NULL,
   Status VARCHAR(20) NOT NULL DEFAULT 'Draft',
   CreatedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
   FOREIGN KEY (CreatedByAdminID) REFERENCES ADMIN(AdminID) ON DELETE RESTRICT,
   CONSTRAINT CHK_ElectionDates CHECK (EndDate > StartDate),
   CONSTRAINT CHK_ElectionStatus CHECK (Status IN ('Draft','Scheduled','Active','Completed','Archived'))
);

CREATE TABLE CATEGORY (
   CategoryID INT AUTO_INCREMENT PRIMARY KEY,
   ElectionID INT NOT NULL,
   PostName VARCHAR(100) NOT NULL,
   VotingStartDate DATETIME NOT NULL,
   VotingEndDate DATETIME NOT NULL,
   Status VARCHAR(20) NOT NULL DEFAULT 'Upcoming',
   FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE,
   UNIQUE (ElectionID, PostName),
   CONSTRAINT CHK_CategoryDates CHECK (VotingEndDate > VotingStartDate),
   CONSTRAINT CHK_CategoryStatus CHECK (Status IN ('Upcoming','Active','Closed'))
);

CREATE TABLE VOTER (
  VoterID INT AUTO_INCREMENT PRIMARY KEY,
  OrgID INT NOT NULL,
  VerifiedByAdminID INT NULL,
  FirstName VARCHAR(50) NOT NULL,

     LastName VARCHAR(50) NOT NULL,
     Email VARCHAR(100) NOT NULL UNIQUE,
     Phone VARCHAR(15) NOT NULL,
     DateOfBirth DATE NOT NULL,
     Department VARCHAR(100) NOT NULL,
     KYCStatus VARCHAR(20) NOT NULL DEFAULT 'Pending',
     AccountStatus VARCHAR(20) NOT NULL DEFAULT 'Active',
     RegisteredDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
     FOREIGN KEY (OrgID) REFERENCES ORGANISATION(OrgID) ON DELETE RESTRICT,
     FOREIGN KEY (VerifiedByAdminID) REFERENCES ADMIN(AdminID) ON DELETE SET NULL,
     CONSTRAINT CHK_KYCStatus CHECK (KYCStatus IN ('Pending','Verified','Rejected')),
     CONSTRAINT CHK_AccountStatus CHECK (AccountStatus IN ('Active','Blocked','Suspended'))
);

CREATE TABLE CANDIDATE (
   CandidateAppID INT AUTO_INCREMENT PRIMARY KEY,
   CategoryID INT NOT NULL,
   ReviewedByAdminID INT NULL,
   FirstName VARCHAR(50) NOT NULL,
   LastName VARCHAR(50) NOT NULL,
   Email VARCHAR(100) NOT NULL,
   Manifesto TEXT NULL,
   Symbol VARCHAR(100) NULL,
   ApplicationStatus VARCHAR(20) NOT NULL DEFAULT 'Pending',
   RejectionReason VARCHAR(255) NULL,
   AppliedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
   FOREIGN KEY (CategoryID) REFERENCES CATEGORY(CategoryID) ON DELETE CASCADE,
   FOREIGN KEY (ReviewedByAdminID) REFERENCES ADMIN(AdminID) ON DELETE SET NULL,
   UNIQUE (Email, CategoryID),
   UNIQUE (CandidateAppID, CategoryID),
   CONSTRAINT CHK_AppStatus CHECK (ApplicationStatus IN ('Pending','Approved','Rejected')),
   CONSTRAINT CHK_RejectReason CHECK (ApplicationStatus <> 'Rejected' OR RejectionReason IS NOT NULL)
);

CREATE TABLE CANDIDATE_PHONE (
   CandidateAppID INT NOT NULL,
   PhoneNumber VARCHAR(15) NOT NULL,
   PhoneType VARCHAR(20) NOT NULL DEFAULT 'Primary',
   PRIMARY KEY (CandidateAppID, PhoneNumber),
   FOREIGN KEY (CandidateAppID) REFERENCES CANDIDATE(CandidateAppID) ON DELETE CASCADE,
   CONSTRAINT CHK_PhoneType CHECK (PhoneType IN ('Primary','Alternate'))
);

CREATE TABLE VOTE (
  ReceiptID INT AUTO_INCREMENT PRIMARY KEY,
  VoterID INT NOT NULL,
  CandidateAppID INT NOT NULL,
  CategoryID INT NOT NULL,
  VerificationCode VARCHAR(64) NOT NULL UNIQUE,
  TimestampCast DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  Status VARCHAR(20) NOT NULL DEFAULT 'Verified',
  FOREIGN KEY (VoterID) REFERENCES VOTER(VoterID) ON DELETE RESTRICT,
  FOREIGN KEY (CategoryID) REFERENCES CATEGORY(CategoryID) ON DELETE RESTRICT,
  FOREIGN KEY (CandidateAppID, CategoryID) REFERENCES CANDIDATE(CandidateAppID, CategoryID) ON DELETE RESTRICT,
  UNIQUE (VoterID, CategoryID),

     CONSTRAINT CHK_VoteStatus CHECK (Status IN ('Verified','Flagged','Audited'))
);

CREATE TABLE ANNOUNCEMENT (
   AnnouncementID INT AUTO_INCREMENT PRIMARY KEY,
   ElectionID INT NOT NULL,
   AdminID INT NOT NULL,
   Title VARCHAR(200) NOT NULL,
   Message TEXT NOT NULL,
   Priority VARCHAR(10) NOT NULL DEFAULT 'Medium',
   PostedDate DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
   FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE,
   FOREIGN KEY (AdminID) REFERENCES ADMIN(AdminID) ON DELETE RESTRICT,
   CONSTRAINT CHK_AnnPriority CHECK (Priority IN ('High','Medium','Low'))
);

CREATE TABLE ACTIVITY_LOG (
   ElectionID INT NOT NULL,
   LogSequence INT NOT NULL,
   ActionType VARCHAR(100) NOT NULL,
   ActorName VARCHAR(100) NOT NULL,
   ActorRole VARCHAR(50) NOT NULL,
   Details TEXT NOT NULL,
   ActionTimestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
   OutcomeStatus VARCHAR(20) NOT NULL DEFAULT 'Success',
   PRIMARY KEY (ElectionID, LogSequence),
   FOREIGN KEY (ElectionID) REFERENCES ELECTION(ElectionID) ON DELETE CASCADE,
   CONSTRAINT CHK_OutcomeStatus CHECK (OutcomeStatus IN ('Success','Failed','Denied'))
);

-- 8. SQL INSERT Statements
INSERT INTO ORGANISATION (OrgID, OrgName, OrgType, RegisteredDate, ContactEmail) VALUES
 (1,'Chitkara Tech Club','Club','2026-01-10','techclub@example.com'),
 (2,'Green Valley Housing Society','Housing Society','2026-02-15','gvsociety@example.com');

INSERT INTO ADMIN (AdminID, OrgID, FirstName, LastName, Email, Phone, SecurityToken, JoinedDate)
VALUES
 (1,1,'Rohit','Mehra','rohit.mehra@example.com','9811000001','tok_a1b2c3','2026-01-12'),
 (2,1,'Anita','Sharma','anita.sharma@example.com','9811000002','tok_d4e5f6','2026-01-14'),
 (3,2,'Sandeep','Gill','sandeep.gill@example.com','9811000003','tok_g7h8i9','2026-02-16');

INSERT INTO ELECTION (ElectionID, CreatedByAdminID, ElectionName, StartDate, EndDate, Status,
CreatedDate) VALUES
 (1,1,'Tech Club Council Election 2026','2026-11-10 09:00:00','2026-11-20 17:00:00','Active','2026-11-01 10:00:00'),
 (2,3,'Society Committee Election 2026','2026-12-01 09:00:00','2026-12-05 17:00:00','Scheduled','2026-11-05 11:00:00');

INSERT INTO CATEGORY (CategoryID, ElectionID, PostName, VotingStartDate, VotingEndDate, Status) VALUES
 (1,1,'President','2026-11-10 09:00:00','2026-11-20 17:00:00','Active'),
 (2,1,'Secretary','2026-11-10 09:00:00','2026-11-20 17:00:00','Active'),
 (3,2,'Treasurer','2026-12-01 09:00:00','2026-12-05 17:00:00','Upcoming');

INSERT INTO VOTER (VoterID, OrgID, VerifiedByAdminID, FirstName, LastName, Email, Phone, DateOfBirth,
Department, KYCStatus, AccountStatus, RegisteredDate) VALUES
 (1,1,2,'Aman','Verma','aman.verma@example.com','9822000001','2005-03-14','Computer Science','Verified','Active','2026-10-20 10:00:00'),
 (2,1,2,'Priya','Singh','priya.singh@example.com','9822000002','2005-07-21','Electronics','Verified','Active','2026-10-21 11:00:00'),
 (3,1,1,'Karan','Malhotra','karan.malhotra@example.com','9822000003','2004-11-02','Mechanical','Verified','Active','2026-10-22 12:00:00'),
 (4,1,NULL,'Neha','Kapoor','neha.kapoor@example.com','9822000004','2005-01-30','Computer Science','Pending','Active','2026-11-05 09:30:00'),
 (5,2,3,'Harpreet','Kaur','harpreet.kaur@example.com','9822000005','1990-06-18','Block A','Verified','Active','2026-
11-06 14:00:00');

INSERT INTO CANDIDATE (CandidateAppID, CategoryID, ReviewedByAdminID, FirstName, LastName, Email,
Manifesto, Symbol, ApplicationStatus, RejectionReason, AppliedDate) VALUES
 (1,1,2,'Rahul','Arora','rahul.arora@example.com','More hackathons and workshops','Star','Approved',NULL,'2026-11-02 10:00:00'),
 (2,1,2,'Simran','Bedi','simran.bedi@example.com','Better lab facilities','Lamp','Approved',NULL,'2026-11-02 11:00:00'),
 (3,1,1,'Vikas','Rana','vikas.rana@example.com',NULL,'Book','Rejected','Incomplete nomination form','2026-11-03 09:00:00'),
 (4,2,2,'Isha','Gupta','isha.gupta@example.com','Regular newsletters','Tree','Approved',NULL,'2026-11-03 10:30:00'),
 (5,2,NULL,'Tarun','Joshi','tarun.joshi@example.com','Open meetings for all',NULL,'Pending',NULL,'2026-11-04 15:00:00'),
 (6,3,3,'Manjeet','Kaur','manjeet.kaur@example.com','Transparent accounts','Sun','Approved',NULL,'2026-11-06 16:00:00');

INSERT INTO CANDIDATE_PHONE (CandidateAppID, PhoneNumber, PhoneType) VALUES
 (1,'9833000001','Primary'),(1,'9833000011','Alternate'),
 (2,'9833000002','Primary'),
 (3,'9833000003','Primary'),
 (4,'9833000004','Primary'),(4,'9833000014','Alternate'),

(5,'9833000005','Primary'),
(6,'9833000006','Primary');

INSERT INTO VOTE (ReceiptID, VoterID, CandidateAppID, CategoryID, VerificationCode, TimestampCast, Status)
VALUES
 (1,1,1,1,'VC-8F3A21','2026-11-11 10:15:00','Verified'),
 (2,1,4,2,'VC-1B77D0','2026-11-11 10:16:00','Verified'),
 (3,2,2,1,'VC-52C9E4','2026-11-11 12:40:00','Verified'),
 (4,2,4,2,'VC-A04D19','2026-11-11 12:41:00','Verified'),
 (5,3,1,1,'VC-7E6B33','2026-11-12 09:05:00','Verified');

INSERT INTO ANNOUNCEMENT (AnnouncementID, ElectionID, AdminID, Title, Message, Priority, PostedDate)
VALUES
 (1,1,1,'Voting is open','Voting for President and Secretary is open till 20 November, 5 PM.','High','2026-11-10 09:05:00'),
 (2,2,3,'Nominations open','Submit nominations for Treasurer before 25 November.','Medium','2026-11-06 12:00:00');

INSERT INTO ACTIVITY_LOG (ElectionID, LogSequence, ActionType, ActorName, ActorRole, Details,
ActionTimestamp, OutcomeStatus) VALUES
 (1,1,'Election created','Rohit Mehra','Admin','Election 1 created','2026-11-01 10:00:00','Success'),
 (1,2,'Candidate approved','Anita Sharma','Admin','Candidate 1 approved for President','2026-11-02 12:00:00','Success'),
 (1,3,'Candidate rejected','Rohit Mehra','Admin','Candidate 3 rejected: incomplete form','2026-11-03 12:00:00','Success'),
 (1,4,'Vote cast','Aman Verma','Voter','Receipt 1 issued','2026-11-11 10:15:00','Success'),
 (2,1,'Election created','Sandeep Gill','Admin','Election 2 created','2026-11-05 11:00:00','Success');

-- 9. SQL Queries

-- 9.1 JOIN queries
-- Q1: votes per candidate (VoteCount is derived, not stored)
SELECT c.CandidateAppID, CONCAT(c.FirstName,' ',c.LastName) AS Candidate, cat.PostName,
COUNT(v.ReceiptID) AS VoteCount
FROM CANDIDATE c
JOIN CATEGORY cat ON cat.CategoryID = c.CategoryID
LEFT JOIN VOTE v ON v.CandidateAppID = c.CandidateAppID
WHERE c.ApplicationStatus = 'Approved'
GROUP BY c.CandidateAppID, c.FirstName, c.LastName, cat.PostName
ORDER BY cat.PostName, VoteCount DESC;

-- Q2: total votes per category
SELECT e.ElectionName, cat.PostName, COUNT(v.ReceiptID) AS TotalVotes
FROM CATEGORY cat
JOIN ELECTION e ON e.ElectionID = cat.ElectionID
LEFT JOIN VOTE v ON v.CategoryID = cat.CategoryID
GROUP BY e.ElectionName, cat.PostName;

-- Q3: candidates with phone numbers
SELECT CONCAT(c.FirstName,' ',c.LastName) AS Candidate, p.PhoneNumber, p.PhoneType
FROM CANDIDATE c JOIN CANDIDATE_PHONE p ON p.CandidateAppID = c.CandidateAppID
ORDER BY c.CandidateAppID;

-- Q4: voters with the admin who verified them (LEFT JOIN keeps unverified)
SELECT CONCAT(v.FirstName,' ',v.LastName) AS Voter, v.KYCStatus,
    CONCAT(a.FirstName,' ',a.LastName) AS VerifiedBy
FROM VOTER v LEFT JOIN ADMIN a ON a.AdminID = v.VerifiedByAdminID;

-- Q5: announcements with election and posting admin
SELECT e.ElectionName, a.Title, a.Priority, CONCAT(ad.FirstName,' ',ad.LastName) AS PostedBy
FROM ANNOUNCEMENT a
JOIN ELECTION e ON e.ElectionID = a.ElectionID
JOIN ADMIN ad ON ad.AdminID = a.AdminID;

-- Q6: who voted for whom (receipt view)
SELECT vt.ReceiptID, CONCAT(vr.FirstName,' ',vr.LastName) AS Voter,
    cat.PostName, CONCAT(c.FirstName,' ',c.LastName) AS VotedFor, vt.TimestampCast
FROM VOTE vt
JOIN VOTER vr ON vr.VoterID = vt.VoterID
JOIN CANDIDATE c ON c.CandidateAppID = vt.CandidateAppID
JOIN CATEGORY cat ON cat.CategoryID = vt.CategoryID
ORDER BY vt.ReceiptID;

-- Q7: activity log of an election
SELECT e.ElectionName, l.LogSequence, l.ActionType, l.ActorName, l.OutcomeStatus
FROM ACTIVITY_LOG l JOIN ELECTION e ON e.ElectionID = l.ElectionID
WHERE e.ElectionID = 1 ORDER BY l.LogSequence;



-- 9.2 Constraint tests (NEGATIVE TESTS: run individually; each is expected to fail or be rolled back)
-- T1 duplicate PK
INSERT INTO ORGANISATION VALUES (1,'Dup','Club','2026-01-01','dup@example.com');

-- T2 duplicate UNIQUE email
INSERT INTO VOTER (OrgID,FirstName,LastName,Email,Phone,DateOfBirth,Department) VALUES
(1,'X','Y','aman.verma@example.com','9800000000','2005-01-01','CS');
-- T3 invalid FK
INSERT INTO ADMIN (OrgID,FirstName,LastName,Email,Phone,SecurityToken,JoinedDate) VALUES
(99,'A','B','ab@example.com','9800000001','t','2026-01-01');
-- T4 NOT NULL
INSERT INTO ORGANISATION (OrgName,OrgType,RegisteredDate,ContactEmail) VALUES (NULL,'Club','2026-01-01','n@example.com');
-- T5 CHECK election dates
INSERT INTO ELECTION (CreatedByAdminID,ElectionName,StartDate,EndDate) VALUES (1,'Bad','2026-12-10 09:00:00','2026-12-01 09:00:00');
-- T6 CHECK KYC status
INSERT INTO VOTER (OrgID,FirstName,LastName,Email,Phone,DateOfBirth,Department,KYCStatus) VALUES
(1,'X','Y','kyc@example.com','9800000002','2005-01-01','CS','Maybe');
-- T7 rejected without reason
INSERT INTO CANDIDATE (CategoryID,FirstName,LastName,Email,ApplicationStatus) VALUES
(1,'P','Q','pq@example.com','Rejected');
-- T8 duplicate vote (voter 1 already voted in category 1)
INSERT INTO VOTE (VoterID,CandidateAppID,CategoryID,VerificationCode) VALUES (1,2,1,'VC-NEW1');
-- T9 candidate from another category (BR9, composite FK)
INSERT INTO VOTE (VoterID,CandidateAppID,CategoryID,VerificationCode) VALUES (4,6,1,'VC-NEW2');
-- T10 RESTRICT: delete voter who has voted
DELETE FROM VOTER WHERE VoterID = 1;
-- T11 SET NULL (rolled back)
START TRANSACTION;
DELETE FROM ADMIN WHERE AdminID = 2;
SELECT VoterID, VerifiedByAdminID FROM VOTER WHERE VoterID IN (1,2);
ROLLBACK;



-- 9.3 Lossless join and FD check
DROP VIEW IF EXISTS combined_relation;
CREATE VIEW combined_relation AS
SELECT vt.ReceiptID, vt.VerificationCode, vt.TimestampCast, vt.Status AS VoteStatus,
    vr.VoterID, vr.Email AS VoterEmail, c.CandidateAppID, c.Email AS CandEmail,
    cat.CategoryID, cat.PostName, e.ElectionID, e.ElectionName,
    a.AdminID, a.Email AS AdminEmail, o.OrgID, o.OrgName
FROM VOTE vt
JOIN VOTER vr ON vr.VoterID = vt.VoterID
JOIN CANDIDATE c ON c.CandidateAppID = vt.CandidateAppID AND c.CategoryID = vt.CategoryID
JOIN CATEGORY cat ON cat.CategoryID = vt.CategoryID
JOIN ELECTION e ON e.ElectionID = cat.ElectionID
JOIN ADMIN a ON a.AdminID = e.CreatedByAdminID
JOIN ORGANISATION o ON o.OrgID = a.OrgID;

-- lossless: row count must equal VOTE
SELECT (SELECT COUNT(*) FROM combined_relation) AS joined_rows, (SELECT COUNT(*) FROM VOTE) AS
vote_rows;

-- FD checks: every count must be 1 or fewer (no rows returned)
SELECT CandidateAppID FROM combined_relation GROUP BY CandidateAppID HAVING COUNT(DISTINCT
CategoryID) > 1;
SELECT CategoryID FROM combined_relation GROUP BY CategoryID HAVING COUNT(DISTINCT ElectionID) >
1;
SELECT ElectionID FROM combined_relation GROUP BY ElectionID HAVING COUNT(DISTINCT AdminID) > 1;

SELECT AdminID FROM combined_relation GROUP BY AdminID HAVING COUNT(DISTINCT OrgID) > 1;
SELECT VoterID, CategoryID FROM combined_relation GROUP BY VoterID, CategoryID HAVING COUNT(*) > 1;

