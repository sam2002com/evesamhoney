import 'package:flutter/material.dart';

import '../localization/app_language_controller.dart';

/* One leg of an itinerary is pending, in progress, or done.

   Kept here because the traveller app drew it three different ways on one
   screen - the day chip blue, the badge under it blueGrey, the summary at the
   top blue again - and the guide app a fourth. The value comes from
   package_booking_itinerary_progress and defaults to 'pending' when the guide
   has not touched the leg yet. */

/// The colour a leg's progress is shown in, everywhere it is shown.
Color itineraryProgressColor(String status) {
  switch (status.trim().toLowerCase()) {
    case 'in_progress':
      return Colors.blue;
    case 'done':
      return Colors.green;
    default:
      return Colors.amber.shade800;
  }
}

/// The words for it, translated.
///
/// This used to be `status.replaceAll('_', ' ').toUpperCase()`, which put the
/// raw database value on screen - so a traveller reading in French still saw
/// "IN PROGRESS".
String itineraryProgressLabel(String status) {
  final appLanguage = AppLanguageController.instance;
  switch (status.trim().toLowerCase()) {
    case 'in_progress':
      return appLanguage.translateDerivedText('In progress');
    case 'done':
      return appLanguage.translateDerivedText('Done');
    default:
      return appLanguage.translateDerivedText('Not started');
  }
}

String normalizeBookingStatus(String status) {
  final value = status.trim().toLowerCase();
  // status 2 means the first invoice was paid and the booking was promoted into
  // package_booking, so it is confirmed - not awaiting confirmation. 0 and 1 are
  // reservations still being confirmed/invoiced in the portal.
  if (value == '2' || value == 'confirmed') {
    return 'confirmed';
  }
  if (value == '0' || value == '1' || value == 'pending') {
    return 'pending';
  }
  if (value == '3' || value == 'active') {
    return 'active';
  }
  if (value == '98' || value == 'cancelled') {
    return 'cancelled';
  }
  if (value == '99' || value == 'completed') {
    return 'completed';
  }
  return value;
}

String bookingStatusLabel(String status) {
  final appLanguage = AppLanguageController.instance;
  switch (normalizeBookingStatus(status)) {
    case 'pending':
      return appLanguage.translateDerivedText('pending confirmation');
    case 'confirmed':
      return appLanguage.translateDerivedText('confirmed');
    case 'active':
      return appLanguage.translateDerivedText('active');
    case 'completed':
      return appLanguage.translateDerivedText('completed');
    case 'cancelled':
      return appLanguage.translateDerivedText('cancelled');
    default:
      return status.replaceAll('_', ' ');
  }
}

class MyBooking {
  final String id;
  final String packageName;
  final String startDate;
  final String endDate;
  final String bookingStatus; // 0,1,2=pending | 3=active | 98=cancelled | 99=complete
  final bool paymentDepositConfirmed;
  final String touristCount;
  final List<String> images;

  MyBooking({
    required this.id,
    required this.packageName,
    required this.startDate,
    required this.endDate,
    required this.bookingStatus,
    required this.paymentDepositConfirmed,
    required this.touristCount,
    required this.images,
  });

  factory MyBooking.fromArray(List data) {
    return MyBooking(
      id: data[0].toString(),
      packageName: data[1].toString(),
      startDate: data[2].toString(),
      endDate: data[3].toString(),
      bookingStatus: data[4].toString(),
      // The API returns this as the string "1"/"0" from MySQL, so comparing
      // against the int 1 alone always evaluated false.
      paymentDepositConfirmed:
          data[5] == 1 || data[5] == true || data[5].toString() == '1',
      touristCount: data[6].toString(),
      images: List<String>.from(data[7] ?? []),
    );
  }
}

class BookingItineraryItem {
  final String id;
  final String day;
  final String dayDescription;
  final String destinationType;
  final String destination;
  final String activities;
  final String travelStartTime;
  final String travelEndTime;
  final String destinationStartTime;
  final String destinationEndTime;
  final int destinationIndex;
  final String progressStatus; // pending|in_progress|done
  final String? startedAt;
  final String? completedAt;
  final String? notes;
  final String? hostName;
  final String? vehicleName;
  final String? driverName;
  final String? airTicketFile;
  final String? airTicketOriginalFilename;
  final String? airTicketUploadedAt;
  final bool hasFlight;

  BookingItineraryItem({
    required this.id,
    required this.day,
    required this.dayDescription,
    required this.destinationType,
    required this.destination,
    required this.activities,
    required this.travelStartTime,
    required this.travelEndTime,
    required this.destinationStartTime,
    required this.destinationEndTime,
    required this.destinationIndex,
    required this.progressStatus,
    this.startedAt,
    this.completedAt,
    this.notes,
    this.hostName,
    this.vehicleName,
    this.driverName,
    this.airTicketFile,
    this.airTicketOriginalFilename,
    this.airTicketUploadedAt,
    this.hasFlight = false,
  });

  factory BookingItineraryItem.fromArray(List data) {
    return BookingItineraryItem(
      id: data[0].toString(),
      day: data[1].toString(),
      dayDescription: data[2].toString(),
      destinationType: data[3].toString(),
      destination: data[4].toString(),
      activities: data[5].toString(),
      travelStartTime: data[6].toString(),
      travelEndTime: data[7].toString(),
      destinationStartTime: data[8].toString(),
      destinationEndTime: data[9].toString(),
      destinationIndex: int.tryParse(data[10].toString()) ?? 0,
      progressStatus: data[11].toString(),
      startedAt: data[12]?.toString(),
      completedAt: data[13]?.toString(),
      notes: data[14]?.toString(),
      hostName: data.length > 15 ? data[15]?.toString() : null,
      vehicleName: data.length > 16 ? data[16]?.toString() : null,
      driverName: data.length > 17 ? data[17]?.toString() : null,
      airTicketFile: data.length > 18 ? data[18]?.toString() : null,
      airTicketOriginalFilename: data.length > 19 ? data[19]?.toString() : null,
      airTicketUploadedAt: data.length > 20 ? data[20]?.toString() : null,
      hasFlight: data.length > 21
          ? data[21] == 1 || data[21] == true || data[21].toString() == '1'
          : false,
    );
  }

  BookingItineraryItem copyWith({
    String? progressStatus,
    String? startedAt,
    String? completedAt,
    String? notes,
    String? hostName,
    String? vehicleName,
    String? driverName,
    String? airTicketFile,
    String? airTicketOriginalFilename,
    String? airTicketUploadedAt,
    bool? hasFlight,
  }) {
    return BookingItineraryItem(
      id: id,
      day: day,
      dayDescription: dayDescription,
      destinationType: destinationType,
      destination: destination,
      activities: activities,
      travelStartTime: travelStartTime,
      travelEndTime: travelEndTime,
      destinationStartTime: destinationStartTime,
      destinationEndTime: destinationEndTime,
      destinationIndex: destinationIndex,
      progressStatus: progressStatus ?? this.progressStatus,
      startedAt: startedAt ?? this.startedAt,
      completedAt: completedAt ?? this.completedAt,
      notes: notes ?? this.notes,
      hostName: hostName ?? this.hostName,
      vehicleName: vehicleName ?? this.vehicleName,
      driverName: driverName ?? this.driverName,
      airTicketFile: airTicketFile ?? this.airTicketFile,
      airTicketOriginalFilename:
          airTicketOriginalFilename ?? this.airTicketOriginalFilename,
      airTicketUploadedAt: airTicketUploadedAt ?? this.airTicketUploadedAt,
      hasFlight: hasFlight ?? this.hasFlight,
    );
  }
}

class BookingTicket {
  final String id;
  final String filePath;
  final String originalFilename;
  final String ticketType; // air|bus|train
  final String uploadedAt;

  BookingTicket({
    required this.id,
    required this.filePath,
    required this.originalFilename,
    required this.ticketType,
    required this.uploadedAt,
  });

  factory BookingTicket.fromArray(List data) {
    return BookingTicket(
      id: data[0].toString(),
      filePath: data[1].toString(),
      originalFilename: data[2].toString(),
      ticketType: data[3].toString(),
      uploadedAt: data[4].toString(),
    );
  }
}

class BookingDetails {
  final String bookingId;
  final String packageId;
  final String packageName;
  final String startDate;
  final String endDate;
  final String bookingStatus;
  final bool paymentDepositConfirmed;
  final List<dynamic> touristManifest;
  final List<BookingItineraryItem> itinerary;
  final List<BookingTicket> tickets;

  /// Who made the booking and how to reach them. The manifest says who is
  /// travelling; this is the person a guide actually rings.
  final String leadName;
  final String leadPhone;
  final String leadEmail;

  /// Identity documents a gate may ask for, and who to ring in an
  /// emergency. Numbers and expiry only - the files stay behind the
  /// traveller's own login.
  final List<dynamic> leadDocuments;
  final List<dynamic> nextOfKin;
  final String amountDue;
  final String hostId;
  final String hostName;
  final String hostMobile;
  final String hostPhoto;
  final String driverId;
  final String driverName;
  final String driverMobile;
  final String driverPhoto;
  final String vehicleId;
  final String vehicleName;
  final String vehicleRegno;
  final List<String> vehiclePhotos;
  final int? vehicleCapacity;

  BookingDetails({
    required this.bookingId,
    required this.packageId,
    required this.packageName,
    required this.startDate,
    required this.endDate,
    required this.bookingStatus,
    required this.paymentDepositConfirmed,
    required this.touristManifest,
    required this.itinerary,
    required this.tickets,
    this.leadName = '',
    this.leadPhone = '',
    this.leadEmail = '',
    this.leadDocuments = const [],
    this.nextOfKin = const [],
    required this.amountDue,
    required this.hostId,
    required this.hostName,
    required this.hostMobile,
    required this.hostPhoto,
    required this.driverId,
    required this.driverName,
    required this.driverMobile,
    required this.driverPhoto,
    required this.vehicleId,
    required this.vehicleName,
    required this.vehicleRegno,
    required this.vehiclePhotos,
    this.vehicleCapacity,
  });

  factory BookingDetails.fromArray(List data) {
    List<BookingItineraryItem> itinerary = [];
    if (data[8] != null && data[8] is List) {
      itinerary = List<BookingItineraryItem>.from(
        (data[8] as List).map((item) => BookingItineraryItem.fromArray(item))
      );
    }

    List<BookingTicket> tickets = [];
    if (data[9] != null && data[9] is List) {
      tickets = List<BookingTicket>.from(
        (data[9] as List).map((item) => BookingTicket.fromArray(item))
      );
    }

    final hostData = data.length > 11 && data[11] is List ? List.from(data[11]) : [];
    final driverData = data.length > 12 && data[12] is List ? List.from(data[12]) : [];
    final vehicleData = data.length > 13 && data[13] is List ? List.from(data[13]) : [];
    final leadData = data.length > 14 && data[14] is List ? List.from(data[14]) : [];
    final docsData = data.length > 15 && data[15] is List ? List.from(data[15]) : [];
    final kinData  = data.length > 16 && data[16] is List ? List.from(data[16]) : [];

    return BookingDetails(
      bookingId: data[0].toString(),
      packageId: data[1].toString(),
      packageName: data[2].toString(),
      startDate: data[3].toString(),
      endDate: data[4].toString(),
      bookingStatus: data[5].toString(),
      paymentDepositConfirmed: data[6] == 1 || data[6] == true,
      touristManifest: data[7] ?? [],
      itinerary: itinerary,
      tickets: tickets,
      leadName: leadData.length > 0 ? leadData[0].toString() : '',
      leadPhone: leadData.length > 1 ? leadData[1].toString() : '',
      leadEmail: leadData.length > 2 ? leadData[2].toString() : '',
      leadDocuments: docsData,
      nextOfKin: kinData,
      amountDue: data[10].toString(),
      hostId: hostData.length > 0 ? hostData[0].toString() : '',
      hostName: hostData.length > 1 ? hostData[1].toString() : '',
      hostMobile: hostData.length > 2 ? hostData[2].toString() : '',
      hostPhoto: hostData.length > 3 ? hostData[3].toString() : '',
      driverId: driverData.length > 0 ? driverData[0].toString() : '',
      driverName: driverData.length > 1 ? driverData[1].toString() : '',
      driverMobile: driverData.length > 2 ? driverData[2].toString() : '',
      driverPhoto: driverData.length > 3 ? driverData[3].toString() : '',
      vehicleId: vehicleData.length > 0 ? vehicleData[0].toString() : '',
      vehicleName: vehicleData.length > 1 ? vehicleData[1].toString() : '',
      vehicleRegno: vehicleData.length > 2 ? vehicleData[2].toString() : '',
      vehiclePhotos: vehicleData.length > 3 && vehicleData[3] is List
          ? List<String>.from(vehicleData[3].map((item) => item.toString()))
          : const [],
      vehicleCapacity: vehicleData.length > 4
          ? int.tryParse(vehicleData[4].toString())
          : null,
    );
  }
}
