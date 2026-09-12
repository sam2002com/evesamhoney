-- Migration: Add booking status tracking and ticket management
-- Date: 2026-08-08
-- Description: Adds booking status, payment confirmation, itinerary progress tracking, and ticket management

-- 1. Add columns to package_reservation table for booking status and payment confirmation
ALTER TABLE package_reservation 
ADD COLUMN booking_status VARCHAR(50) DEFAULT 'pending' COMMENT 'pending|confirmed|active|completed' AFTER status,
ADD COLUMN payment_deposit_confirmed BOOLEAN DEFAULT 0 AFTER booking_status,
ADD COLUMN travel_date_actual DATE AFTER payment_deposit_confirmed,
ADD INDEX idx_booking_status (booking_status),
ADD INDEX idx_clientid_status (clientid, booking_status);

-- 2. Create table for real-time itinerary progress tracking
CREATE TABLE IF NOT EXISTS package_booking_itinerary_progress (
  id INT AUTO_INCREMENT PRIMARY KEY,
  reservationid INT NOT NULL,
  destination_index INT NOT NULL,
  destination_id INT,
  status VARCHAR(50) DEFAULT 'pending' COMMENT 'pending|in_progress|done',
  started_at DATETIME,
  completed_at DATETIME,
  notes TEXT,
  guide_id INT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (reservationid) REFERENCES package_reservation(id),
  UNIQUE KEY unique_progress (reservationid, destination_index),
  INDEX idx_status (status),
  INDEX idx_updated_at (updated_at)
);

-- 3. Create table for air ticket file storage
CREATE TABLE IF NOT EXISTS package_booking_tickets (
  id INT AUTO_INCREMENT PRIMARY KEY,
  reservationid INT NOT NULL,
  file_path VARCHAR(255) NOT NULL,
  original_filename VARCHAR(255),
  ticket_type VARCHAR(50) DEFAULT 'air' COMMENT 'air|bus|train|etc',
  file_size INT,
  uploaded_by INT COMMENT 'admin user id who uploaded',
  uploaded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (reservationid) REFERENCES package_reservation(id) ON DELETE CASCADE,
  INDEX idx_reservationid (reservationid),
  INDEX idx_uploaded_at (uploaded_at)
);

-- 4. Add index to improve booking query performance
ALTER TABLE package_reservation 
ADD INDEX idx_clientid_dated (clientid, dated);
