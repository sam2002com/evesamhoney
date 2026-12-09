-- Baseline schema inherited from the template system (core tables only; tourism tables removed). Generated 2026-12-09.
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `app_version` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `version` varchar(20) NOT NULL,
  `check_version` varchar(20) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `end_date` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `attachment` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `entityid` varchar(50) NOT NULL,
  `entity_type` varchar(50) NOT NULL,
  `path` varchar(500) NOT NULL,
  `tag` text NOT NULL,
  `uploaded_by` varchar(255) NOT NULL,
  `dated` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `branch` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `companyid` varchar(50) NOT NULL,
  `county` varchar(500) NOT NULL,
  `area` text NOT NULL,
  `latlng` varchar(100) NOT NULL,
  `name` text NOT NULL,
  `theme_color` text NOT NULL,
  `status` varchar(20) NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `iconindex` varchar(20) NOT NULL,
  `starttime` varchar(20) NOT NULL,
  `endtime` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `brand` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `brand` varchar(500) NOT NULL,
  `status` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `charges_settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `charge_name` varchar(255) NOT NULL,
  `entity` varchar(255) NOT NULL,
  `entity_type` varchar(255) NOT NULL,
  `entityid` varchar(50) NOT NULL,
  `charges_low` text NOT NULL,
  `charges_mid` text NOT NULL,
  `charges_high` text NOT NULL,
  `frequency` varchar(50) NOT NULL,
  `narration` text NOT NULL,
  `setup_type` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `names` varchar(255) NOT NULL,
  `deviceid` varchar(255) NOT NULL,
  `mobile` varchar(20) NOT NULL,
  `date_created` varchar(20) NOT NULL,
  `email` varchar(255) NOT NULL,
  `password` text NOT NULL,
  `client_type` varchar(50) NOT NULL,
  `pointqr` varchar(500) NOT NULL,
  `status` varchar(20) NOT NULL,
  `companyid` varchar(50) NOT NULL,
  `branchid` varchar(50) NOT NULL,
  `rights` text NOT NULL,
  `sectionid` varchar(50) NOT NULL,
  `extension` varchar(50) NOT NULL,
  `role` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_company` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `companyid` varchar(50) NOT NULL,
  `branchid` varchar(50) NOT NULL,
  `client_type` varchar(100) NOT NULL,
  `status` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_currency` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `currency` varchar(50) NOT NULL,
  `details` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_director_license_invoice` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `invoice_no` varchar(50) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `amount_due` varchar(20) NOT NULL,
  `payment_ref` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  `amount_paid` varchar(20) NOT NULL,
  `payer_phone` varchar(255) NOT NULL,
  `date_paid` varchar(20) NOT NULL,
  `method` varchar(255) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_director_settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `director_license_part1` varchar(50) NOT NULL,
  `director_license_part2` varchar(50) NOT NULL,
  `employee_token_license` varchar(50) NOT NULL,
  `merchantcode` varchar(50) NOT NULL,
  `agency_status` varchar(20) NOT NULL,
  `agentid` varchar(50) NOT NULL,
  `superagentid` varchar(50) NOT NULL,
  `share_rate` varchar(20) NOT NULL,
  `max_agents` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_language` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL DEFAULT '',
  `language` varchar(8) NOT NULL DEFAULT 'en',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_client` (`clientid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_notification` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `type` varchar(30) NOT NULL DEFAULT 'general',
  `title` varchar(200) NOT NULL,
  `body` text NOT NULL,
  `reservationid` varchar(50) NOT NULL DEFAULT '',
  `invoiceid` varchar(50) NOT NULL DEFAULT '',
  `read_at` varchar(30) NOT NULL DEFAULT '',
  `emailed` varchar(1) NOT NULL DEFAULT '0',
  `created_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_notification_client` (`clientid`),
  KEY `idx_notification_unread` (`clientid`,`read_at`),
  KEY `idx_notification_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `client_position` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL DEFAULT '',
  `latitude` decimal(10,7) NOT NULL DEFAULT 0.0000000,
  `longitude` decimal(10,7) NOT NULL DEFAULT 0.0000000,
  `accuracy` decimal(10,2) NOT NULL DEFAULT 0.00,
  `reported_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_client` (`clientid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `company` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` text NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  `iconindex` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `complaint_chat` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) NOT NULL,
  `message` text NOT NULL,
  `quotedid` varchar(50) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `timed` varchar(20) NOT NULL,
  `indexed` varchar(20) NOT NULL,
  `status` varchar(20) NOT NULL,
  `remoteid` varchar(50) NOT NULL,
  `type` varchar(255) NOT NULL,
  `deviceid` varchar(50) NOT NULL,
  `sender` varchar(255) NOT NULL,
  `read_by_client` varchar(1) NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  KEY `idx_chat_unread` (`ticket_no`,`sender`(8),`read_by_client`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `complaints` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) NOT NULL,
  `deviceid` varchar(50) NOT NULL,
  `complaint_type` varchar(255) NOT NULL,
  `latlng` varchar(255) NOT NULL,
  `county` text NOT NULL,
  `location_string` text NOT NULL,
  `complaint` text NOT NULL,
  `complaint_details` text NOT NULL,
  `photo` text NOT NULL,
  `dated` varchar(20) NOT NULL,
  `timed` varchar(20) NOT NULL,
  `indexed` varchar(20) NOT NULL,
  `rating` varchar(20) NOT NULL,
  `status` varchar(20) NOT NULL,
  `channel` varchar(50) NOT NULL,
  `sectionid` varchar(50) NOT NULL,
  `reservationid` varchar(50) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `idx_complaints_ticket` (`ticket_no`),
  KEY `idx_complaints_status` (`status`),
  KEY `idx_complaints_device` (`deviceid`(40)),
  KEY `idx_complaints_booking` (`reservationid`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `complaints_action` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) NOT NULL,
  `support_channel` varchar(255) NOT NULL,
  `date_issued` varchar(20) NOT NULL,
  `time_issued` varchar(20) NOT NULL,
  `issued_by` varchar(50) NOT NULL,
  `issued_to` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  `previous_actionid` varchar(50) NOT NULL,
  `next_actionid` varchar(50) NOT NULL,
  `action_required` text NOT NULL,
  `action_taken` text NOT NULL,
  `resolution_date` varchar(20) NOT NULL,
  `resolution_time` varchar(20) NOT NULL,
  `indexed` varchar(50) NOT NULL,
  `complaint_before_status` varchar(20) NOT NULL,
  `complaint_after_status` varchar(20) NOT NULL,
  `action_type` varchar(255) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8;
/*!50001 CREATE VIEW `complaints_closed` AS SELECT
 1 AS `id`,
  1 AS `ticket_no`,
  1 AS `deviceid`,
  1 AS `complaint_type`,
  1 AS `latlng`,
  1 AS `county`,
  1 AS `location_string`,
  1 AS `complaint`,
  1 AS `complaint_details`,
  1 AS `photo`,
  1 AS `dated`,
  1 AS `timed`,
  1 AS `indexed`,
  1 AS `rating`,
  1 AS `status`,
  1 AS `channel`,
  1 AS `sectionid`,
  1 AS `reservationid` */;
SET character_set_client = @saved_cs_client;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `complaints_closed_archive` (
  `id` int(11) NOT NULL,
  `ticket_no` varchar(50) NOT NULL,
  `deviceid` varchar(50) NOT NULL,
  `complaint_type` varchar(255) NOT NULL,
  `latlng` varchar(255) NOT NULL,
  `county` text NOT NULL,
  `location_string` text NOT NULL,
  `complaint` text NOT NULL,
  `complaint_details` text NOT NULL,
  `photo` text NOT NULL,
  `dated` varchar(20) NOT NULL,
  `timed` varchar(20) NOT NULL,
  `indexed` varchar(20) NOT NULL,
  `rating` varchar(20) NOT NULL,
  `status` varchar(20) NOT NULL,
  `channel` varchar(50) NOT NULL,
  `sectionid` varchar(50) NOT NULL,
  `reservationid` varchar(50) NOT NULL DEFAULT '',
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
SET @saved_cs_client     = @@character_set_client;
SET character_set_client = utf8;
/*!50001 CREATE VIEW `complaints_processing` AS SELECT
 1 AS `id`,
  1 AS `ticket_no`,
  1 AS `deviceid`,
  1 AS `complaint_type`,
  1 AS `latlng`,
  1 AS `county`,
  1 AS `location_string`,
  1 AS `complaint`,
  1 AS `complaint_details`,
  1 AS `photo`,
  1 AS `dated`,
  1 AS `timed`,
  1 AS `indexed`,
  1 AS `rating`,
  1 AS `status`,
  1 AS `channel`,
  1 AS `sectionid`,
  1 AS `reservationid` */;
SET character_set_client = @saved_cs_client;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `contact_us` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `contacts` text NOT NULL,
  `status` varchar(20) NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `companyid` varchar(50) NOT NULL,
  `branchid` varchar(50) NOT NULL,
  `function` varchar(255) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `faq` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `category` varchar(60) NOT NULL DEFAULT '',
  `question` varchar(255) NOT NULL DEFAULT '',
  `answer` text NOT NULL,
  `audience` varchar(20) NOT NULL DEFAULT 'traveller',
  `sort_order` int(11) NOT NULL DEFAULT 0,
  `status` varchar(1) NOT NULL DEFAULT '1',
  `dated` varchar(30) NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `idx_audience` (`audience`,`status`,`sort_order`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `amount` varchar(50) NOT NULL,
  `digsig` text NOT NULL,
  PRIMARY KEY (`id`),
  KEY `clientid` (`clientid`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc_credit` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `credit_ref` varchar(255) NOT NULL,
  `type` text NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `amount_credited` varchar(50) NOT NULL,
  `old_acc_balance` varchar(50) NOT NULL,
  `new_acc_balance` varchar(50) NOT NULL,
  `dated` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc_credit_history` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `credit_ref` varchar(255) NOT NULL,
  `type` text NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `amount_credited` varchar(50) NOT NULL,
  `old_acc_balance` varchar(50) NOT NULL,
  `new_acc_balance` varchar(50) NOT NULL,
  `dated` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc_credit_invoice` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `invoice_no` varchar(50) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `amount_due` varchar(20) NOT NULL,
  `payment_ref` varchar(50) NOT NULL,
  `status` varchar(20) NOT NULL,
  `amount_paid` varchar(20) NOT NULL,
  `payee_names` varchar(255) NOT NULL,
  `payee_phone` varchar(50) NOT NULL,
  `date_paid` varchar(20) NOT NULL,
  `method` varchar(255) NOT NULL,
  `account` varchar(100) NOT NULL,
  `employeeid` varchar(50) NOT NULL,
  `salaryid` varchar(50) NOT NULL,
  `message` text NOT NULL,
  `instruction` text NOT NULL,
  `transaction_fee` varchar(50) NOT NULL,
  `convinience_fee` varchar(50) NOT NULL,
  `commission_fee` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc_debit` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `debit_ref` varchar(255) NOT NULL,
  `type` text NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `amount_debited` varchar(50) NOT NULL,
  `old_acc_balance` varchar(50) NOT NULL,
  `new_acc_balance` varchar(50) NOT NULL,
  `dated` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `myacc_debit_invoice` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `invoice_no` varchar(50) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `amount_due` varchar(20) NOT NULL,
  `payment_ref` varchar(250) NOT NULL,
  `status` varchar(20) NOT NULL,
  `amount_paid` varchar(20) NOT NULL,
  `payer_names` varchar(255) NOT NULL,
  `payer_phone` text NOT NULL,
  `date_paid` varchar(20) NOT NULL,
  `method` varchar(255) NOT NULL,
  `instruction` text NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `payment_account` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `platform` varchar(255) NOT NULL,
  `channel_code` varchar(50) NOT NULL,
  `bill_type` varchar(255) NOT NULL,
  `business_code` varchar(20) NOT NULL,
  `passkey` varchar(1000) NOT NULL,
  `part1` varchar(1000) NOT NULL,
  `part2` varchar(1000) NOT NULL,
  `currency` text NOT NULL,
  `client_type` varchar(255) NOT NULL,
  `hasicon` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `payment_method_setting` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `method_code` varchar(60) NOT NULL,
  `display_name` varchar(120) NOT NULL,
  `provider` varchar(60) NOT NULL,
  `environment` varchar(20) NOT NULL DEFAULT 'sandbox',
  `configuration` mediumtext NOT NULL,
  `notes` text DEFAULT NULL,
  `is_active` tinyint(1) NOT NULL DEFAULT 1,
  `created_by` int(11) DEFAULT NULL,
  `created_at` datetime NOT NULL DEFAULT current_timestamp(),
  `updated_by` int(11) DEFAULT NULL,
  `updated_at` datetime NOT NULL DEFAULT current_timestamp() ON UPDATE current_timestamp(),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_payment_method_setting_code` (`method_code`),
  KEY `idx_payment_method_setting_active` (`is_active`,`provider`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `payments` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `entity` text NOT NULL,
  `entityid` varchar(50) NOT NULL,
  `payment_ref` varchar(255) NOT NULL,
  `amount` varchar(50) NOT NULL,
  `dated` varchar(50) NOT NULL,
  `method` varchar(255) NOT NULL,
  `payer_names` varchar(255) NOT NULL,
  `clientid` varchar(50) NOT NULL,
  `mobile` varchar(300) NOT NULL,
  `posta_response` text NOT NULL,
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `proc_log` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `userid` varchar(50) NOT NULL,
  `entityid` varchar(50) NOT NULL,
  `affected_table` varchar(255) NOT NULL,
  `log` text NOT NULL,
  `action` varchar(255) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `timed` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `proc_log_archive` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `userid` varchar(50) NOT NULL,
  `entityid` varchar(50) NOT NULL,
  `affected_table` varchar(255) NOT NULL,
  `log` text NOT NULL,
  `action` varchar(255) NOT NULL,
  `dated` varchar(20) NOT NULL,
  `timed` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `proc_log_payment_gateway` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL,
  `processid` varchar(50) NOT NULL,
  `process` varchar(255) NOT NULL,
  `request` text NOT NULL,
  `response` longtext NOT NULL,
  `dated` varchar(100) NOT NULL,
  `timed` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `rate_limit` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `bucket` varchar(40) NOT NULL,
  `ref` varchar(160) NOT NULL,
  `attempted_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_rl` (`bucket`,`ref`,`attempted_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `settings` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `settings` varchar(255) NOT NULL,
  `value` text NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `sms_send` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `msisdn` varchar(20) NOT NULL,
  `message` text NOT NULL,
  `dated` varchar(20) NOT NULL,
  `time` varchar(20) NOT NULL,
  `send_status` varchar(50) NOT NULL,
  `send_message` text NOT NULL,
  `response_status` varchar(20) NOT NULL,
  `response_message` varchar(500) NOT NULL,
  `vendor` varchar(255) NOT NULL,
  `clientid` varchar(50) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `users` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `names` varchar(255) NOT NULL,
  `username` varchar(255) NOT NULL,
  `password` varchar(255) NOT NULL,
  `mobile` varchar(20) NOT NULL,
  `date_created` varchar(20) NOT NULL,
  `role` int(11) NOT NULL,
  `status` int(11) NOT NULL,
  `rights` text NOT NULL,
  `app_code` varchar(20) NOT NULL,
  `sectionid` varchar(50) NOT NULL,
  `extension` varchar(50) NOT NULL,
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `users_rights` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `group_title` varchar(255) NOT NULL,
  `title` varchar(255) NOT NULL,
  `act` varchar(255) NOT NULL,
  `value` varchar(255) NOT NULL,
  `indexed` varchar(20) NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `users_roles` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `role` varchar(500) NOT NULL,
  `role_name` varchar(255) NOT NULL,
  `rights` text NOT NULL,
  `sectionid` varchar(50) DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!40101 SET character_set_client = utf8 */;
CREATE TABLE IF NOT EXISTS `users_sections` (
  `id` int(11) NOT NULL AUTO_INCREMENT,
  `section` varchar(255) NOT NULL,
  `department` varchar(255) NOT NULL,
  `directorate` varchar(255) NOT NULL,
  `contact_us` text NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;
/*!50001 DROP VIEW IF EXISTS `complaints_closed`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_general_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 SQL SECURITY DEFINER */
/*!50001 VIEW `complaints_closed` AS select `complaints`.`id` AS `id`,`complaints`.`ticket_no` AS `ticket_no`,`complaints`.`deviceid` AS `deviceid`,`complaints`.`complaint_type` AS `complaint_type`,`complaints`.`latlng` AS `latlng`,`complaints`.`county` AS `county`,`complaints`.`location_string` AS `location_string`,`complaints`.`complaint` AS `complaint`,`complaints`.`complaint_details` AS `complaint_details`,`complaints`.`photo` AS `photo`,`complaints`.`dated` AS `dated`,`complaints`.`timed` AS `timed`,`complaints`.`indexed` AS `indexed`,`complaints`.`rating` AS `rating`,`complaints`.`status` AS `status`,`complaints`.`channel` AS `channel`,`complaints`.`sectionid` AS `sectionid`,`complaints`.`reservationid` AS `reservationid` from `complaints` where `complaints`.`status` in ('97','99') */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;
/*!50001 DROP VIEW IF EXISTS `complaints_processing`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_general_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 SQL SECURITY DEFINER */
/*!50001 VIEW `complaints_processing` AS select `complaints`.`id` AS `id`,`complaints`.`ticket_no` AS `ticket_no`,`complaints`.`deviceid` AS `deviceid`,`complaints`.`complaint_type` AS `complaint_type`,`complaints`.`latlng` AS `latlng`,`complaints`.`county` AS `county`,`complaints`.`location_string` AS `location_string`,`complaints`.`complaint` AS `complaint`,`complaints`.`complaint_details` AS `complaint_details`,`complaints`.`photo` AS `photo`,`complaints`.`dated` AS `dated`,`complaints`.`timed` AS `timed`,`complaints`.`indexed` AS `indexed`,`complaints`.`rating` AS `rating`,`complaints`.`status` AS `status`,`complaints`.`channel` AS `channel`,`complaints`.`sectionid` AS `sectionid`,`complaints`.`reservationid` AS `reservationid` from `complaints` where `complaints`.`status` in ('2','3','4','5','6') */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;


