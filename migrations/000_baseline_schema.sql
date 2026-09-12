-- 000: baseline schema.
--
-- Migrations are numbered to 019 but only 001, 018 and 019 were ever
-- committed; everything between was applied straight to production. That
-- meant the schema could not be rebuilt from this repository at all.
--
-- This is a structure-only dump of production taken 2026-09-10. Apply it
-- first on a new environment, then any migration numbered above 019.
-- Every future schema change must land here as a numbered file before it
-- is deployed.
--

-- MySQL dump 10.13  Distrib 8.0.46, for Linux (x86_64)
--
-- Host: localhost    Database: laquete_tours
-- ------------------------------------------------------
-- Server version	8.0.46-0ubuntu0.22.04.4

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `acc_move_fund_to_utility`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `acc_move_fund_to_utility` (
  `id` int NOT NULL AUTO_INCREMENT,
  `MerchantCode` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `debit_ref` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `app_version`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `app_version` (
  `id` int NOT NULL AUTO_INCREMENT,
  `version` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `check_version` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `end_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `attachment`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `attachment` (
  `id` int NOT NULL AUTO_INCREMENT,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `path` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `tag` text COLLATE utf8mb4_general_ci NOT NULL,
  `uploaded_by` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=195 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `booking_expense`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `booking_expense` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) NOT NULL,
  `chargeid` varchar(50) NOT NULL DEFAULT '',
  `category` varchar(50) NOT NULL DEFAULT 'other',
  `supplier` varchar(255) NOT NULL DEFAULT '',
  `description` varchar(255) NOT NULL DEFAULT '',
  `amount` decimal(14,2) NOT NULL DEFAULT '0.00',
  `currency` varchar(20) NOT NULL DEFAULT 'KES',
  `dated` date DEFAULT NULL,
  `payment_ref` varchar(100) NOT NULL DEFAULT '',
  `recorded_by` varchar(50) NOT NULL DEFAULT '',
  `created_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_expense_reservation` (`reservationid`),
  KEY `idx_expense_category` (`category`),
  KEY `idx_expense_dated` (`dated`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `booking_refund`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `booking_refund` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) NOT NULL DEFAULT '',
  `invoiceid` varchar(50) NOT NULL DEFAULT '',
  `clientid` varchar(50) NOT NULL DEFAULT '',
  `currency` varchar(10) NOT NULL DEFAULT '',
  `amount` decimal(14,2) NOT NULL DEFAULT '0.00',
  `method` varchar(50) NOT NULL DEFAULT '',
  `reference` varchar(120) NOT NULL DEFAULT '',
  `reason` varchar(255) NOT NULL DEFAULT '',
  `authorised_by` varchar(50) NOT NULL DEFAULT '',
  `dated` date DEFAULT NULL,
  `timed` time DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_reservation` (`reservationid`),
  KEY `idx_client` (`clientid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `bookings`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `bookings` (
  `id` int NOT NULL AUTO_INCREMENT,
  `branchid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `branch`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `branch` (
  `id` int NOT NULL AUTO_INCREMENT,
  `companyid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `county` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `area` text COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `theme_color` text COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `iconindex` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `starttime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `endtime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=77 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `brand`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `brand` (
  `id` int NOT NULL AUTO_INCREMENT,
  `brand` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `charges_settings`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `charges_settings` (
  `id` int NOT NULL AUTO_INCREMENT,
  `charge_name` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `entity` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `charges_low` text COLLATE utf8mb4_general_ci NOT NULL,
  `charges_mid` text COLLATE utf8mb4_general_ci NOT NULL,
  `charges_high` text COLLATE utf8mb4_general_ci NOT NULL,
  `frequency` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `narration` text COLLATE utf8mb4_general_ci NOT NULL,
  `setup_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=41 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client` (
  `id` int NOT NULL AUTO_INCREMENT,
  `names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `mobile` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `date_created` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `email` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `password` text COLLATE utf8mb4_general_ci NOT NULL,
  `client_type` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `pointqr` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `companyid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `branchid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `rights` text COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `extension` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `role` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=92 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_company`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_company` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `companyid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `branchid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `client_type` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=29 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_conductor_vehicle`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_conductor_vehicle` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `vehicleid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `regno` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `brand` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=22 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_currency`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_currency` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `details` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=26 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_director_license`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_director_license` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `expiry_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=76 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_director_license_invoice`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_director_license_invoice` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_phone` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=23 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_director_settings`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_director_settings` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `director_license_part1` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `director_license_part2` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `employee_token_license` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `merchantcode` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `agency_status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `agentid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `superagentid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `share_rate` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `max_agents` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=40 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_document`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_document` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `doc_type` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'passport',
  `doc_number` varchar(60) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `issuing_country` varchar(60) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `expires_on` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `file_path` varchar(255) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `original_name` varchar(255) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `status` varchar(1) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '1',
  `uploaded_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_client` (`clientid`,`status`)
) ENGINE=InnoDB AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_driver_rating`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_driver_rating` (
  `id` int NOT NULL AUTO_INCREMENT,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `total_rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating_counts` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_driver_vehicle`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_driver_vehicle` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `vehicleid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `regno` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `brand` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=44 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_favourite`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_favourite` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `entity_type` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `created_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_fav` (`clientid`,`entity_type`,`entityid`),
  KEY `idx_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_language`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_language` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `language` varchar(8) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'en',
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_next_of_kin`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_next_of_kin` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `names` varchar(120) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `relationship` varchar(60) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `mobile` varchar(40) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `email` varchar(120) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `updated_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_notification`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_notification` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `type` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'general',
  `title` varchar(200) COLLATE utf8mb4_general_ci NOT NULL,
  `body` text COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `invoiceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `read_at` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `emailed` varchar(1) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '0',
  `created_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_notification_client` (`clientid`),
  KEY `idx_notification_unread` (`clientid`,`read_at`),
  KEY `idx_notification_created` (`created_at`)
) ENGINE=InnoDB AUTO_INCREMENT=45 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_position`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_position` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL DEFAULT '',
  `latitude` decimal(10,7) NOT NULL DEFAULT '0.0000000',
  `longitude` decimal(10,7) NOT NULL DEFAULT '0.0000000',
  `accuracy` decimal(10,2) NOT NULL DEFAULT '0.00',
  `reported_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `client_stakeholder`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client_stakeholder` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `stake` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `customerid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `rate` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `max_amount` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `company`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `company` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `iconindex` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=85 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaint_chat`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaint_chat` (
  `id` int NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `message` text COLLATE utf8mb4_general_ci NOT NULL,
  `quotedid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `remoteid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sender` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `read_by_client` varchar(1) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '0',
  PRIMARY KEY (`id`),
  KEY `idx_chat_unread` (`ticket_no`,`sender`(8),`read_by_client`)
) ENGINE=MyISAM AUTO_INCREMENT=60 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaints`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints` (
  `id` int NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `idx_complaints_ticket` (`ticket_no`),
  KEY `idx_complaints_status` (`status`),
  KEY `idx_complaints_device` (`deviceid`(40)),
  KEY `idx_complaints_booking` (`reservationid`)
) ENGINE=MyISAM AUTO_INCREMENT=19 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaints_action`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_action` (
  `id` int NOT NULL AUTO_INCREMENT,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `support_channel` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `date_issued` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `time_issued` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `issued_by` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `issued_to` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `previous_actionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `next_actionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `action_required` text COLLATE utf8mb4_general_ci NOT NULL,
  `action_taken` text COLLATE utf8mb4_general_ci NOT NULL,
  `resolution_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `resolution_time` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_before_status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_after_status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `action_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=71 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaints_bak_009`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_bak_009` (
  `id` int NOT NULL DEFAULT '0',
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Temporary view structure for view `complaints_closed`
--

SET @saved_cs_client     = @@character_set_client;
/*!50503 SET character_set_client = utf8mb4 */;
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
 1 AS `reservationid`*/;
SET character_set_client = @saved_cs_client;

--
-- Table structure for table `complaints_closed_archive`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_closed_archive` (
  `id` int NOT NULL,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaints_closed_bak_009`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_closed_bak_009` (
  `id` int NOT NULL,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Temporary view structure for view `complaints_processing`
--

SET @saved_cs_client     = @@character_set_client;
/*!50503 SET character_set_client = utf8mb4 */;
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
 1 AS `reservationid`*/;
SET character_set_client = @saved_cs_client;

--
-- Table structure for table `complaints_processing_archive`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_processing_archive` (
  `id` int NOT NULL,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `complaints_processing_bak_009`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `complaints_processing_bak_009` (
  `id` int NOT NULL,
  `ticket_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `deviceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `county` text COLLATE utf8mb4_general_ci NOT NULL,
  `location_string` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint` text COLLATE utf8mb4_general_ci NOT NULL,
  `complaint_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `photo` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `channel` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `contact_us`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `contact_us` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contacts` text COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `companyid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `branchid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `function` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `faq`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `faq` (
  `id` int NOT NULL AUTO_INCREMENT,
  `category` varchar(60) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `question` varchar(255) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `answer` text COLLATE utf8mb4_general_ci NOT NULL,
  `audience` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'traveller',
  `sort_order` int NOT NULL DEFAULT '0',
  `status` varchar(1) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '1',
  `dated` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `idx_audience` (`audience`,`status`,`sort_order`)
) ENGINE=InnoDB AUTO_INCREMENT=10 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `gallery`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `gallery` (
  `id` int NOT NULL AUTO_INCREMENT,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `path` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `tag` text COLLATE utf8mb4_general_ci NOT NULL,
  `profile_photo` int NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=28 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `hotel`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `hotel` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `county` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `geofence` text COLLATE utf8mb4_general_ci NOT NULL,
  `website` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `location` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `hotel_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `room_types` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=91 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `hotel_activity`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `hotel_activity` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `county` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `geofence` text COLLATE utf8mb4_general_ci NOT NULL,
  `website` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `location` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `hotelid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=20 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `digsig` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`),
  KEY `clientid` (`clientid`)
) ENGINE=MyISAM AUTO_INCREMENT=43 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_credit`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_credit` (
  `id` int NOT NULL AUTO_INCREMENT,
  `credit_ref` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `type` text COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_credited` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `old_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `new_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=156 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_credit_history`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_credit_history` (
  `id` int NOT NULL AUTO_INCREMENT,
  `credit_ref` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `type` text COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_credited` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `old_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `new_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_credit_invoice`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_credit_invoice` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payee_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payee_phone` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `account` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `employeeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `salaryid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `message` text COLLATE utf8mb4_general_ci NOT NULL,
  `instruction` text COLLATE utf8mb4_general_ci NOT NULL,
  `transaction_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `convinience_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `commission_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=185 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_credit_invoice_history`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_credit_invoice_history` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payee_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payee_phone` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `account` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `employeeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `salaryid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `message` text COLLATE utf8mb4_general_ci NOT NULL,
  `instruction` text COLLATE utf8mb4_general_ci NOT NULL,
  `transaction_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `convinience_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `commission_fee` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=162 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_debit`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_debit` (
  `id` int NOT NULL AUTO_INCREMENT,
  `debit_ref` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `type` text COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_debited` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `old_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `new_acc_balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=105 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_debit_invoice`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_debit_invoice` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(250) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_phone` text COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `instruction` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=170 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `myacc_debit_invoice_history`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `myacc_debit_invoice_history` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(250) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_phone` text COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `instruction` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=147 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package` (
  `id` int NOT NULL AUTO_INCREMENT,
  `package` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `distance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `duration` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `rating` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `days` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=55 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking` (
  `id` int NOT NULL AUTO_INCREMENT,
  `packageid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `package` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `residence` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `additional_info` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `end_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `start_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `room_order` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `tourist_manifest` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `email` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `prefered_vehicle_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `prefered_hotel_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `confirmation_status` text COLLATE utf8mb4_general_ci NOT NULL,
  `days` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `arrival_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `arrival_mode_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `departure_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `departure_mode_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `hostid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `booking_status` varchar(50) COLLATE utf8mb4_general_ci DEFAULT 'pending' COMMENT 'pending|confirmed|active|completed',
  `payment_deposit_confirmed` tinyint(1) DEFAULT '0',
  `travel_date_actual` date DEFAULT NULL,
  `deposit_authorised_by` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '' COMMENT 'client.id of the director who allowed booking below the deposit threshold',
  `budget_fx` text COLLATE utf8mb4_general_ci,
  PRIMARY KEY (`id`),
  KEY `idx_booking_status` (`booking_status`),
  KEY `idx_clientid_status` (`clientid`,`booking_status`)
) ENGINE=InnoDB AUTO_INCREMENT=9004 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking_action_request`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking_action_request` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `request_type` varchar(30) COLLATE utf8mb4_general_ci NOT NULL,
  `requested_start_date` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `requested_end_date` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `request_notes` text COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'pending',
  `admin_notes` text COLLATE utf8mb4_general_ci NOT NULL,
  `created_at` datetime NOT NULL,
  `reviewed_at` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  PRIMARY KEY (`id`),
  KEY `idx_action_reservation` (`reservationid`),
  KEY `idx_action_client` (`clientid`),
  KEY `idx_action_status` (`status`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking_invoice`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking_invoice` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(250) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `tourist` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_phone` text COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `instruction` text COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoiced_amount` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `tax_amount` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking_itinerary_progress`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking_itinerary_progress` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` int NOT NULL,
  `destination_index` int NOT NULL,
  `destination_id` int DEFAULT NULL,
  `status` varchar(50) COLLATE utf8mb4_general_ci DEFAULT 'pending' COMMENT 'pending|in_progress|done',
  `started_at` datetime DEFAULT NULL,
  `completed_at` datetime DEFAULT NULL,
  `notes` text COLLATE utf8mb4_general_ci,
  `guide_id` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_progress_dest` (`reservationid`,`destination_id`),
  KEY `idx_status` (`status`),
  KEY `idx_updated_at` (`updated_at`),
  KEY `idx_reservationid` (`reservationid`),
  KEY `idx_destination_id` (`destination_id`),
  CONSTRAINT `package_booking_itinerary_progress_ibfk_1` FOREIGN KEY (`reservationid`) REFERENCES `package_booking` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=22 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking_review`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking_review` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `packageid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `rating` int NOT NULL,
  `feedback` text COLLATE utf8mb4_general_ci NOT NULL,
  `reviewed_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_review_reservation` (`reservationid`),
  KEY `idx_review_package` (`packageid`),
  KEY `idx_review_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_booking_tickets`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_booking_tickets` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` int NOT NULL,
  `file_path` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `original_filename` varchar(255) COLLATE utf8mb4_general_ci DEFAULT NULL,
  `ticket_type` varchar(50) COLLATE utf8mb4_general_ci DEFAULT 'air' COMMENT 'air|bus|train|etc',
  `file_size` int DEFAULT NULL,
  `uploaded_by` int DEFAULT NULL COMMENT 'admin user id who uploaded',
  `uploaded_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_reservationid` (`reservationid`),
  KEY `idx_uploaded_at` (`uploaded_at`),
  CONSTRAINT `package_booking_tickets_ibfk_1` FOREIGN KEY (`reservationid`) REFERENCES `package_booking` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_destination`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_destination` (
  `id` int NOT NULL AUTO_INCREMENT,
  `packageid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `day` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `day_description` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `itinerary` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `trip_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin_latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `originid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `destinationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_distance` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_duration` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_starttime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_endtime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_starttime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_endtime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_activities` text COLLATE utf8mb4_general_ci NOT NULL,
  `destination_transport_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_index` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `booking_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `transport_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=47 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_invoice_payment`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_invoice_payment` (
  `id` int NOT NULL AUTO_INCREMENT,
  `invoiceid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `receipt_no` varchar(60) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `provider` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `method` varchar(30) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `currency` varchar(10) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `amount_paid` decimal(14,2) NOT NULL DEFAULT '0.00',
  `balance_before` decimal(14,2) NOT NULL DEFAULT '0.00',
  `balance_after` decimal(14,2) NOT NULL DEFAULT '0.00',
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL DEFAULT 'settled',
  `payer_names` varchar(200) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `payment_ref` varchar(120) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `paid_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uniq_payment_ref` (`provider`,`payment_ref`),
  KEY `idx_payment_invoice` (`invoiceid`),
  KEY `idx_payment_client` (`clientid`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_reservation`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_reservation` (
  `id` int NOT NULL AUTO_INCREMENT,
  `packageid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `package` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `residence` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `additional_info` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `end_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `start_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `room_order` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `tourist_manifest` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `email` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `prefered_vehicle_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `prefered_hotel_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `confirmation_status` text COLLATE utf8mb4_general_ci NOT NULL,
  `days` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `arrival_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `arrival_mode_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `departure_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `departure_mode_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `hostid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '',
  `booking_status` varchar(50) COLLATE utf8mb4_general_ci DEFAULT 'pending' COMMENT 'pending|confirmed|active|completed',
  `payment_deposit_confirmed` tinyint(1) DEFAULT '0',
  `travel_date_actual` date DEFAULT NULL,
  `deposit_authorised_by` varchar(50) COLLATE utf8mb4_general_ci NOT NULL DEFAULT '' COMMENT 'client.id of the director who allowed booking below the deposit threshold',
  `budget_fx` text COLLATE utf8mb4_general_ci,
  PRIMARY KEY (`id`),
  KEY `idx_booking_status` (`booking_status`),
  KEY `idx_clientid_status` (`clientid`,`booking_status`),
  KEY `idx_clientid_dated` (`clientid`,`dated`)
) ENGINE=InnoDB AUTO_INCREMENT=46 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_reservation_charges`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_reservation_charges` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `entity_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `itemid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `item_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `days` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `unit_price` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `total_amount` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `facilitation_fee` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `balance` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=122 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `package_reservation_destination`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `package_reservation_destination` (
  `id` int NOT NULL AUTO_INCREMENT,
  `packageid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `day` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `day_description` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `itinerary` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `trip_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `origin_latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `originid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `destinationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_distance` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_duration` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_starttime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `travel_endtime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_starttime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_endtime` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_activities` text COLLATE utf8mb4_general_ci NOT NULL,
  `destination_transport_mode` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `destination_index` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `booking_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `transport_details` text COLLATE utf8mb4_general_ci NOT NULL,
  `reservationid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=121 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `park_sighting`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `park_sighting` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) NOT NULL DEFAULT '',
  `guide_names` varchar(120) NOT NULL DEFAULT '',
  `species` varchar(80) NOT NULL DEFAULT '',
  `title` varchar(120) NOT NULL DEFAULT '',
  `notes` varchar(255) NOT NULL DEFAULT '',
  `latitude` decimal(10,7) NOT NULL DEFAULT '0.0000000',
  `longitude` decimal(10,7) NOT NULL DEFAULT '0.0000000',
  `park` varchar(120) NOT NULL DEFAULT '',
  `sighting_date` date NOT NULL,
  `created_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_day` (`sighting_date`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `park_sighting_photo`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `park_sighting_photo` (
  `id` int NOT NULL AUTO_INCREMENT,
  `sightingid` int NOT NULL DEFAULT '0',
  `file_path` varchar(255) NOT NULL DEFAULT '',
  `uploaded_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_sighting` (`sightingid`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `payment_account`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payment_account` (
  `id` int NOT NULL AUTO_INCREMENT,
  `platform` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `channel_code` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `bill_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `business_code` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `passkey` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `part1` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `part2` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `currency` text COLLATE utf8mb4_general_ci NOT NULL,
  `client_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `hasicon` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `payments`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payments` (
  `id` int NOT NULL AUTO_INCREMENT,
  `entity` text COLLATE utf8mb4_general_ci NOT NULL,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `amount` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `mobile` varchar(300) COLLATE utf8mb4_general_ci NOT NULL,
  `posta_response` text COLLATE utf8mb4_general_ci NOT NULL,
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=114 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `proc_log`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `proc_log` (
  `id` int NOT NULL AUTO_INCREMENT,
  `userid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `affected_table` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `log` text COLLATE utf8mb4_general_ci NOT NULL,
  `action` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=440 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `proc_log_archive`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `proc_log_archive` (
  `id` int NOT NULL AUTO_INCREMENT,
  `userid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `entityid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `affected_table` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `log` text COLLATE utf8mb4_general_ci NOT NULL,
  `action` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=269 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `proc_log_payment_gateway`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `proc_log_payment_gateway` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `processid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `process` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `request` text COLLATE utf8mb4_general_ci NOT NULL,
  `response` longtext COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=254 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `settings`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `settings` (
  `id` int NOT NULL AUTO_INCREMENT,
  `settings` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `value` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=66 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `site`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `site` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `county` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `geofence` text COLLATE utf8mb4_general_ci NOT NULL,
  `website` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `location` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `site_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=90 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `site_activity`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `site_activity` (
  `id` int NOT NULL AUTO_INCREMENT,
  `name` text COLLATE utf8mb4_general_ci NOT NULL,
  `county` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `geofence` text COLLATE utf8mb4_general_ci NOT NULL,
  `website` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `location` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `siteid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=10 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `sms_send`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sms_send` (
  `id` int NOT NULL AUTO_INCREMENT,
  `msisdn` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `message` text COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `time` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `send_status` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `send_message` text COLLATE utf8mb4_general_ci NOT NULL,
  `response_status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `response_message` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `vendor` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=167 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `trip_talk`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `trip_talk` (
  `id` int NOT NULL AUTO_INCREMENT,
  `reservationid` varchar(50) NOT NULL DEFAULT '',
  `sender_role` varchar(10) NOT NULL DEFAULT '',
  `senderid` varchar(50) NOT NULL DEFAULT '',
  `sender_names` varchar(120) NOT NULL DEFAULT '',
  `body` text NOT NULL,
  `source_lang` varchar(8) NOT NULL DEFAULT 'en',
  `read_at` datetime DEFAULT NULL,
  `kind` varchar(16) NOT NULL DEFAULT 'talk',
  `created_at` datetime NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_reservation` (`reservationid`,`id`)
) ENGINE=InnoDB AUTO_INCREMENT=18 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `users`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` int NOT NULL AUTO_INCREMENT,
  `names` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `username` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `password` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `mobile` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `date_created` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `role` int NOT NULL,
  `status` int NOT NULL,
  `rights` text COLLATE utf8mb4_general_ci NOT NULL,
  `app_code` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `extension` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `users_rights`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users_rights` (
  `id` int NOT NULL AUTO_INCREMENT,
  `group_title` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `title` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `act` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `value` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=84 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `users_roles`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users_roles` (
  `id` int NOT NULL AUTO_INCREMENT,
  `role` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `role_name` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `rights` text COLLATE utf8mb4_general_ci NOT NULL,
  `sectionid` varchar(50) COLLATE utf8mb4_general_ci DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `users_sections`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users_sections` (
  `id` int NOT NULL AUTO_INCREMENT,
  `section` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `department` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `directorate` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `contact_us` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vehicle_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `capacity` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `number` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `branding` text COLLATE utf8mb4_general_ci NOT NULL,
  `driver` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `conductor` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `seating` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vphash` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `owner` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `ownerid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `owner_mobile` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_archive`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_archive` (
  `id` int NOT NULL,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vehicle_type` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `capacity` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `number` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `branding` text COLLATE utf8mb4_general_ci NOT NULL,
  `driver` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `conductor` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `seating` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vphash` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `owner` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `ownerid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `owner_mobile` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  UNIQUE KEY `id` (`id`)
) ENGINE=MyISAM DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_charge`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_charge` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `chargeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `queueid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `tripid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` date NOT NULL,
  `narration` text COLLATE utf8mb4_general_ci NOT NULL,
  `accountid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `paying_mobile` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `balance` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `route` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `terminal` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=187 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_charges_invoice`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_charges_invoice` (
  `id` int NOT NULL AUTO_INCREMENT,
  `clientid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `invoice_no` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_due` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payment_ref` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `amount_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `payer_phone` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `date_paid` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `method` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `period` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `transactionid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `chargeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=199 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_expenses`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_expenses` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `expense` text COLLATE utf8mb4_general_ci NOT NULL,
  `amount` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `timed` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `declared_by` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `details` text COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=66 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_latlng`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_latlng` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(100) COLLATE utf8mb4_general_ci NOT NULL,
  `indexed` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `bearing` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=10 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_latlng_trail`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_latlng_trail` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `routeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `tripid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `distance_from_prev` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` date NOT NULL,
  `bearing` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=116 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_latlng_trail_history`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_latlng_trail_history` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `routeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `tripid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `latlng` varchar(1000) COLLATE utf8mb4_general_ci NOT NULL,
  `distance_from_prev` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `dated` date NOT NULL,
  `bearing` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=116 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_license`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_license` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_no` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_issue_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_expiry_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_no` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_issue_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_expiry_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date1` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date2` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date3` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date1` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date2` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date3` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_license_history`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_license_history` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_no` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_issue_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_expiry_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_no` varchar(500) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_issue_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_expiry_date` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date1` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date2` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `rsl_notification_date3` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date1` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date2` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vic_notification_date3` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_route`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_route` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  `vehicleid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `routeid` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=33 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Table structure for table `vehicle_seating`
--

/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `vehicle_seating` (
  `id` int NOT NULL AUTO_INCREMENT,
  `regno` varchar(50) COLLATE utf8mb4_general_ci NOT NULL,
  `seating` varchar(255) COLLATE utf8mb4_general_ci NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=MyISAM AUTO_INCREMENT=7 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping routines for database 'laquete_tours'
--

--
-- Final view structure for view `complaints_closed`
--

/*!50001 DROP VIEW IF EXISTS `complaints_closed`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_0900_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `complaints_closed` AS select `complaints`.`id` AS `id`,`complaints`.`ticket_no` AS `ticket_no`,`complaints`.`deviceid` AS `deviceid`,`complaints`.`complaint_type` AS `complaint_type`,`complaints`.`latlng` AS `latlng`,`complaints`.`county` AS `county`,`complaints`.`location_string` AS `location_string`,`complaints`.`complaint` AS `complaint`,`complaints`.`complaint_details` AS `complaint_details`,`complaints`.`photo` AS `photo`,`complaints`.`dated` AS `dated`,`complaints`.`timed` AS `timed`,`complaints`.`indexed` AS `indexed`,`complaints`.`rating` AS `rating`,`complaints`.`status` AS `status`,`complaints`.`channel` AS `channel`,`complaints`.`sectionid` AS `sectionid`,`complaints`.`reservationid` AS `reservationid` from `complaints` where (`complaints`.`status` in ('97','99')) */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;

--
-- Final view structure for view `complaints_processing`
--

/*!50001 DROP VIEW IF EXISTS `complaints_processing`*/;
/*!50001 SET @saved_cs_client          = @@character_set_client */;
/*!50001 SET @saved_cs_results         = @@character_set_results */;
/*!50001 SET @saved_col_connection     = @@collation_connection */;
/*!50001 SET character_set_client      = utf8mb4 */;
/*!50001 SET character_set_results     = utf8mb4 */;
/*!50001 SET collation_connection      = utf8mb4_0900_ai_ci */;
/*!50001 CREATE ALGORITHM=UNDEFINED */
/*!50013 DEFINER=`root`@`localhost` SQL SECURITY DEFINER */
/*!50001 VIEW `complaints_processing` AS select `complaints`.`id` AS `id`,`complaints`.`ticket_no` AS `ticket_no`,`complaints`.`deviceid` AS `deviceid`,`complaints`.`complaint_type` AS `complaint_type`,`complaints`.`latlng` AS `latlng`,`complaints`.`county` AS `county`,`complaints`.`location_string` AS `location_string`,`complaints`.`complaint` AS `complaint`,`complaints`.`complaint_details` AS `complaint_details`,`complaints`.`photo` AS `photo`,`complaints`.`dated` AS `dated`,`complaints`.`timed` AS `timed`,`complaints`.`indexed` AS `indexed`,`complaints`.`rating` AS `rating`,`complaints`.`status` AS `status`,`complaints`.`channel` AS `channel`,`complaints`.`sectionid` AS `sectionid`,`complaints`.`reservationid` AS `reservationid` from `complaints` where (`complaints`.`status` in ('2','3','4','5','6')) */;
/*!50001 SET character_set_client      = @saved_cs_client */;
/*!50001 SET character_set_results     = @saved_cs_results */;
/*!50001 SET collation_connection      = @saved_col_connection */;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-09-10  3:33:21
